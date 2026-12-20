import test from 'node:test';
import assert from 'node:assert/strict';
process.env.DATABASE_URL ||= 'postgresql://localhost/sehati_test';
const {buildFcmMessage,isUnregisteredTokenError,sendFcmMessage}=await import('../src/services/push.js');

test('builds Android and APNs payload metadata and stringifies data fields',()=>{
 const m=buildFcmMessage({token:'device-token',title:'موعد جديد',body:'لديك تحديث',
  data:{type:'appointment',appointmentId:'123',nested:{ok:true},from:'blocked'}}).message;
 assert.equal(m.token,'device-token');
 assert.equal(m.notification.title,'موعد جديد');
 assert.equal(m.android.notification.channel_id,'sehati_general');
 assert.equal(m.apns.headers['apns-push-type'],'alert');
 assert.equal(m.apns.payload.aps['content-available'],1);
 assert.deepEqual(m.data,{type:'appointment',appointmentId:'123',nested:'{"ok":true}'});
});
test('uses the FCM HTTP v1 endpoint and sends the device token',async()=>{
 let request;
 const result=await sendFcmMessage({token:'test-device-token',title:'Test',body:'Body',
  accessToken:'short-lived-access-token',projectId:'sehati-test',
  fetchImpl:async(url,options)=>{request={url,options};return {ok:true,json:async()=>({name:'projects/sehati-test/messages/1'})};}});
 assert.equal(request.url,'https://fcm.googleapis.com/v1/projects/sehati-test/messages:send');
 assert.equal(request.options.headers.authorization,'Bearer short-lived-access-token');
 assert.equal(JSON.parse(request.options.body).message.token,'test-device-token');
 assert.deepEqual(result,{name:'projects/sehati-test/messages/1'});
});
test('recognizes Firebase UNREGISTERED errors for stale token cleanup',async()=>{
 let caught;
 try{await sendFcmMessage({token:'stale-device-token',title:'Test',body:'Body',accessToken:'access',projectId:'sehati-test',
  fetchImpl:async()=>({ok:false,status:404,json:async()=>({error:{status:'NOT_FOUND',details:[{errorCode:'UNREGISTERED'}]}})})});}
 catch(error){caught=error;}
 assert.equal(isUnregisteredTokenError(caught),true);
});
