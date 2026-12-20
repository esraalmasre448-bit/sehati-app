import pg from 'pg';
import { EventEmitter } from 'node:events';

const {Client}=pg;
let listener=null, reconnectTimer=null, stopped=false, connecting=false;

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
 reconnectTimer=setTimeout(()=>{
  reconnectTimer=null;
  void connectListener().catch(error=>{
   console.error('Notification listener reconnect failed:',error.code||'DATABASE_LISTENER_ERROR');
   scheduleReconnect();
  });
 },5000);
 reconnectTimer.unref?.();
}
async function connectListener(){
 if(stopped||connecting)return;
 connecting=true;
 const client=new Client({
  connectionString:process.env.DATABASE_URL,
  ssl:process.env.PGSSLMODE==='require'?{rejectUnauthorized:true}:undefined
 });
 listener=client;
 client.on('notification',message=>{
  if(message.channel!=='sehati_notification'||!message.payload)return;
  try{notificationHub.publish(JSON.parse(message.payload));}catch(_){}
 });
 client.on('error',error=>{
  console.error('Notification listener connection error:',error.code||'DATABASE_LISTENER_ERROR');
  if(listener===client)listener=null;
  scheduleReconnect();
 });
 client.on('end',()=>{
  if(listener===client)listener=null;
  scheduleReconnect();
 });
 try{
  await client.connect();
  await client.query('LISTEN sehati_notification');
 }catch(error){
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
export function stopNotificationListener(){
 stopped=true;
 if(reconnectTimer)clearTimeout(reconnectTimer);
 reconnectTimer=null;
 const current=listener;
 listener=null;
 if(current)void current.end().catch(()=>{});
}
