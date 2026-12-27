import { Router } from 'express';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { createHash, randomBytes, randomInt, randomUUID, timingSafeEqual } from 'node:crypto';
import { pool, query } from '../db.js';
import { requireAuth } from '../middleware/auth.js';
import { sendPasswordResetCode, sendEmailVerificationCode } from '../services/email.js';
import { storageReady, deleteStoredObject } from '../services/storage.js';

const router=Router();
const emailPattern=/^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const sha256=(value)=>createHash('sha256').update(value).digest('hex');
function publicUser(row){return{id:row.id,uid:row.id,name:row.full_name,fullName:row.full_name,email:row.email,phone:row.phone,role:row.role,accountType:row.provider_type||row.role};}
function issueAccessToken(user){return jwt.sign({role:user.role},process.env.JWT_ACCESS_SECRET,{subject:user.id,expiresIn:process.env.JWT_ACCESS_TTL||'15m',algorithm:'HS256'});}
function refreshExpiry(){const days=Math.min(90,Math.max(1,Number(process.env.JWT_REFRESH_DAYS||30)));return new Date(Date.now()+days*86400000);}
async function createSession(user){
 const refreshToken=randomBytes(48).toString('base64url'),familyId=randomUUID(),expiresAt=refreshExpiry();
 await query('INSERT INTO sehati.refresh_tokens(user_id,token_hash,family_id,expires_at) VALUES($1,$2,$3,$4)',[user.id,sha256(refreshToken),familyId,expiresAt]);
 return{accessToken:issueAccessToken(user),refreshToken,refreshExpiresAt:expiresAt.toISOString(),user:publicUser(user)};
}
async function issueEmailVerification(userId,email){
 const recent=await query("SELECT count(*)::int AS total, max(created_at) AS latest FROM sehati.email_verification_codes WHERE user_id=$1 AND created_at>now()-interval '24 hours'",[userId]);
 const total=Number(recent.rows[0]?.total||0),latest=recent.rows[0]?.latest;
 if(latest&&Date.now()-new Date(latest).getTime()<60000)throw Object.assign(new Error('EMAIL_CODE_COOLDOWN'),{code:'EMAIL_CODE_COOLDOWN'});
 if(total>=5)throw Object.assign(new Error('EMAIL_CODE_RATE_LIMIT'),{code:'EMAIL_CODE_RATE_LIMIT'});
 const code=String(randomInt(100000,1000000));
 const inserted=await query("INSERT INTO sehati.email_verification_codes(user_id,code_hash,expires_at) VALUES($1,$2,now()+interval '15 minutes') RETURNING id",[userId,sha256(code)]);
 if(process.env.NODE_ENV!=='test'){
  try{await sendEmailVerificationCode(email,code);}
  catch(error){await query('DELETE FROM sehati.email_verification_codes WHERE id=$1',[inserted.rows[0].id]);if(error.message!=='EMAIL_PROVIDER_NOT_CONFIGURED')throw Object.assign(new Error('EMAIL_DELIVERY_FAILED'),{cause:error});throw error;}
 }
 return code;
}
router.post('/register',async(req,res,next)=>{
 const client=await pool.connect();
 try{
  const name=String(req.body?.name||'').trim().slice(0,160),email=String(req.body?.email||'').trim().toLowerCase(),phone=String(req.body?.phone||'').trim().slice(0,32)||null,password=String(req.body?.password||''),requested=String(req.body?.accountType||'patient').toLowerCase(),role=requested==='clinic'?'doctor':requested,specialtyId=req.body?.specialtyId==null?'':String(req.body.specialtyId).trim();
  if(name.length<2||!emailPattern.test(email)||password.length<10||!['patient','doctor'].includes(role)||((role==='doctor')&&!specialtyId))return res.status(400).json({error:'VALIDATION_ERROR',message:'تحقق من الاسم والبريد وكلمة المرور ونوع الحساب والتخصص المهني.'});
  const passwordHash=await bcrypt.hash(password,12);
  await client.query('BEGIN');
  if(role==='doctor'){
   const specialty=await client.query('SELECT id FROM sehati.specialties WHERE id=$1 AND is_active=true',[specialtyId]);
   if(!specialty.rowCount){await client.query('ROLLBACK');return res.status(400).json({error:'INVALID_SPECIALTY',message:'اختر تخصصاً طبياً صحيحاً من القائمة.'});}
  }
  const created=await client.query('INSERT INTO sehati.users(email,phone,password_hash,full_name,role) VALUES($1,$2,$3,$4,$5) RETURNING id,full_name,email,phone,role',[email,phone,passwordHash,name,role]);
  const user=created.rows[0];
  if(role==='patient')await client.query('INSERT INTO sehati.patient_profiles(user_id) VALUES($1)',[user.id]);
  if(role==='doctor')await client.query("INSERT INTO sehati.doctor_profiles(user_id,provider_type,specialty_id,approval_status,approved) VALUES($1,$2,$3,'pending',false)",[user.id,requested,specialtyId]);
  user.provider_type=requested;
  await client.query(`INSERT INTO sehati.notifications(user_id,title,body,data)
    SELECT id,'مستخدم جديد','تم تسجيل حساب جديد: '||$1,jsonb_build_object('type','new_user','userId',$2::text,'role',$3::text,'accountType',$4::text)
    FROM sehati.users WHERE role='admin'`,[name,user.id,role,requested]);
  await client.query('COMMIT');
  try{
   const verificationCode=await issueEmailVerification(user.id,email);
   return res.status(202).json({verificationRequired:true,email,message:'أرسلنا رمز التحقق إلى بريدك الإلكتروني.',...(process.env.NODE_ENV==='test'?{testCode:verificationCode}:{})});
  }catch(error){
   if(error.code==='EMAIL_CODE_COOLDOWN')return res.status(429).json({error:error.code,message:'انتظر دقيقة قبل طلب رمز جديد.'});
   if(error.code==='EMAIL_CODE_RATE_LIMIT')return res.status(429).json({error:error.code,message:'وصلت إلى الحد اليومي لإرسال رموز التحقق.'});
   if(error.message==='EMAIL_PROVIDER_NOT_CONFIGURED')return res.status(503).json({error:'EMAIL_PROVIDER_NOT_CONFIGURED',message:'الحساب أُنشئ، لكن خدمة البريد غير مهيأة. يمكنك طلب الرمز لاحقاً.'});
   if(error.message==='EMAIL_DELIVERY_FAILED')return res.status(503).json({error:'EMAIL_DELIVERY_FAILED',message:'الحساب أُنشئ لكن تعذر إرسال رسالة التحقق. أعد المحاولة بعد قليل.'});
   throw error;
  }
 }catch(e){await client.query('ROLLBACK').catch(()=>{});if(e.code==='23505')return res.status(409).json({error:'ACCOUNT_EXISTS',message:'البريد أو رقم الهاتف مستخدم مسبقاً.'});next(e);}
 finally{client.release();}
});
router.post('/request-email-verification',async(req,res,next)=>{
 try{
  const email=String(req.body?.email||'').trim().toLowerCase();
  if(!emailPattern.test(email))return res.status(400).json({error:'INVALID_EMAIL',message:'أدخل بريداً إلكترونياً صحيحاً.'});
  const found=await query('SELECT id,email_verified_at FROM sehati.users WHERE email=$1 AND is_active=true',[email]);
  if(!found.rowCount||found.rows[0].email_verified_at)return res.json({success:true,message:'إذا كان الحساب بحاجة إلى التحقق، فسيصلك رمز على البريد.'});
  await issueEmailVerification(found.rows[0].id,email);
  return res.json({success:true,message:'أرسلنا رمز التحقق إلى بريدك الإلكتروني.'});
 }catch(e){
  if(e.code==='EMAIL_CODE_COOLDOWN')return res.status(429).json({error:e.code,message:'انتظر دقيقة قبل طلب رمز جديد.'});
  if(e.code==='EMAIL_CODE_RATE_LIMIT')return res.status(429).json({error:e.code,message:'وصلت إلى الحد اليومي لإرسال رموز التحقق.'});
  if(e.message==='EMAIL_PROVIDER_NOT_CONFIGURED')return res.status(503).json({error:e.message,message:'خدمة البريد غير مهيأة على السيرفر حالياً.'});
  if(e.message==='EMAIL_DELIVERY_FAILED')return res.status(503).json({error:e.message,message:'تعذر إرسال رسالة التحقق. أعد المحاولة بعد قليل.'});
  next(e);
 }
});
router.post('/verify-email',async(req,res,next)=>{
 const email=String(req.body?.email||'').trim().toLowerCase(),code=String(req.body?.code||'').trim();
 if(!emailPattern.test(email)||!/^[0-9]{6}$/.test(code))return res.status(400).json({error:'VALIDATION_ERROR',message:'أدخل البريد ورمز التحقق المكوّن من 6 أرقام.'});
 const client=await pool.connect();
 try{
  await client.query('BEGIN');
  const found=await client.query(`SELECT c.id,c.user_id,c.code_hash,c.expires_at,c.attempts,u.full_name,u.email,u.phone,u.role,u.is_active,u.email_verified_at,dp.provider_type
   FROM sehati.email_verification_codes c JOIN sehati.users u ON u.id=c.user_id
   LEFT JOIN sehati.doctor_profiles dp ON dp.user_id=u.id
   WHERE u.email=$1 AND u.is_active=true AND u.email_verified_at IS NULL AND c.expires_at>now() AND c.attempts<5
   ORDER BY c.created_at DESC LIMIT 1 FOR UPDATE OF c`,[email]);
  if(!found.rowCount){await client.query('ROLLBACK');return res.status(400).json({error:'INVALID_OR_EXPIRED_CODE',message:'رمز التحقق غير صحيح أو منتهي الصلاحية.'});}
  const row=found.rows[0],expected=Buffer.from(sha256(code)),actual=Buffer.from(row.code_hash);
  if(actual.length!==expected.length||!timingSafeEqual(actual,expected)){
   await client.query('UPDATE sehati.email_verification_codes SET attempts=attempts+1 WHERE id=$1',[row.id]);
   await client.query('COMMIT');
   return res.status(400).json({error:'INVALID_OR_EXPIRED_CODE',message:'رمز التحقق غير صحيح أو منتهي الصلاحية.'});
  }
  await client.query('UPDATE sehati.users SET email_verified_at=now(),updated_at=now() WHERE id=$1',[row.user_id]);
  await client.query('DELETE FROM sehati.email_verification_codes WHERE user_id=$1',[row.user_id]);
  await client.query('COMMIT');
  return res.json(await createSession({...row,id:row.user_id}));
 }catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}
 finally{client.release();}
});
router.post('/login',async(req,res,next)=>{
 try{
  const email=String(req.body?.email||'').trim().toLowerCase(),password=String(req.body?.password||'');
  const r=await query('SELECT u.id,u.full_name,u.email,u.phone,u.role,u.password_hash,u.is_active,u.email_verified_at,dp.provider_type FROM sehati.users u LEFT JOIN sehati.doctor_profiles dp ON dp.user_id=u.id WHERE u.email=$1',[email]),user=r.rows[0];
  if(!user||!user.is_active||!(await bcrypt.compare(password,user.password_hash)))return res.status(401).json({error:'INVALID_CREDENTIALS',message:'البريد الإلكتروني أو كلمة المرور غير صحيحة.'});
  if(!user.email_verified_at)return res.status(403).json({error:'EMAIL_NOT_VERIFIED',message:'تحقق من بريدك الإلكتروني قبل تسجيل الدخول.'});
  await query('UPDATE sehati.users SET last_login_at=now() WHERE id=$1',[user.id]);
  return res.json(await createSession(user));
 }catch(e){next(e);}
});
router.post('/refresh',async(req,res,next)=>{
 const token=String(req.body?.refreshToken||'');if(token.length<40||token.length>256)return res.status(401).json({error:'INVALID_REFRESH_TOKEN',message:'الجلسة انتهت. سجّل الدخول مجدداً.'});
 const client=await pool.connect();
 try{
  await client.query('BEGIN');
  const found=await client.query(`SELECT rt.id AS refresh_id,rt.user_id,rt.family_id,rt.expires_at,rt.revoked_at,u.full_name,u.email,u.phone,u.role,u.is_active,u.email_verified_at,dp.provider_type
   FROM sehati.refresh_tokens rt JOIN sehati.users u ON u.id=rt.user_id LEFT JOIN sehati.doctor_profiles dp ON dp.user_id=u.id WHERE rt.token_hash=$1 FOR UPDATE OF rt`,[sha256(token)]);
  if(!found.rowCount){await client.query('ROLLBACK');return res.status(401).json({error:'INVALID_REFRESH_TOKEN',message:'الجلسة غير صالحة.'});}
  const row=found.rows[0];
  if(row.revoked_at){await client.query('UPDATE sehati.refresh_tokens SET revoked_at=COALESCE(revoked_at,now()) WHERE family_id=$1',[row.family_id]);await client.query('COMMIT');return res.status(401).json({error:'REFRESH_REUSE_DETECTED',message:'تم إنهاء الجلسة لأسباب أمنية. سجّل الدخول مجدداً.'});}
  if(new Date(row.expires_at)<=new Date()||!row.is_active||!row.email_verified_at){await client.query('UPDATE sehati.refresh_tokens SET revoked_at=now() WHERE family_id=$1 AND revoked_at IS NULL',[row.family_id]);await client.query('COMMIT');return res.status(401).json({error:'REFRESH_EXPIRED',message:'انتهت الجلسة. سجّل الدخول مجدداً.'});}
  await client.query('UPDATE sehati.refresh_tokens SET revoked_at=now() WHERE id=$1',[row.refresh_id]);
  const refreshToken=randomBytes(48).toString('base64url'),expiresAt=refreshExpiry();
  await client.query('INSERT INTO sehati.refresh_tokens(user_id,token_hash,family_id,expires_at) VALUES($1,$2,$3,$4)',[row.user_id,sha256(refreshToken),row.family_id,expiresAt]);
  await client.query('COMMIT');
  const user={id:row.user_id,full_name:row.full_name,email:row.email,phone:row.phone,role:row.role,provider_type:row.provider_type};
  res.json({accessToken:issueAccessToken(user),refreshToken,refreshExpiresAt:expiresAt.toISOString(),user:publicUser(user)});
 }catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}
 finally{client.release();}
});
router.get('/me',requireAuth,async(req,res)=>res.json({user:publicUser(req.user)}));

/** Preserve clinical history while removing account credentials and private data. */
router.delete('/me',requireAuth,async(req,res,next)=>{
 const password=String(req.body?.password||'');
 if(!password)return res.status(400).json({error:'PASSWORD_REQUIRED',message:'أدخل كلمة المرور لتأكيد حذف الحساب.'});
 if(req.user.role==='admin')return res.status(403).json({error:'ADMIN_ACCOUNT_PROTECTED',message:'لا يمكن حذف حساب الإدارة من داخل التطبيق.'});
 const client=await pool.connect();
 try{
  await client.query('BEGIN');
  const found=await client.query('SELECT id,email,password_hash,role FROM sehati.users WHERE id=$1 AND is_active=true FOR UPDATE',[req.user.id]);
  if(!found.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'ACCOUNT_NOT_FOUND',message:'الحساب غير موجود أو محذوف مسبقاً.'});}
  const account=found.rows[0];
  if(!(await bcrypt.compare(password,account.password_hash))){await client.query('ROLLBACK');return res.status(401).json({error:'INVALID_PASSWORD',message:'كلمة المرور غير صحيحة.'});}
  const objects=await client.query("SELECT storage_key FROM sehati.medical_files WHERE owner_user_id=$1 OR uploaded_by=$1 UNION SELECT storage_key FROM sehati.medical_file_uploads WHERE owner_user_id=$1 OR uploaded_by=$1",[account.id]);
  if(objects.rowCount&&!storageReady()){
   await client.query('ROLLBACK');
   return res.status(503).json({error:'STORAGE_NOT_CONFIGURED',message:'لا يمكن إكمال الحذف بأمان لأن خدمة الملفات غير متاحة حالياً. لم يُحذف الحساب.'});
  }
  for(const item of objects.rows){
   try{await deleteStoredObject(item.storage_key);}
   catch(_){await client.query('ROLLBACK');return res.status(503).json({error:'STORAGE_DELETE_FAILED',message:'تعذر حذف أحد الملفات من التخزين. لم يُحذف الحساب؛ حاول مجدداً.'});}
  }
  await client.query('DELETE FROM sehati.medical_file_shares WHERE patient_id=$1 OR doctor_id=$1',[account.id]);
  await client.query('DELETE FROM sehati.health_profile_shares WHERE patient_id=$1 OR doctor_id=$1',[account.id]);
  await client.query('DELETE FROM sehati.medical_files WHERE owner_user_id=$1 OR uploaded_by=$1',[account.id]);
  await client.query('DELETE FROM sehati.medical_file_uploads WHERE owner_user_id=$1 OR uploaded_by=$1',[account.id]);
  await client.query('DELETE FROM sehati.conversations WHERE patient_id=$1 OR doctor_id=$1',[account.id]);
  await client.query('DELETE FROM sehati.patient_favorites WHERE patient_id=$1 OR doctor_id=$1',[account.id]);
  await client.query('DELETE FROM sehati.notifications WHERE user_id=$1',[account.id]);
  await client.query('DELETE FROM sehati.refresh_tokens WHERE user_id=$1',[account.id]);
  await client.query('DELETE FROM sehati.email_verification_codes WHERE user_id=$1',[account.id]);
  await client.query('DELETE FROM sehati.password_reset_codes WHERE user_id=$1',[account.id]);
  await client.query('DELETE FROM sehati.medication_plans WHERE owner_user_id=$1',[account.id]);
  await client.query('DELETE FROM sehati.health_profiles WHERE owner_user_id=$1',[account.id]);
  await client.query('DELETE FROM sehati.family_members WHERE owner_user_id=$1',[account.id]);
  if(account.role==='patient'){
   await client.query("UPDATE sehati.appointments SET patient_name_snapshot='حساب محذوف',note=NULL WHERE patient_id=$1",[account.id]);
  }else if(account.role==='doctor'){
   await client.query("UPDATE sehati.appointments SET doctor_name_snapshot='حساب محذوف',clinic_snapshot=NULL,address_snapshot=NULL WHERE doctor_id=$1",[account.id]);
   await client.query("UPDATE sehati.subscriptions SET status='cancelled',updated_at=now() WHERE doctor_id=$1 AND status IN ('active','pending')",[account.id]);
   await client.query("UPDATE sehati.renewal_requests SET status='rejected',decided_by=NULL,decided_at=now() WHERE doctor_id=$1 AND status='pending'",[account.id]);
   await client.query('DELETE FROM sehati.doctor_workplace_presence WHERE doctor_id=$1',[account.id]);
   await client.query('DELETE FROM sehati.doctor_workplaces WHERE doctor_id=$1',[account.id]);
   await client.query('DELETE FROM sehati.doctor_branches WHERE doctor_id=$1',[account.id]);
  }
  await client.query('DELETE FROM sehati.patient_profiles WHERE user_id=$1',[account.id]);
  await client.query('DELETE FROM sehati.doctor_profiles WHERE user_id=$1',[account.id]);
  await client.query('UPDATE sehati.audit_logs SET actor_user_id=NULL WHERE actor_user_id=$1',[account.id]);
  const replacementHash=await bcrypt.hash(randomBytes(48).toString('base64url'),12);
  await client.query("UPDATE sehati.users SET full_name='حساب محذوف',email=NULL,phone=NULL,password_hash=$2,is_active=false,email_verified_at=NULL,phone_verified_at=NULL,deleted_at=now(),updated_at=now() WHERE id=$1",[account.id,replacementHash]);
  await client.query('COMMIT');
  res.json({success:true,anonymized:true,medicalHistoryRetained:true,message:'تم حذف بيانات الحساب الشخصية وتعطيل الدخول، مع الاحتفاظ بسجلات المواعيد والوصفات الطبية اللازمة للسجل الصحي.'});
 }catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}
 finally{client.release();}
});
router.post('/logout',requireAuth,async(req,res,next)=>{
 try{const token=String(req.body?.refreshToken||'');if(token)await query('UPDATE sehati.refresh_tokens SET revoked_at=COALESCE(revoked_at,now()) WHERE user_id=$1 AND token_hash=$2',[req.user.id,sha256(token)]);else await query('UPDATE sehati.refresh_tokens SET revoked_at=now() WHERE user_id=$1 AND revoked_at IS NULL',[req.user.id]);res.json({success:true});}
 catch(e){next(e);}
});
router.post('/forgot-password',async(req,res,next)=>{
 try{
  if(!process.env.SMTP_HOST||!process.env.SMTP_USER||!process.env.SMTP_PASS||!process.env.SMTP_FROM)return res.status(503).json({error:'EMAIL_PROVIDER_NOT_CONFIGURED',message:'خدمة البريد غير مهيأة على السيرفر حالياً.'});
  const email=String(req.body?.email||'').trim().toLowerCase();if(!emailPattern.test(email))return res.status(400).json({error:'INVALID_EMAIL',message:'أدخل بريداً إلكترونياً صحيحاً.'});
  const found=await query("SELECT id,email FROM sehati.users WHERE email=$1 AND is_active=true",[email]);
  if(found.rowCount){
   const code=String(randomInt(100000,1000000)),hash=sha256(code);
   await query('UPDATE sehati.password_reset_codes SET used_at=now() WHERE user_id=$1 AND used_at IS NULL',[found.rows[0].id]);
   await query('INSERT INTO sehati.password_reset_codes(user_id,code_hash,expires_at) VALUES($1,$2,now()+interval \'15 minutes\')',[found.rows[0].id,hash]);
   await sendPasswordResetCode(email,code);
  }
  res.json({success:true,message:'إذا كان البريد مسجلاً، فستصلك رسالة برمز الاستعادة.'});
 }catch(e){if(e.message==='EMAIL_PROVIDER_NOT_CONFIGURED')return res.status(503).json({error:'EMAIL_PROVIDER_NOT_CONFIGURED',message:'خدمة البريد غير مهيأة على السيرفر حالياً.'});next(e);}
});
router.post('/reset-password',async(req,res,next)=>{
 const email=String(req.body?.email||'').trim().toLowerCase(),code=String(req.body?.code||'').trim(),password=String(req.body?.newPassword||'');
 if(!emailPattern.test(email)||!/^\d{6}$/.test(code)||password.length<10)return res.status(400).json({error:'VALIDATION_ERROR',message:'تحقق من البريد ورمز الاستعادة. كلمة المرور الجديدة يجب ألا تقل عن 10 أحرف.'});
 const client=await pool.connect();
 try{
  await client.query('BEGIN');
  const found=await client.query(`SELECT pr.id,pr.user_id,pr.code_hash,pr.expires_at,pr.attempts,u.email
   FROM sehati.password_reset_codes pr JOIN sehati.users u ON u.id=pr.user_id
   WHERE u.email=$1 AND pr.used_at IS NULL AND pr.expires_at>now() AND pr.attempts<5
   ORDER BY pr.created_at DESC LIMIT 1 FOR UPDATE OF pr`,[email]);
  if(!found.rowCount){await client.query('ROLLBACK');return res.status(400).json({error:'INVALID_OR_EXPIRED_CODE',message:'رمز الاستعادة غير صحيح أو منتهي الصلاحية.'});}
  const row=found.rows[0],expected=Buffer.from(sha256(code)),actual=Buffer.from(row.code_hash);
  if(actual.length!==expected.length||!timingSafeEqual(actual,expected)){
   await client.query('UPDATE sehati.password_reset_codes SET attempts=attempts+1 WHERE id=$1',[row.id]);await client.query('COMMIT');
   return res.status(400).json({error:'INVALID_OR_EXPIRED_CODE',message:'رمز الاستعادة غير صحيح أو منتهي الصلاحية.'});
  }
  const hash=await bcrypt.hash(password,12);
  await client.query('UPDATE sehati.users SET password_hash=$2,updated_at=now() WHERE id=$1',[row.user_id,hash]);
  await client.query('UPDATE sehati.password_reset_codes SET used_at=now() WHERE user_id=$1 AND used_at IS NULL',[row.user_id]);
  await client.query('UPDATE sehati.refresh_tokens SET revoked_at=now() WHERE user_id=$1 AND revoked_at IS NULL',[row.user_id]);
  await client.query('COMMIT');res.json({success:true,message:'تم تغيير كلمة المرور. سجّل الدخول بكلمة المرور الجديدة.'});
 }catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}
 finally{client.release();}
});
export default router;
