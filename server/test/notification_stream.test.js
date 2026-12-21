import test from 'node:test';
import assert from 'node:assert/strict';
import {createNotificationHub,notificationReconnectDelay,notificationListenerStatus} from '../src/services/notification_stream.js';

test('notification events are delivered only to subscribers of the target user',()=>{
 const hub=createNotificationHub(),receivedA=[],receivedB=[];
 const stopA=hub.subscribe('user-a',event=>receivedA.push(event));
 const stopB=hub.subscribe('user-b',event=>receivedB.push(event));
 assert.equal(hub.publish({userId:'user-a',notificationId:'notification-1'}),true);
 assert.deepEqual(receivedA,[{notificationId:'notification-1'}]);
 assert.deepEqual(receivedB,[]);
 stopA();
 hub.publish({userId:'user-a',notificationId:'notification-2'});
 assert.equal(receivedA.length,1);
 stopB();
});

test('rejects malformed notification events',()=>{
 const hub=createNotificationHub();
 assert.equal(hub.publish({userId:'user-a'}),false);
 assert.equal(hub.publish(null),false);
});

test('notification listener reconnect delay backs off and is capped',()=>{
 assert.equal(notificationReconnectDelay(0),1000);
 assert.equal(notificationReconnectDelay(1),2000);
 assert.equal(notificationReconnectDelay(4),16000);
 assert.equal(notificationReconnectDelay(20),30000);
 assert.deepEqual(notificationListenerStatus(),{connected:false,reconnectAttempt:0});
});
