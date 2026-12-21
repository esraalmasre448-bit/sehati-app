import { Router } from 'express';
import { randomUUID } from 'node:crypto';
import { storageReady, createUploadUrl, verifyUploadedObject, createDownloadUrl, deleteStoredObject } from '../services/storage.js';
import { pool, query } from '../db.js';
import { requireAuth, requireRole } from '../middleware/auth.js';
const router=Router();
router.use('/admin',requireAuth,requireRole('admin'));
const audit=async(client,actor,action,type,id,metadata={})=>client.query(
  'INSERT INTO sehati.audit_logs(actor_user_id,action,entity_type,entity_id,metadata) VALUES($1,$2,$3,$4,$5::jsonb)',
  [actor,action,type,String(id??''),JSON.stringify(metadata)]);
const expireOverdueSubscriptions=async()=>query(`WITH expired AS (
 UPDATE sehati.subscriptions SET status='expired',updated_at=now()
 WHERE status='active' AND expires_at IS NOT NULL AND expires_at<=now()
 RETURNING id,doctor_id
) INSERT INTO sehati.audit_logs(actor_user_id,action,entity_type,entity_id,metadata)
 SELECT NULL,'subscription.expired','subscription',id::text,jsonb_build_object('doctorId',doctor_id)
 FROM expired`);
const settingsKeys=['contact_name','contact_phone','sham_cash_code','contact_notes','subscription_prices','developer_name','developer_bio','developer_photo_url','developer_photo_storage_key','payment_qr_storage_key'];
const getContact=async()=>{
 const r=await query("SELECT key,value FROM sehati.app_settings WHERE key=ANY($1::varchar[])",[['contact_name','contact_phone','sham_cash_code','contact_notes','subscription_prices','price1','price2','price3','price6','price12','payment_qr_storage_key']]);
 const settings=Object.fromEntries(r.rows.map(x=>[x.key,x.value]));
 const key=settings.payment_qr_storage_key;
 delete settings.payment_qr_storage_key;
 if(key&&storageReady())settings.payment_qr_preview_url=await createDownloadUrl(key);
 return settings;
};

router.get('/settings/contact',requireAuth,requireRole('doctor'),async(_req,res,next)=>{try{res.json({settings:await getContact()});}catch(e){next(e);}});
router.get('/admin/profile',async(req,res,next)=>{try{const r=await query('SELECT id,full_name AS name,email,phone FROM sehati.users WHERE id=$1 AND role=\'admin\'',[req.user.id]);if(!r.rowCount)return res.status(404).json({error:'ADMIN_NOT_FOUND'});res.json({profile:r.rows[0]});}catch(e){next(e);}});
router.put('/admin/profile',async(req,res,next)=>{const name=String(req.body?.name||'').trim();if(!name||name.length>160)return res.status(400).json({error:'INVALID_NAME',message:'اسم الحساب مطلوب ويجب ألا يتجاوز 160 حرفاً.'});const client=await pool.connect();try{await client.query('BEGIN');const r=await client.query("UPDATE sehati.users SET full_name=$2,updated_at=now() WHERE id=$1 AND role='admin' RETURNING id,full_name AS name,email,phone",[req.user.id,name]);if(!r.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'ADMIN_NOT_FOUND'});}await audit(client,req.user.id,'admin.profile.updated','user',req.user.id,{fields:['full_name']});await client.query('COMMIT');res.json({profile:r.rows[0]});}catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}finally{client.release();}});

router.get('/admin/doctors',async(req,res,next)=>{
 try{const status=String(req.query.status||'').trim();const r=await query(`SELECT u.id,u.full_name AS name,u.email,u.phone,dp.city,dp.clinic_name AS "clinicName",dp.provider_type AS "providerType",dp.approval_status AS status,dp.approved,s.name_ar AS specialty,dp.created_at AS "createdAt" FROM sehati.users u JOIN sehati.doctor_profiles dp ON dp.user_id=u.id LEFT JOIN sehati.specialties s ON s.id=dp.specialty_id WHERE u.role='doctor' AND ($1='' OR dp.approval_status=$1) ORDER BY dp.created_at DESC LIMIT 300`,[status]);res.json({items:r.rows});}catch(e){next(e);}
});
router.patch('/admin/doctors/:id/approval',async(req,res,next)=>{
 const client=await pool.connect();try{const status=String(req.body?.status||'').toLowerCase();if(!['approved','rejected','suspended','pending'].includes(status))return res.status(400).json({error:'INVALID_STATUS',message:'حالة الاعتماد غير صالحة.'});
 if(status==='approved'){const p=await client.query('SELECT license_number,specialty_id,city,address,clinic_name FROM sehati.doctor_profiles WHERE user_id=$1',[req.params.id]);const d=p.rows[0];if(!d||!d.license_number||!d.specialty_id||!d.city||!d.address||!d.clinic_name)return res.status(409).json({error:'PROFILE_INCOMPLETE',message:'ملف الطبيب غير مكتمل.'});}
 await client.query('BEGIN');const r=await client.query("UPDATE sehati.doctor_profiles SET approval_status=$2::varchar,approved=($2::text='approved'),updated_at=now() WHERE user_id=$1 RETURNING user_id AS id,approval_status AS status,approved",[req.params.id,status]);if(!r.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'DOCTOR_NOT_FOUND'});}await audit(client,req.user.id,'doctor.approval.updated','doctor',req.params.id,{status});await client.query('COMMIT');res.json({item:r.rows[0]});
 }catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}finally{client.release();}
});
router.post('/admin/doctors/:id/subscription',async(req,res,next)=>{
 const client=await pool.connect();try{const months=Number(req.body?.months),paymentMethod=String(req.body?.paymentMethod||'cash').toLowerCase(),plan=String(req.body?.planName|| (months?months+' months':'Manual plan')).trim().slice(0,100),amount=Number(req.body?.amount??0),currency=String(req.body?.currency||'SYP').toUpperCase();
 if(!plan||!Number.isFinite(amount)||amount<0||!/^[A-Z]{3}$/.test(currency)||!['cash'].includes(paymentMethod)||(req.body?.months!=null&&(![1,2,3,6,12].includes(months))))return res.status(400).json({error:'VALIDATION_ERROR',message:'بيانات الاشتراك غير صحيحة.'});
 await client.query('BEGIN');const u=await client.query("SELECT 1 FROM sehati.users WHERE id=$1 AND role='doctor' FOR UPDATE",[req.params.id]);if(!u.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'DOCTOR_NOT_FOUND'});}
 const current=await client.query("SELECT id,expires_at FROM sehati.subscriptions WHERE doctor_id=$1 AND status='active' AND (expires_at IS NULL OR expires_at>now()) ORDER BY expires_at DESC NULLS LAST LIMIT 1 FOR UPDATE",[req.params.id]);
 const start=current.rowCount&&current.rows[0].expires_at?current.rows[0].expires_at:new Date();const duration=months||Number(req.body?.durationMonths)||1;if(![1,2,3,6,12].includes(duration)){await client.query('ROLLBACK');return res.status(400).json({error:'INVALID_MONTHS'});}
 const end=req.body?.expiresAt?new Date(req.body.expiresAt):new Date(start);if(!req.body?.expiresAt)end.setUTCMonth(end.getUTCMonth()+duration);if(Number.isNaN(end.getTime())||end<=new Date(start)){await client.query('ROLLBACK');return res.status(400).json({error:'INVALID_EXPIRY'});}
 const sub=await client.query("INSERT INTO sehati.subscriptions(doctor_id,plan_name,status,starts_at,expires_at,amount,currency) VALUES($1,$2,'active',$3,$4,$5,$6) RETURNING id,starts_at AS \"startsAt\",expires_at AS \"expiresAt\",status",[req.params.id,plan,start,end,amount,currency]);
 await client.query("INSERT INTO sehati.payments(user_id,subscription_id,amount,currency,status,provider,paid_at) VALUES($1,$2,$3,$4,'paid',$5,now())",[req.params.id,sub.rows[0].id,amount,currency,paymentMethod]);
 await audit(client,req.user.id,'doctor.subscription.granted','subscription',sub.rows[0].id,{doctorId:req.params.id,months:duration,amount,currency,paymentMethod});
 await client.query('COMMIT');res.status(201).json({item:sub.rows[0]});
 }catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}finally{client.release();}
});
router.get('/admin/overview',async(_req,res,next)=>{try{await expireOverdueSubscriptions();const r=await query(`SELECT (SELECT count(*)::int FROM sehati.users WHERE role IN ('patient','doctor')) total_users,(SELECT count(*)::int FROM sehati.users WHERE role='patient') patients,(SELECT count(*)::int FROM sehati.users u LEFT JOIN sehati.doctor_profiles dp ON dp.user_id=u.id WHERE u.role='doctor' AND COALESCE(dp.provider_type,'doctor')='doctor') doctors,(SELECT count(*)::int FROM sehati.doctor_profiles WHERE provider_type='clinic') clinics,(SELECT count(*)::int FROM sehati.doctor_profiles) profiles,(SELECT count(*)::int FROM sehati.appointments) appointments,(SELECT count(*)::int FROM sehati.appointments WHERE appointment_date=CURRENT_DATE) today_appointments,(SELECT count(*)::int FROM (SELECT DISTINCT ON(doctor_id) status,expires_at FROM sehati.subscriptions ORDER BY doctor_id,created_at DESC) latest WHERE status='active' AND (expires_at IS NULL OR expires_at>now())) active_subscriptions,(SELECT count(*)::int FROM (SELECT DISTINCT ON(doctor_id) status,expires_at FROM sehati.subscriptions ORDER BY doctor_id,created_at DESC) latest WHERE status='expired' OR (status='active' AND expires_at<=now())) expired_subscriptions,(SELECT count(*)::int FROM (SELECT DISTINCT ON(doctor_id) status,expires_at FROM sehati.subscriptions ORDER BY doctor_id,created_at DESC) latest WHERE status='active' AND expires_at>now() AND expires_at<=now()+interval '7 days') expiring_soon,(SELECT count(*)::int FROM sehati.renewal_requests WHERE status='confirmed') renewal_operations,(SELECT count(*)::int FROM (SELECT id FROM sehati.payments WHERE status='paid' ORDER BY created_at DESC LIMIT 100) recent_paid) paid_operations_last_100`);const dist=await query("SELECT role,count(*)::int AS count FROM (SELECT 'patient'::text AS role FROM sehati.users WHERE role='patient' UNION ALL SELECT COALESCE(dp.provider_type,'doctor') FROM sehati.users u LEFT JOIN sehati.doctor_profiles dp ON dp.user_id=u.id WHERE u.role='doctor' ) provider_roles GROUP BY role ORDER BY role");res.json({overview:r.rows[0],distribution:dist.rows});}catch(e){next(e);}});
router.get('/admin/stats',async(_req,res,next)=>{try{const r=await query(`SELECT (SELECT count(*)::int FROM sehati.users WHERE role IN ('patient','doctor')) total_users,(SELECT count(*)::int FROM sehati.users WHERE role='patient') patients,(SELECT count(*)::int FROM sehati.users u LEFT JOIN sehati.doctor_profiles dp ON dp.user_id=u.id WHERE u.role='doctor' AND COALESCE(dp.provider_type,'doctor')='doctor') doctors,(SELECT count(*)::int FROM sehati.doctor_profiles WHERE provider_type='clinic') clinics,(SELECT count(*)::int FROM sehati.doctor_profiles) profiles,(SELECT count(*)::int FROM sehati.appointments) appointments,(SELECT count(*)::int FROM sehati.appointments WHERE appointment_date=CURRENT_DATE) today_appointments`);const d=await query("SELECT role,count(*)::int AS count FROM (SELECT 'patient'::text AS role FROM sehati.users WHERE role='patient' UNION ALL SELECT COALESCE(dp.provider_type,'doctor') FROM sehati.users u LEFT JOIN sehati.doctor_profiles dp ON dp.user_id=u.id WHERE u.role='doctor') provider_roles GROUP BY role ORDER BY role");res.json({stats:r.rows[0],distribution:d.rows});}catch(e){next(e);}});
router.get('/admin/accounts',async(req,res,next)=>{try{const q=String(req.query.query||'').trim().slice(0,160);const r=await query(`SELECT u.id,u.full_name AS name,u.email,u.phone,u.role,u.is_active AS "isActive",dp.approval_status AS "approvalStatus",(dp.user_id IS NOT NULL) AS "hasProfile",dp.provider_type AS "providerType",sp.name_ar AS specialty,s.id AS "subscriptionId",CASE WHEN s.id IS NULL THEN NULL WHEN s.status='active' AND (s.expires_at IS NULL OR s.expires_at<=now()) THEN 'expired' ELSE s.status END AS "subscriptionStatus",s.expires_at AS "expiresAt" FROM sehati.users u LEFT JOIN sehati.doctor_profiles dp ON dp.user_id=u.id LEFT JOIN sehati.specialties sp ON sp.id=dp.specialty_id LEFT JOIN LATERAL(SELECT id,status,expires_at FROM sehati.subscriptions WHERE doctor_id=u.id ORDER BY created_at DESC LIMIT 1)s ON true WHERE u.role='doctor' AND ($1='' OR u.full_name ILIKE '%'||$1||'%' OR COALESCE(u.email,'') ILIKE '%'||$1||'%' OR COALESCE(u.phone,'') ILIKE '%'||$1||'%' OR u.id::text=$1) ORDER BY u.created_at DESC LIMIT 200`,[q]);res.json({items:r.rows});}catch(e){next(e);}});
router.post('/admin/subscriptions/:id/cancel',async(req,res,next)=>{const client=await pool.connect();try{await client.query('BEGIN');const target=await client.query("SELECT id,doctor_id AS \"doctorId\" FROM sehati.subscriptions WHERE id=$1 AND status='active' FOR UPDATE",[req.params.id]);if(!target.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'SUBSCRIPTION_NOT_FOUND'});}const cancelled=await client.query("UPDATE sehati.subscriptions SET status='cancelled',updated_at=now() WHERE doctor_id=$1 AND status='active' RETURNING id",[target.rows[0].doctorId]);await audit(client,req.user.id,'subscription.cancelled','subscription',req.params.id,{doctorId:target.rows[0].doctorId,cancelledCount:cancelled.rowCount,cancelledSubscriptionIds:cancelled.rows.map(x=>x.id)});await client.query('COMMIT');res.json({item:{id:target.rows[0].id,doctorId:target.rows[0].doctorId,status:'cancelled'},cancelledCount:cancelled.rowCount});}catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}finally{client.release();}});
router.get('/admin/subscriptions/history',async(_req,res,next)=>{try{const r=await query(`SELECT s.id,s.doctor_id AS "doctorId",u.full_name AS "doctorName",s.plan_name AS "planName",s.starts_at AS "startsAt",s.expires_at AS "expiresAt",s.created_at AS "createdAt",GREATEST(0,EXTRACT(EPOCH FROM (s.expires_at-s.starts_at))/86400)::int AS "durationDays",s.status,p.amount,p.currency,p.provider AS "paymentMethod",a.actor_user_id AS "performedBy",a.action AS "lastAction",a.created_at AS "lastActionAt" FROM sehati.subscriptions s JOIN sehati.users u ON u.id=s.doctor_id LEFT JOIN LATERAL(SELECT amount,currency,provider FROM sehati.payments WHERE subscription_id=s.id ORDER BY created_at DESC LIMIT 1)p ON true LEFT JOIN LATERAL(SELECT actor_user_id,action,created_at FROM sehati.audit_logs WHERE (entity_type='subscription' AND entity_id=s.id::text) OR (action='renewal.confirmed' AND metadata->>'subscriptionId'=s.id::text) ORDER BY created_at DESC LIMIT 1)a ON true ORDER BY COALESCE(a.created_at,s.created_at) DESC LIMIT 300`);res.json({items:r.rows});}catch(e){next(e);}});
router.get('/admin/renewal-requests',async(_req,res,next)=>{try{const r=await query(`SELECT rr.id,rr.doctor_id AS "doctorId",u.full_name AS "doctorName",rr.months,rr.amount_declared AS amount,rr.currency,rr.status,rr.note,rr.created_at AS "createdAt" FROM sehati.renewal_requests rr JOIN sehati.users u ON u.id=rr.doctor_id ORDER BY (rr.status='pending') DESC,rr.created_at DESC LIMIT 300`);res.json({items:r.rows,pendingCount:r.rows.filter(x=>x.status==='pending').length});}catch(e){next(e);}});
async function decideRenewal(req,res,next,status){const client=await pool.connect();try{await client.query('BEGIN');const rr=await client.query("SELECT * FROM sehati.renewal_requests WHERE id=$1 FOR UPDATE",[req.params.id]);if(!rr.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'REQUEST_NOT_FOUND'});}const x=rr.rows[0];if(x.status!=='pending'){await client.query('ROLLBACK');return res.status(409).json({error:'REQUEST_ALREADY_DECIDED'});}let sub=null;if(status==='confirmed'){const cur=await client.query("SELECT id,expires_at FROM sehati.subscriptions WHERE doctor_id=$1 AND status='active' AND (expires_at IS NULL OR expires_at>now()) ORDER BY expires_at DESC NULLS LAST LIMIT 1 FOR UPDATE",[x.doctor_id]);const start=cur.rowCount&&cur.rows[0].expires_at?cur.rows[0].expires_at:new Date();const end=new Date(start);end.setUTCMonth(end.getUTCMonth()+x.months);const s=await client.query("INSERT INTO sehati.subscriptions(doctor_id,plan_name,status,starts_at,expires_at,amount,currency) VALUES($1,$2,'active',$3,$4,$5,$6) RETURNING id",[x.doctor_id,x.months+' month renewal',start,end,x.amount_declared,x.currency]);sub=s.rows[0];await client.query("INSERT INTO sehati.payments(user_id,subscription_id,amount,currency,status,provider,paid_at) VALUES($1,$2,$3,$4,'paid','manual',now())",[x.doctor_id,sub.id,x.amount_declared,x.currency]);}
await client.query("UPDATE sehati.renewal_requests SET status=$2,decided_by=$3,decided_at=now() WHERE id=$1",[x.id,status,req.user.id]);await audit(client,req.user.id,'renewal.'+status,'renewal_request',x.id,{doctorId:x.doctor_id,months:x.months,subscriptionId:sub?.id??null});await client.query("INSERT INTO sehati.notifications(user_id,title,body,data) VALUES($1,$2,$3,$4::jsonb)",[x.doctor_id,status==='confirmed'?'تم تفعيل الاشتراك':'تم رفض طلب التجديد',status==='confirmed'?'تم تأكيد الدفع وتفعيل اشتراكك.':'تم رفض طلب التجديد. تواصل مع الإدارة عند الحاجة.',JSON.stringify({type:'renewal',requestId:x.id,status})]);await client.query('COMMIT');res.json({success:true,status,subscriptionId:sub?.id??null});}catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}finally{client.release();}}
router.post('/admin/renewal-requests/:id/confirm',(req,res,next)=>decideRenewal(req,res,next,'confirmed'));
router.post('/admin/renewal-requests/:id/reject',(req,res,next)=>decideRenewal(req,res,next,'rejected'));
router.get('/admin/settings/contact',async(_req,res,next)=>{try{
 const r=await query('SELECT key,value FROM sehati.app_settings ORDER BY key');
 const settings=Object.fromEntries(r.rows.map(x=>[x.key,x.value]));
 for(const [key,target] of [['payment_qr_storage_key','payment_qr_preview_url'],['developer_photo_storage_key','developer_photo_preview_url']]){
  if(settings[key]&&storageReady())settings[target]=await createDownloadUrl(settings[key]);
 }
 res.json({settings,storageConfigured:storageReady()});
 }catch(e){next(e);}});
router.post('/admin/assets/presign',async(req,res,next)=>{
 try{
  if(!storageReady())return res.status(503).json({error:'STORAGE_NOT_CONFIGURED',message:'تخزين الصور غير مهيأ على الخادم.'});
  const b=req.body||{},assetType=String(b.assetType||''),mimeType=String(b.mimeType||''),sizeBytes=Number(b.sizeBytes);
  const extensions={'image/jpeg':'jpg','image/png':'png','image/webp':'webp'};
  const maxBytes=assetType==='payment_qr'?2*1024*1024:5*1024*1024;
  if(!['payment_qr','developer_photo'].includes(assetType)||!extensions[mimeType]||!Number.isInteger(sizeBytes)||sizeBytes<1||sizeBytes>maxBytes)
   return res.status(400).json({error:'INVALID_IMAGE',message:'صيغة الصورة أو حجمها غير صالح.'});
  const id=randomUUID(),key='admin-assets/'+req.user.id+'/'+assetType+'/'+id+'.'+extensions[mimeType];
  const uploadUrl=await createUploadUrl(key,mimeType,sizeBytes);
  await query('INSERT INTO sehati.admin_asset_uploads(id,uploaded_by,asset_type,storage_key,mime_type,size_bytes,expires_at) VALUES($1,$2,$3,$4,$5,$6,now()+interval \'10 minutes\')',[id,req.user.id,assetType,key,mimeType,sizeBytes]);
  res.status(201).json({uploadId:id,uploadUrl,requiredHeaders:{'Content-Type':mimeType}});
 }catch(e){next(e);}
});
router.post('/admin/assets/complete',async(req,res,next)=>{
 const client=await pool.connect();let oldKey=null,newKey=null;
 try{
  if(!storageReady())return res.status(503).json({error:'STORAGE_NOT_CONFIGURED',message:'تخزين الصور غير مهيأ على الخادم.'});
  await client.query('BEGIN');
  const pending=await client.query('SELECT id,asset_type,storage_key,mime_type,size_bytes FROM sehati.admin_asset_uploads WHERE id=$1 AND uploaded_by=$2 AND completed_at IS NULL AND expires_at>now() FOR UPDATE',[req.body?.uploadId,req.user.id]);
  if(!pending.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'UPLOAD_NOT_FOUND',message:'طلب رفع الصورة غير موجود أو انتهت صلاحيته.'});}
  const upload=pending.rows[0];newKey=upload.storage_key;
  const object=await verifyUploadedObject(newKey);
  if(object.sizeBytes!==Number(upload.size_bytes)||object.mimeType!==upload.mime_type){
   await client.query('ROLLBACK');await deleteStoredObject(newKey).catch(()=>{});
   return res.status(400).json({error:'INVALID_UPLOADED_IMAGE',message:'الملف المرفوع لا يطابق بيانات الصورة المطلوبة.'});
  }
  const settingKey=upload.asset_type==='payment_qr'?'payment_qr_storage_key':'developer_photo_storage_key';
  const previous=await client.query('SELECT value #>> \'{}\' AS value FROM sehati.app_settings WHERE key=$1',[settingKey]);
  oldKey=previous.rows[0]?.value||null;
  await client.query('INSERT INTO sehati.app_settings(key,value,updated_by,updated_at) VALUES($1,$2::jsonb,$3,now()) ON CONFLICT(key) DO UPDATE SET value=EXCLUDED.value,updated_by=EXCLUDED.updated_by,updated_at=now()',[settingKey,JSON.stringify(newKey),req.user.id]);
  if(upload.asset_type==='developer_photo')await client.query("INSERT INTO sehati.app_settings(key,value,updated_by,updated_at) VALUES('developer_photo_url','\"\"'::jsonb,$1,now()) ON CONFLICT(key) DO UPDATE SET value=EXCLUDED.value,updated_by=EXCLUDED.updated_by,updated_at=now()",[req.user.id]);
  await client.query('UPDATE sehati.admin_asset_uploads SET completed_at=now() WHERE id=$1',[upload.id]);
  await audit(client,req.user.id,'admin.asset.updated','app_settings',upload.asset_type,{mimeType:upload.mime_type,sizeBytes:upload.size_bytes});
  await client.query('COMMIT');
  if(oldKey&&oldKey!==newKey)await deleteStoredObject(oldKey).catch(()=>{});
  res.json({success:true,assetType:upload.asset_type,previewUrl:await createDownloadUrl(newKey)});
 }catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}
 finally{client.release();}
});
router.delete('/admin/assets/:assetType',async(req,res,next)=>{
 try{
  const assetType=String(req.params.assetType||'');
  if(!['payment_qr','developer_photo'].includes(assetType))return res.status(400).json({error:'INVALID_ASSET_TYPE'});
  const settingKey=assetType==='payment_qr'?'payment_qr_storage_key':'developer_photo_storage_key';
  const previous=await query('SELECT value #>> \'{}\' AS value FROM sehati.app_settings WHERE key=$1',[settingKey]);
  await query('DELETE FROM sehati.app_settings WHERE key=$1',[settingKey]);
  if(assetType==='developer_photo')await query("UPDATE sehati.app_settings SET value='\"\"'::jsonb,updated_by=$1,updated_at=now() WHERE key='developer_photo_url'",[req.user.id]);
  const key=previous.rows[0]?.value;
  if(key&&storageReady())await deleteStoredObject(key).catch(()=>{});
  await query('INSERT INTO sehati.audit_logs(actor_user_id,action,entity_type,entity_id,metadata) VALUES($1,$2,$3,$4,$5::jsonb)',[req.user.id,'admin.asset.deleted','app_settings',assetType,JSON.stringify({assetType})]);
  res.json({success:true});
 }catch(e){next(e);}
});
router.put('/admin/settings/contact',async(req,res,next)=>{const client=await pool.connect();try{const b=req.body||{},photoUrl=String(b.developerPhotoUrl||'').trim();if(photoUrl){try{if(new URL(photoUrl).protocol!=='https:')throw new Error('invalid protocol');}catch(_){return res.status(400).json({error:'INVALID_DEVELOPER_PHOTO_URL',message:'رابط صورة المطوّر يجب أن يبدأ بـ HTTPS.'});}}const values={'contact_name':String(b.name||'').trim().slice(0,160),'contact_phone':String(b.phone||'').trim().slice(0,32),'sham_cash_code':String(b.shamCashCode||'').trim().slice(0,160),'contact_notes':String(b.notes||'').trim().slice(0,1000),'subscription_prices':String(b.subscriptionPrices||'').slice(0,3000),'price1':String(b.price1||'').trim().slice(0,160),'price2':String(b.price2||'').trim().slice(0,160),'price3':String(b.price3||'').trim().slice(0,160),'price6':String(b.price6||'').trim().slice(0,160),'price12':String(b.price12||'').trim().slice(0,160),'developer_name':String(b.developerName||'').trim().slice(0,160),'developer_bio':String(b.developerBio||'').trim().slice(0,500),'developer_photo_url':photoUrl.slice(0,1000)};await client.query('BEGIN');for(const [key,value] of Object.entries(values))await client.query('INSERT INTO sehati.app_settings(key,value,updated_by,updated_at) VALUES($1,$2::jsonb,$3,now()) ON CONFLICT(key) DO UPDATE SET value=EXCLUDED.value,updated_by=EXCLUDED.updated_by,updated_at=now()',[key,JSON.stringify(value),req.user.id]);await audit(client,req.user.id,'admin.settings.updated','app_settings','contact',{keys:Object.keys(values)});await client.query('COMMIT');res.json({success:true});}catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}finally{client.release();}});
router.get('/admin/monitoring',async(_req,res,next)=>{try{await query('SELECT 1');const r=await query("SELECT role,count(*)::int AS count FROM sehati.users GROUP BY role");res.json({database:'connected',counts:r.rows});}catch(e){res.status(503).json({database:'unavailable',counts:[]});}});
router.get('/admin/audit-logs',async(req,res,next)=>{try{const limit=Math.min(100,Math.max(1,Number(req.query.limit)||50)),offset=Math.max(0,Number(req.query.offset)||0);const r=await query('SELECT id,actor_user_id AS "actorUserId",action,entity_type AS "entityType",entity_id AS "entityId",metadata,created_at AS "createdAt" FROM sehati.audit_logs ORDER BY created_at DESC LIMIT $1 OFFSET $2',[limit,offset]);res.json({items:r.rows,limit,offset});}catch(e){next(e);}});
export default router;
