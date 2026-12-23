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
  const publicResolver = async () => [{ address: '203.0.113.8', family: 4 }];
  const privateResolver = async () => [{ address: '10.0.0.8', family: 4 }];
  assert.equal(await isSafePushEndpoint('http://push.example/topic', publicResolver), false);
  assert.equal(await isSafePushEndpoint('https://push.example/topic', privateResolver), false);
  assert.equal(await isSafePushEndpoint('https://push.example/topic', publicResolver), true);
  assert.equal(await isSafePushEndpoint('https://localhost/topic', publicResolver), false);
  assert.equal(await isSafePushEndpoint('https://user:pass@push.example/topic', publicResolver), false);
});
