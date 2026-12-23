import { Router } from 'express';
import { pool, query } from '../db.js';
import { requireAuth, requireRole } from '../middleware/auth.js';
import { subscribeNotificationEvents } from '../services/notification_stream.js';
import { isSafePushEndpoint, notificationPushStatus, notificationPushPublicKey } from '../services/notification_push.js';
const router=Router();
router.use(requireAuth);

async function conversationAccess(id,userId){
 const r=await query('SELECT id,patient_id,doctor_id FROM sehati.conversations WHERE id=$1 AND (patient_id=$2 OR doctor_id=$2)',[id,userId]);
 return r.rows[0]||null;
}
router.get('/conversations',async(req,res,next)=>{
 try{
  const r=await query(`SELECT c.id,c.patient_id AS "patientId",c.doctor_id AS "doctorId",
   CASE WHEN c.patient_id=$1 THEN d.full_name ELSE p.full_name END AS "otherName",
   CASE WHEN c.patient_id=$1 THEN 'doctor' ELSE 'patient' END AS "otherRole",
   c.last_message_at AS "lastMessageAt",m.body AS "lastMessage",
   (SELECT count(*)::int FROM sehati.messages x WHERE x.conversation_id=c.id AND x.sender_id<>$1 AND x.read_at IS NULL) AS "unreadCount"
   FROM sehati.conversations c JOIN sehati.users p ON p.id=c.patient_id JOIN sehati.users d ON d.id=c.doctor_id
   LEFT JOIN LATERAL (SELECT body FROM sehati.messages WHERE conversation_id=c.id ORDER BY created_at DESC LIMIT 1)m ON true
   WHERE c.patient_id=$1 OR c.doctor_id=$1 ORDER BY c.last_message_at DESC NULLS LAST,c.created_at DESC LIMIT 100`,[req.user.id]);
  res.json({items:r.rows});
 }catch(e){next(e);}
});
router.post('/conversations',async(req,res,next)=>{
 const client=await pool.connect();
 try{
  const doctorId=String(req.body?.doctorId||''),patientId=String(req.body?.patientId||'');
  const p=req.user.role==='patient'?req.user.id:patientId;
  const d=req.user.role==='doctor'?req.user.id:doctorId;
  const appointmentId=req.body?.appointmentId||null;
  if(!['patient','doctor'].includes(req.user.role)||!p||!d||p===d)
   return res.status(400).json({error:'INVALID_PARTICIPANTS',message:'أطراف المحادثة غير صالحة.'});
  await client.query('BEGIN');
  await client.query('SELECT pg_advisory_xact_lock(hashtext($1))',[p+':'+d+':'+String(appointmentId||'')]);
  const users=await client.query("SELECT id,role FROM sehati.users WHERE id=ANY($1::uuid[]) AND is_active=true",[ [p,d] ]);
  if(users.rowCount!==2||!users.rows.some(x=>x.id===p&&x.role==='patient')||!users.rows.some(x=>x.id===d&&x.role==='doctor')){
   await client.query('ROLLBACK');return res.status(404).json({error:'PARTICIPANT_NOT_FOUND',message:'المريض أو الطبيب غير موجود.'});
  }
  if(appointmentId){
   const a=await client.query('SELECT 1 FROM sehati.appointments WHERE id=$1 AND patient_id=$2 AND doctor_id=$3',[appointmentId,p,d]);
   if(!a.rowCount){await client.query('ROLLBACK');return res.status(403).json({error:'APPOINTMENT_MISMATCH',message:'الموعد لا يخص طرفي المحادثة.'});}
  }
  let c=await client.query('SELECT id FROM sehati.conversations WHERE patient_id=$1 AND doctor_id=$2 AND appointment_id IS NOT DISTINCT FROM $3::uuid LIMIT 1',[p,d,appointmentId]);
  if(!c.rowCount)c=await client.query('INSERT INTO sehati.conversations(patient_id,doctor_id,appointment_id) VALUES($1,$2,$3) RETURNING id',[p,d,appointmentId]);
  await client.query('COMMIT');res.status(201).json({id:c.rows[0].id});
 }catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}
 finally{client.release();}
});
router.get('/conversations/:id/messages',async(req,res,next)=>{
 try{
  const c=await conversationAccess(req.params.id,req.user.id);
  if(!c)return res.status(404).json({error:'NOT_FOUND',message:'المحادثة غير موجودة.'});
  const r=await query(`SELECT m.id,m.sender_id AS "senderId",u.full_name AS "senderName",m.body,m.message_type AS "messageType",m.attachment_url AS "attachmentUrl",m.created_at AS "createdAt",m.read_at AS "readAt"
   FROM sehati.messages m JOIN sehati.users u ON u.id=m.sender_id WHERE m.conversation_id=$1 ORDER BY m.created_at ASC LIMIT 500`,[c.id]);
  await query('UPDATE sehati.messages SET read_at=now() WHERE conversation_id=$1 AND sender_id<>$2 AND read_at IS NULL',[c.id,req.user.id]);
  res.json({items:r.rows});
 }catch(e){next(e);}
});
router.post('/conversations/:id/messages',async(req,res,next)=>{
 try{
  const c=await conversationAccess(req.params.id,req.user.id);
  if(!c)return res.status(404).json({error:'NOT_FOUND',message:'المحادثة غير موجودة.'});
  const body=String(req.body?.body||'').trim();
  if(!body||body.length>10000)return res.status(400).json({error:'VALIDATION_ERROR',message:'الرسالة مطلوبة ويجب ألا تتجاوز 10000 حرف.'});
  const r=await query(`INSERT INTO sehati.messages(conversation_id,sender_id,body,message_type)
    VALUES($1,$2,$3,'text') RETURNING id,conversation_id AS "conversationId",sender_id AS "senderId",body,created_at AS "createdAt"`,[c.id,req.user.id,body]);
  await query('UPDATE sehati.conversations SET last_message_at=now() WHERE id=$1',[c.id]);
  const recipient=req.user.id===c.patient_id?c.doctor_id:c.patient_id;
  await query(`INSERT INTO sehati.notifications(user_id,title,body,data) VALUES($1,'رسالة جديدة','لديك رسالة جديدة',jsonb_build_object('type','message','conversationId',$2::text))`,[recipient,c.id]);
  res.status(201).json({item:r.rows[0]});
 }catch(e){next(e);}
});

router.get('/notifications/push-config',async(_req,res)=>{
 res.json({configured:notificationPushStatus().configured,vapidPublicKey:notificationPushPublicKey()});
});
router.put('/notifications/push-registration',async(req,res,next)=>{
 try{
  if(!notificationPushStatus().configured)return res.status(503).json({error:'PUSH_NOT_CONFIGURED',message:'خدمة الإشعارات بالخلفية غير مهيأة حالياً.'});
  const endpoint=String(req.body?.endpoint||'');
  const instance=String(req.body?.instance||'');
  const keys=req.body?.keys||{};
  const p256dh=String(keys.p256dh||'');
  const authSecret=String(keys.auth||'');
  if(endpoint.length>2048||!/^sehati-[A-Za-z0-9_-]{20,64}$/.test(instance)||
     !/^[A-Za-z0-9_-]{80,160}$/.test(p256dh)||
     !/^[A-Za-z0-9_-]{16,128}$/.test(authSecret)||
     !(await isSafePushEndpoint(endpoint))){
   return res.status(400).json({error:'INVALID_PUSH_REGISTRATION',message:'بيانات تسجيل الإشعارات غير صالحة.'});
  }
  await query(`WITH removed AS (
    DELETE FROM sehati.notification_push_subscriptions
    WHERE (user_id=$1 AND instance=$2) OR endpoint=$3
    RETURNING id
   )
   INSERT INTO sehati.notification_push_subscriptions(user_id,instance,endpoint,p256dh,auth_secret)
   VALUES($1,$2,$3,$4,$5)`,
   [req.user.id,instance,endpoint,p256dh,authSecret]);
  res.status(201).json({success:true});
 }catch(e){next(e);}
});
router.delete('/notifications/push-registration',async(req,res,next)=>{
 try{
  const instance=String(req.query.instance||'');
  if(!/^sehati-[A-Za-z0-9_-]{20,64}$/.test(instance))return res.status(400).json({error:'INVALID_PUSH_INSTANCE',message:'معرّف جهاز الإشعارات غير صالح.'});
  await query('DELETE FROM sehati.notification_push_subscriptions WHERE user_id=$1 AND instance=$2',[req.user.id,instance]);
  res.json({success:true});
 }catch(e){next(e);}
});

router.get('/notifications',async(req,res,next)=>{
 try{const r=await query('SELECT id,title,body,data,read_at AS "readAt",created_at AS "createdAt" FROM sehati.notifications WHERE user_id=$1 ORDER BY created_at DESC LIMIT 200',[req.user.id]);res.json({items:r.rows});}
 catch(e){next(e);}
});
router.get('/notifications/:id([0-9a-fA-F-]{36})',async(req,res,next)=>{
 try{
  const r=await query('SELECT id,title,body,data,read_at AS "readAt",created_at AS "createdAt" FROM sehati.notifications WHERE id=$1 AND user_id=$2',[req.params.id,req.user.id]);
  if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND',message:'الإشعار غير موجود.'});
  res.json({item:r.rows[0]});
 }catch(e){next(e);}
});
router.patch('/notifications/:id/read',async(req,res,next)=>{
 try{
  const r=await query('UPDATE sehati.notifications SET read_at=COALESCE(read_at,now()) WHERE id=$1 AND user_id=$2 RETURNING id,read_at AS "readAt"',[req.params.id,req.user.id]);
  if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND',message:'الإشعار غير موجود.'});
  res.json({item:r.rows[0]});
 }catch(e){next(e);}
});

router.get('/notifications/stream',async(req,res)=>{
 res.status(200);
 res.set({
  'Content-Type':'text/event-stream; charset=utf-8',
  'Cache-Control':'no-cache, no-transform',
  Connection:'keep-alive',
  'X-Accel-Buffering':'no'
 });
 res.flushHeaders?.();
 res.write('event: ready\ndata: {"connected":true}\n\n');
 const unsubscribe=subscribeNotificationEvents(req.user.id,async(event)=>{
  try{
   const r=await query(`SELECT id,title,body,data,read_at AS "readAt",created_at AS "createdAt"
    FROM sehati.notifications WHERE id=$1 AND user_id=$2`,[event.notificationId,req.user.id]);
   if(r.rowCount&&!res.writableEnded)res.write('event: notification\ndata: '+JSON.stringify(r.rows[0])+'\n\n');
  }catch(_){}
 });
 const heartbeat=setInterval(()=>{if(!res.writableEnded)res.write(': keep-alive\n\n');},25000);
 const authRotation=setTimeout(()=>res.end(),10*60*1000);
 const close=()=>{clearInterval(heartbeat);clearTimeout(authRotation);unsubscribe();};
 req.on('close',close);
 res.on('close',close);
});

router.get('/favorites',requireRole('patient'),async(req,res,next)=>{
 try{const r=await query(`SELECT u.id AS "doctorId",u.full_name AS name,dp.city,dp.clinic_name AS "clinicName",s.name_ar AS specialty
  FROM sehati.patient_favorites f JOIN sehati.users u ON u.id=f.doctor_id JOIN sehati.doctor_profiles dp ON dp.user_id=u.id
  LEFT JOIN sehati.specialties s ON s.id=dp.specialty_id WHERE f.patient_id=$1 ORDER BY f.created_at DESC`,[req.user.id]);res.json({items:r.rows});}
 catch(e){next(e);}
});
router.post('/favorites/:doctorId',requireRole('patient'),async(req,res,next)=>{
 try{const d=await query("SELECT 1 FROM sehati.users WHERE id=$1 AND role='doctor' AND is_active=true",[req.params.doctorId]);if(!d.rowCount)return res.status(404).json({error:'DOCTOR_NOT_FOUND',message:'الطبيب غير موجود.'});
  await query('INSERT INTO sehati.patient_favorites(patient_id,doctor_id) VALUES($1,$2) ON CONFLICT DO NOTHING',[req.user.id,req.params.doctorId]);res.status(201).json({success:true});}
 catch(e){next(e);}
});
router.delete('/favorites/:doctorId',requireRole('patient'),async(req,res,next)=>{
 try{await query('DELETE FROM sehati.patient_favorites WHERE patient_id=$1 AND doctor_id=$2',[req.user.id,req.params.doctorId]);res.json({success:true});}
 catch(e){next(e);}
});

router.get('/visit-summaries',async(req,res,next)=>{
 try{const r=await query(`SELECT id,appointment_id AS "appointmentId",summary,diagnosis,recommendations,created_at AS "createdAt"
  FROM sehati.visit_summaries WHERE patient_id=$1 OR doctor_id=$1 ORDER BY created_at DESC LIMIT 200`,[req.user.id]);res.json({items:r.rows});}
 catch(e){next(e);}
});
router.post('/doctor/appointments/:id/summary',requireRole('doctor'),async(req,res,next)=>{
 try{const b=req.body||{},summary=String(b.summary||'').trim().slice(0,10000),diagnosis=String(b.diagnosis||'').trim().slice(0,4000),recommendations=String(b.recommendations||'').trim().slice(0,8000);
  if(!summary&&!diagnosis&&!recommendations)return res.status(400).json({error:'VALIDATION_ERROR',message:'أدخل ملخص الزيارة أو التشخيص أو التوصيات.'});
  const a=await query("SELECT patient_id FROM sehati.appointments WHERE id=$1 AND doctor_id=$2 AND status IN ('confirmed','done')",[req.params.id,req.user.id]);if(!a.rowCount)return res.status(404).json({error:'APPOINTMENT_NOT_FOUND',message:'الموعد غير موجود أو غير مؤهل لملخص زيارة.'});
  const r=await query(`INSERT INTO sehati.visit_summaries(appointment_id,patient_id,doctor_id,summary,diagnosis,recommendations)
   VALUES($1,$2,$3,$4,$5,$6) ON CONFLICT(appointment_id) DO UPDATE SET summary=EXCLUDED.summary,diagnosis=EXCLUDED.diagnosis,recommendations=EXCLUDED.recommendations,updated_at=now()
   RETURNING id,appointment_id AS "appointmentId",summary,diagnosis,recommendations`,[req.params.id,a.rows[0].patient_id,req.user.id,summary,diagnosis,recommendations]);res.status(201).json({item:r.rows[0]});
 }catch(e){next(e);}
});
export default router;
