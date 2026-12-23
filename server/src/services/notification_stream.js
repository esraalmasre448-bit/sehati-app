import pg from 'pg';
import { EventEmitter } from 'node:events';
import { dispatchNotificationPush } from './notification_push.js';

const {Client}=pg;
let listener=null, reconnectTimer=null, stopped=false, connecting=false;
let reconnectAttempt=0, connected=false;

export function notificationListenerStatus(){
 return {connected,reconnectAttempt};
}
export function notificationReconnectDelay(attempt){
 const safeAttempt=Math.max(0,Math.floor(Number(attempt)||0));
 return Math.min(30000,1000*(2**Math.min(safeAttempt,5)));
}
export function createNotificationHub(){
 const events=new EventEmitter();
 events.setMaxListeners(0);
 return {
  subscribe(userId,callback){
   const key=String(userId);
   events.on(key,callback);
   return ()=>events.off(key,callback);
  },
  publish(event){
   if(!event||typeof event.userId!=='string'||typeof event.notificationId!=='string')return false;
   events.emit(event.userId,{notificationId:event.notificationId});
   return true;
  }
 };
}
const notificationHub=createNotificationHub();
export const subscribeNotificationEvents=(userId,callback)=>notificationHub.subscribe(userId,callback);

function scheduleReconnect(){
 if(stopped||reconnectTimer)return;
 const delay=notificationReconnectDelay(reconnectAttempt++);
 reconnectTimer=setTimeout(()=>{
  reconnectTimer=null;
  void connectListener().catch(error=>{
   console.error('Notification listener reconnect failed:',error.code||'DATABASE_LISTENER_ERROR');
   scheduleReconnect();
  });
 },delay);
 reconnectTimer.unref?.();
}
async function connectListener(){
 if(stopped||connecting)return;
 connecting=true;
 const client=new Client({
  connectionString:process.env.DATABASE_URL,
  application_name:'sehati-notification-listener',
  ssl:process.env.PGSSLMODE==='require'?{rejectUnauthorized:true}:undefined
 });
 listener=client;
 client.on('notification',message=>{
  if(message.channel!=='sehati_notification'||!message.payload)return;
  try{const event=JSON.parse(message.payload);notificationHub.publish(event);void dispatchNotificationPush(event).catch(error=>console.error('UnifiedPush dispatch failed:',error.code||'PUSH_DISPATCH_ERROR'));}catch(_){}
 });
 client.on('error',error=>{
  connected=false;
  console.error('Notification listener connection error:',error.code||'DATABASE_LISTENER_ERROR');
  if(listener===client)listener=null;
  scheduleReconnect();
 });
 client.on('end',()=>{
  connected=false;
  if(listener===client)listener=null;
  scheduleReconnect();
 });
 try{
  await client.connect();
  await client.query('LISTEN sehati_notification');
  connected=true;
  reconnectAttempt=0;
 }catch(error){
  connected=false;
  if(listener===client)listener=null;
  await client.end().catch(()=>{});
  throw error;
 }finally{connecting=false;}
}
export async function startNotificationListener(){
 stopped=false;
 try{await connectListener();}
 catch(error){
  console.error('Notification listener startup failed:',error.code||'DATABASE_LISTENER_ERROR');
  scheduleReconnect();
 }
}
export async function stopNotificationListener(){
 stopped=true;
 connected=false;
 if(reconnectTimer)clearTimeout(reconnectTimer);
 reconnectTimer=null;
 const current=listener;
 listener=null;
 if(current)await current.end().catch(()=>{});
}
