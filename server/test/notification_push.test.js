import test from 'node:test';
import assert from 'node:assert/strict';
import { isSafePushEndpoint, notificationPushStatus } from '../src/services/notification_push.js';

test('UnifiedPush delivery stays disabled until server VAPID credentials are configured', () => {
  assert.deepEqual(notificationPushStatus(), {
    configured: false,
    provider: 'unifiedpush-webpush'
  });
});

test('push endpoints must use HTTPS and public DNS addresses', async () => {
  const publicResolver = async () => [{ address: '8.8.8.8', family: 4 }];
  const privateResolver = async () => [{ address: '10.0.0.8', family: 4 }];
  assert.equal(await isSafePushEndpoint('http://push.example/topic', publicResolver), false);
  assert.equal(await isSafePushEndpoint('https://push.example/topic', privateResolver), false);
  assert.equal(await isSafePushEndpoint('https://push.example/topic', publicResolver), true);
  assert.equal(await isSafePushEndpoint('https://localhost/topic', publicResolver), false);
  assert.equal(await isSafePushEndpoint('https://user:pass@push.example/topic', publicResolver), false);
});


test('rejects reserved IPv4 ranges and mixed public/private DNS answers', async () => {
  const reserved = [
    '0.0.0.1', '10.0.0.1', '100.64.0.1', '127.0.0.1',
    '169.254.1.1', '172.16.0.1', '192.0.2.1', '192.168.1.1',
    '198.18.0.1', '198.51.100.1', '203.0.113.1', '224.0.0.1',
    '240.0.0.1', '255.255.255.255'
  ];
  for (const address of reserved) {
    const resolver = async () => [{ address, family: 4 }];
    assert.equal(await isSafePushEndpoint('https://push.example/topic', resolver), false, address);
  }
  const mixedResolver = async () => [
    { address: '8.8.8.8', family: 4 },
    { address: '192.168.1.10', family: 4 }
  ];
  assert.equal(await isSafePushEndpoint('https://push.example/topic', mixedResolver), false);
});

test('rejects non-global IPv6 including documentation and IPv4-mapped private addresses', async () => {
  const rejected = ['::1', 'fc00::1', 'fe80::1', 'ff02::1', '2001:db8::1', '2001:0:1::1', '2002::1', '3fff::1', '::ffff:192.168.1.2'];
  for (const address of rejected) {
    const resolver = async () => [{ address, family: 6 }];
    assert.equal(await isSafePushEndpoint('https://push.example/topic', resolver), false, address);
  }
  const publicResolver = async () => [{ address: '2606:4700:4700::1111', family: 6 }];
  assert.equal(await isSafePushEndpoint('https://push.example/topic', publicResolver), true);
});
