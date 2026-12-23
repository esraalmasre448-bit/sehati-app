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
    (a === 192 && (b === 0 || b === 168)) ||
    (a === 198 && (b === 18 || b === 19 || (b === 51 && parts[2] === 100))) ||
    (a === 203 && b === 0 && parts[2] === 113) ||
    a === 255
  );
}

function isPublicIpv6(address) {
  const value = address.toLowerCase().split('%')[0];
  if (value === '::' || value === '::1' || value.startsWith('fc') ||
      value.startsWith('fd') || value.startsWith('fe8') ||
      value.startsWith('fe9') || value.startsWith('fea') ||
      value.startsWith('feb') || value.startsWith('ff')) return false;
  if (value.startsWith('::ffff:')) {
    const mapped = value.slice(7);
    if (net.isIP(mapped) === 4) return isPublicIpv4(mapped);
    return false;
  }
  return value.startsWith('2') || value.startsWith('3');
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
