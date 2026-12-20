import { createSign } from 'node:crypto';
import { pool } from '../db.js';

const GOOGLE_TOKEN_URL='https://oauth2.googleapis.com/token';
const FCM_SCOPE='https://www.googleapis.com/auth/firebase.messaging';
const MAX_ATTEMPTS=8, BATCH_SIZE=40;
let cachedAccessToken=null, cachedAccessTokenExpiresAt=0, dispatcherTimer=null, dispatcherRunning=false;

export function isPushConfigured(){
 return process.env.PUSH_ENABLED==='true'&&Boolean(process.env.FCM_PROJECT_ID&&process.env.FCM_SERVICE_ACCOUNT_JSON);
}
function loadServiceAccount(){
 let account;
 try{account=JSON.parse(process.env.FCM_SERVICE_ACCOUNT_JSON||'');}
 catch{throw Object.assign(new Error('FCM service account JSON is invalid'),{code:'PUSH_CONFIG_INVALID'});}
 if(!account.client_email||!account.private_key||!account.project_id||account.project_id!==process.env.FCM_PROJECT_ID)
  throw Object.assign(new Error('FCM service account does not match project'),{code:'PUSH_CONFIG_INVALID'});
 return account;
}
async function googleAccessToken(){
 if(cachedAccessToken&&cachedAccessTokenExpiresAt>Date.now()+60000)return cachedAccessToken;
 const account=loadServiceAccount(),now=Math.floor(Date.now()/1000);
 const encode=value=>Buffer.from(JSON.stringify(value)).toString('base64url');
 const unsigned=encode({alg:'RS256',typ:'JWT'})+'.'+encode({
  iss:account.client_email,scope:FCM_SCOPE,aud:account.token_uri||GOOGLE_TOKEN_URL,iat:now,exp:now+3600
 });
 const signer=createSign('RSA-SHA256');signer.update(unsigned);signer.end();
 const assertion=unsigned+'.'+signer.sign(account.private_key,'base64url');
 const response=await fetch(account.token_uri||GOOGLE_TOKEN_URL,{
  method:'POST',headers:{'content-type':'application/x-www-form-urlencoded'},
  body:new URLSearchParams({grant_type:'urn:ietf:params:oauth:grant-type:jwt-bearer',assertion})
 });
 if(!response.ok)throw Object.assign(new Error('FCM_OAUTH_'+response.status),{code:'FCM_OAUTH_'+response.status});
 const result=await response.json();
 if(!result.access_token||!Number.isFinite(result.expires_in))
  throw Object.assign(new Error('FCM_OAUTH_RESPONSE_INVALID'),{code:'FCM_OAUTH_RESPONSE_INVALID'});
 cachedAccessToken=result.access_token;cachedAccessTokenExpiresAt=Date.now()+result.expires_in*1000;
 return cachedAccessToken;
}
function stringifyData(data){
 if(!data||typeof data!=='object'||Array.isArray(data))return {};
 const output={};
 for(const [key,value] of Object.entries(data)){
  if(!/^[a-zA-Z][a-zA-Z0-9_]{0,127}$/.test(key)||key==='from'||key==='message_type'||key.startsWith('google.')||key.startsWith('gcm.'))continue;
  output[key]=typeof value==='string'?value:JSON.stringify(value??'');
 }
 return output;
}
export function buildFcmMessage({token,title,body,data={}}){
 return {message:{
  token,notification:{title:String(title||''),body:String(body||'')},data:stringifyData(data),
  android:{priority:'HIGH',notification:{channel_id:'sehati_general',sound:'default'}},
  apns:{headers:{'apns-push-type':'alert','apns-priority':'10'},payload:{aps:{
   alert:{title:String(title||''),body:String(body||'')},sound:'default','content-available':1
  }}}
 }};
}
export function isUnregisteredTokenError(error){return error?.code==='UNREGISTERED';}
export async function sendFcmMessage({token,title,body,data,accessToken,projectId,fetchImpl=fetch}){
 const response=await fetchImpl('https://fcm.googleapis.com/v1/projects/'+encodeURIComponent(projectId)+'/messages:send',{
  method:'POST',headers:{authorization:'Bearer '+accessToken,'content-type':'application/json'},
  body:JSON.stringify(buildFcmMessage({token,title,body,data}))
 });
 if(response.ok)return response.json().catch(()=>({}));
 const result=await response.json().catch(()=>({}));
 const detail=result.error?.details?.find(item=>item.errorCode)?.errorCode;
 const code=detail||result.error?.status||'HTTP_'+response.status;
 throw Object.assign(new Error('FCM_'+code),{code});
}
async function claimBatch(){
 const client=await pool.connect();
 try{
  await client.query('BEGIN');
  const selected=await client.query(`
   SELECT d.id,d.attempts,n.title,n.body,n.data,t.id AS device_token_id,t.token
   FROM sehati.notification_push_deliveries d
   JOIN sehati.notifications n ON n.id=d.notification_id
   JOIN sehati.device_tokens t ON t.id=d.device_token_id
   WHERE (d.status='pending' AND d.next_attempt_at<=now())
      OR (d.status='processing' AND d.locked_at<now()-interval '5 minutes')
   ORDER BY d.created_at LIMIT $1 FOR UPDATE OF d SKIP LOCKED
  `,[BATCH_SIZE]);
  const ids=selected.rows.map(row=>row.id);
  if(ids.length)await client.query(`UPDATE sehati.notification_push_deliveries
   SET status='processing',locked_at=now(),updated_at=now() WHERE id=ANY($1::uuid[])`,[ids]);
  await client.query('COMMIT');return selected.rows;
 }catch(error){await client.query('ROLLBACK').catch(()=>{});throw error;}
 finally{client.release();}
}
async function recordDelivery(row,outcome){
 const attempt=Number(row.attempts)+1;
 if(outcome==='sent'){
  await pool.query(`UPDATE sehati.notification_push_deliveries
   SET status='sent',attempts=$2,sent_at=now(),locked_at=NULL,last_error=NULL,updated_at=now() WHERE id=$1`,[row.id,attempt]);
  return;
 }
 const delaySeconds=Math.min(3600,15*(2**Math.min(attempt-1,8))),terminal=attempt>=MAX_ATTEMPTS;
 await pool.query(`UPDATE sehati.notification_push_deliveries
  SET status=$2,attempts=$3,next_attempt_at=now()+make_interval(secs=>$4),
      locked_at=NULL,last_error=$5,updated_at=now() WHERE id=$1`,
  [row.id,terminal?'failed':'pending',attempt,delaySeconds,String(outcome).slice(0,160)]);
}
export async function dispatchPendingPushDeliveries(){
 if(!isPushConfigured())return {disabled:true,claimed:0};
 const accessToken=await googleAccessToken(),rows=await claimBatch();
 let sent=0,retried=0;
 for(const row of rows){
  try{
   await sendFcmMessage({token:row.token,title:row.title,body:row.body,data:row.data,
    accessToken,projectId:process.env.FCM_PROJECT_ID});
   await recordDelivery(row,'sent');sent++;
  }catch(error){
   if(isUnregisteredTokenError(error))await pool.query('DELETE FROM sehati.device_tokens WHERE id=$1',[row.device_token_id]);
   else{await recordDelivery(row,error.code||'FCM_SEND_FAILED');retried++;}
  }
 }
 return {disabled:false,claimed:rows.length,sent,retried};
}
export function startPushDispatcher(){
 if(dispatcherTimer||!isPushConfigured())return;
 const tick=async()=>{
  if(dispatcherRunning)return;dispatcherRunning=true;
  try{await dispatchPendingPushDeliveries();}
  catch(error){console.error('Push dispatcher error:',error.code||'PUSH_DELIVERY_FAILED');}
  finally{dispatcherRunning=false;}
 };
 void tick();dispatcherTimer=setInterval(tick,5000);dispatcherTimer.unref?.();
}
export function stopPushDispatcher(){if(dispatcherTimer)clearInterval(dispatcherTimer);dispatcherTimer=null;}
