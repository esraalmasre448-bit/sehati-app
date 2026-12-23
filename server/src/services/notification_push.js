import webpush from 'web-push';
import { lookup } from 'node:dns/promises';
import net from 'node:net';
import { query } from '../db.js';

const subject = process.env.UNIFIEDPUSH_VAPID_SUBJECT || '';
const publicKey = process.env.UNIFIEDPUSH_VAPID_PUBLIC_KEY || '';
const privateKey = process.env.UNIFIEDPUSH_VAPID_PRIVATE_KEY || '';
const configured = Boolean(subject && publicKey && privateKey);

if (configured) webpush.setVapidDetails(subject, publicKey, privateKey);

export function notificationPushStatus() {
  return { configured, provider: 'unifiedpush-webpush' };
}

export function notificationPushPublicKey() {
  return publicKey || null;
}

function isPublicIpv4(address) {
  const parts = address.split('.').map(Number);
  if (parts.length !== 4 || parts.some(n => !Number.isInteger(n) || n < 0 || n > 255)) return false;
  const [a, b] = parts;
  return !(
    a === 0 || a === 10 || a === 127 || a >= 224 ||
    (a === 100 && b >= 64 && b <= 127) ||
    (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) ||
    (a === 192 && (b === 0 || b === 168 || (b === 88 && parts[2] === 99))) ||
    (a === 198 && (b === 18 || b === 19 || (b === 51 && parts[2] === 100))) ||
    (a === 203 && b === 0 && parts[2] === 113) ||
    a === 255
  );
}

function ipv6Words(address) {
  const value = address.toLowerCase().split('%')[0];
  if (net.isIP(value) !== 6 || value.includes('.')) return null;
  const halves = value.split('::');
  if (halves.length > 2) return null;
  const left = halves[0] ? halves[0].split(':') : [];
  const right = halves.length === 2 && halves[1] ? halves[1].split(':') : [];
  const missing = 8 - left.length - right.length;
  if ((halves.length === 1 && missing !== 0) ||
      (halves.length === 2 && missing < 1)) return null;
  const words = [...left, ...Array(missing).fill('0'), ...right];
  if (words.length !== 8 || words.some(word => !/^[0-9a-f]{1,4}$/.test(word))) return null;
  return words.map(word => Number.parseInt(word, 16));
}

function isPublicIpv6(address) {
  const value = address.toLowerCase().split('%')[0];
  if (value.startsWith('::ffff:')) {
    const mapped = value.slice(7);
    if (net.isIP(mapped) === 4) return isPublicIpv4(mapped);
    return false;
  }
  const words = ipv6Words(value);
  if (!words) return false;
  const [first, second] = words;
  // Only global-unicast 2000::/3 addresses are routable destinations here.
  if ((first & 0xe000) !== 0x2000) return false;
  // IETF protocol assignments, documentation, 6to4 and documentation space.
  if ((first === 0x2001 && second <= 0x01ff) ||
      (first === 0x2001 && second === 0x0db8) ||
      first === 0x2002 ||
      (first === 0x3fff && second <= 0x000f)) return false;
  return true;
}

export async function isSafePushEndpoint(value, resolver = lookup) {
  let url;
  try { url = new URL(value); } catch (_) { return false; }
  if (url.protocol !== 'https:' || !url.hostname || url.username || url.password ||
      url.port && url.port !== '443' || url.hash) return false;
  if (url.hostname === 'localhost' || url.hostname.endsWith('.localhost') ||
      url.hostname.endsWith('.local')) return false;
  try {
    const addresses = await resolver(url.hostname, { all: true, verbatim: true });
    if (!addresses.length) return false;
    return addresses.every(({ address }) => {
      const version = net.isIP(address);
      return version === 4 ? isPublicIpv4(address) :
        version === 6 ? isPublicIpv6(address) : false;
    });
  } catch (_) { return false; }
}

export async function dispatchNotificationPush({ userId, notificationId }) {
  if (!configured) return { skipped: 'vapid_not_configured' };
  const result = await query(
    `SELECT id, endpoint, p256dh, auth_secret AS "authSecret"
     FROM sehati.notification_push_subscriptions WHERE user_id=$1`,
    [userId]
  );
  if (!result.rowCount) return { sent: 0, failed: 0 };
  const payload = JSON.stringify({ notificationId });
  let sent = 0;
  let failed = 0;
  for (const subscription of result.rows) {
    if (!(await isSafePushEndpoint(subscription.endpoint))) {
      failed++;
      continue;
    }
    try {
      await webpush.sendNotification({
        endpoint: subscription.endpoint,
        keys: { p256dh: subscription.p256dh, auth: subscription.authSecret }
      }, payload, { TTL: 60, urgency: 'high' });
      sent++;
    } catch (error) {
      failed++;
      if (error.statusCode === 404 || error.statusCode === 410) {
        await query('DELETE FROM sehati.notification_push_subscriptions WHERE id=$1', [subscription.id]).catch(() => {});
      } else {
        console.error('UnifiedPush delivery failed:', error.statusCode || 'PUSH_DELIVERY_ERROR');
      }
    }
  }
  return { sent, failed };
}
