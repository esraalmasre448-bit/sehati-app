import { Router } from 'express';
import { randomUUID } from 'node:crypto';
import { pool,query } from '../db.js';
import { requireAuth,requireRole } from '../middleware/auth.js';
import { createUploadUrl,verifyUploadedObject,createDownloadUrl,deleteStoredObject,storageReady } from '../services/storage.js';

const router=Router();
router.use(requireAuth);
const allowedTypes=new Map([
 ['application/pdf','pdf'],['image/jpeg','jpg'],['image/png','png'],['image/webp','webp'],['application/dicom','dcm']
]);
const maxBytes=20*1024*1024;
function unavailable(res){return res.status(503).json({error:'STORAGE_NOT_CONFIGURED',message:'خدمة تخزين الملفات الطبية غير مهيأة على السيرفر بعد.'});}

router.post('/medical-files/presign',requireRole('patient'),async(req,res,next)=>{
 try{
  if(!storageReady())return unavailable(res);
  const name=String(req.body?.fileName||'').trim().replace(/[\\/\\\\]/g,'_').slice(0,255);
  const mime=String(req.body?.mimeType||'').toLowerCase(),size=Number(req.body?.sizeBytes);
  const category=String(req.body?.category||'other').slice(0,40);
  const ext=allowedTypes.get(mime);
  if(!name||!ext||!Number.isSafeInteger(size)||size<1||size>maxBytes)
   return res.status(400).json({error:'INVALID_FILE',message:'الملف غير مدعوم أو يتجاوز الحد الأقصى 20 ميغابايت.'});
  const familyId=req.body?.familyMemberId||null;
  if(familyId){const member=await query('SELECT 1 FROM sehati.family_members WHERE id=$1 AND owner_user_id=$2',[familyId,req.user.id]);if(!member.rowCount)return res.status(404).json({error:'FAMILY_MEMBER_NOT_FOUND',message:'فرد العائلة غير موجود.'});}
  const id=randomUUID(),key=`medical-files/${req.user.id}/${id}.${ext}`;
  const r=await query(`INSERT INTO sehati.medical_file_uploads(id,owner_user_id,family_member_id,uploaded_by,storage_key,original_name,mime_type,size_bytes,category,expires_at)
   VALUES($1,$2,$3,$2,$4,$5,$6,$7,$8,now()+interval '10 minutes') RETURNING id`,
   [id,req.user.id,familyId,key,name,mime,size,category]);
  const uploadUrl=await createUploadUrl(key,mime,size);
  res.status(201).json({uploadId:r.rows[0].id,uploadUrl,expiresInSeconds:300,requiredHeaders:{'Content-Type':mime}});
 }catch(e){if(e.message==='STORAGE_NOT_CONFIGURED')return unavailable(res);next(e);}
});
router.post('/medical-files/:id/complete',requireRole('patient'),async(req,res,next)=>{
 try{
  if(!storageReady())return unavailable(res);
  const pending=await query(`SELECT id,owner_user_id,storage_key,original_name,mime_type,size_bytes,category
   FROM sehati.medical_file_uploads WHERE id=$1 AND owner_user_id=$2 AND expires_at>now()`,[req.params.id,req.user.id]);
  if(!pending.rowCount)return res.status(404).json({error:'UPLOAD_NOT_FOUND',message:'جلسة رفع الملف غير موجودة أو انتهت.'});
  const p=pending.rows[0],object=await verifyUploadedObject(p.storage_key);
  if(object.sizeBytes!==Number(p.size_bytes)||object.mimeType!==p.mime_type){await deleteStoredObject(p.storage_key).catch(()=>{});await query('DELETE FROM sehati.medical_file_uploads WHERE id=$1',[p.id]);return res.status(400).json({error:'UPLOAD_MISMATCH',message:'الملف المرفوع لا يطابق البيانات المعلنة.'});}
  const client=await pool.connect();
  try{
   await client.query('BEGIN');
   const r=await client.query(`INSERT INTO sehati.medical_files(owner_user_id,family_member_id,uploaded_by,storage_key,original_name,mime_type,size_bytes,category)
    SELECT owner_user_id,family_member_id,uploaded_by,storage_key,original_name,mime_type,size_bytes,category FROM sehati.medical_file_uploads WHERE id=$1 AND owner_user_id=$2
    RETURNING id,original_name AS "fileName",mime_type AS "mimeType",size_bytes AS "sizeBytes",category,created_at AS "createdAt"`,[p.id,req.user.id]);
   await client.query('DELETE FROM sehati.medical_file_uploads WHERE id=$1',[p.id]);
   await client.query('COMMIT');res.status(201).json({item:r.rows[0]});
  }catch(e){await client.query('ROLLBACK').catch(()=>{});throw e;}finally{client.release();}
 }catch(e){next(e);}
});
router.get('/medical-files/eligible-doctors',requireRole('patient'),async(req,res,next)=>{
 try{
  const familyId=req.query.familyMemberId?String(req.query.familyMemberId):null;
  if(familyId){const member=await query('SELECT 1 FROM sehati.family_members WHERE id=$1 AND owner_user_id=$2',[familyId,req.user.id]);if(!member.rowCount)return res.status(404).json({error:'FAMILY_MEMBER_NOT_FOUND',message:'فرد العائلة غير موجود.'});}
  const r=await query(`SELECT DISTINCT u.id AS "doctorId",u.full_name AS name,s.name_ar AS specialty
   FROM sehati.appointments a JOIN sehati.users u ON u.id=a.doctor_id
   JOIN sehati.doctor_profiles dp ON dp.user_id=u.id LEFT JOIN sehati.specialties s ON s.id=dp.specialty_id
   WHERE a.patient_id=$1 AND ($2::uuid IS NULL OR a.family_member_id=$2) AND a.status IN ('confirmed','done') AND dp.approved=true
    AND EXISTS(SELECT 1 FROM sehati.subscriptions sub WHERE sub.doctor_id=u.id AND sub.status='active'
     AND (sub.starts_at IS NULL OR sub.starts_at<=now()) AND (sub.expires_at IS NULL OR sub.expires_at>now()))
   ORDER BY u.full_name`,[req.user.id,familyId]);res.json({items:r.rows});
 }catch(e){next(e);}
});
router.post('/medical-files/:id/share/:doctorId',requireRole('patient'),async(req,res,next)=>{
 try{
  const file=await query('SELECT family_member_id AS "familyMemberId" FROM sehati.medical_files WHERE id=$1 AND owner_user_id=$2',[req.params.id,req.user.id]);
  if(!file.rowCount)return res.status(404).json({error:'FILE_NOT_FOUND',message:'الملف غير موجود.'});
  const eligible=await query(`SELECT 1 FROM sehati.appointments a JOIN sehati.doctor_profiles dp ON dp.user_id=a.doctor_id
   WHERE a.patient_id=$1 AND a.doctor_id=$2 AND ($3::uuid IS NULL OR a.family_member_id=$3)
    AND a.status IN ('confirmed','done') AND dp.approved=true
    AND EXISTS(SELECT 1 FROM sehati.subscriptions sub WHERE sub.doctor_id=$2 AND sub.status='active'
     AND (sub.starts_at IS NULL OR sub.starts_at<=now()) AND (sub.expires_at IS NULL OR sub.expires_at>now()))`,[req.user.id,req.params.doctorId,file.rows[0].familyMemberId]);
  if(!eligible.rowCount)return res.status(403).json({error:'DOCTOR_NOT_ELIGIBLE',message:'لا يمكن مشاركة الملف مع طبيب لا يوجد معه موعد مؤهل.'});
  await query(`INSERT INTO sehati.medical_file_shares(file_id,patient_id,doctor_id,expires_at)
   VALUES($1,$2,$3,now()+interval '30 days')
   ON CONFLICT(file_id,doctor_id) DO UPDATE SET patient_id=EXCLUDED.patient_id,granted_at=now(),expires_at=EXCLUDED.expires_at,revoked_at=NULL`,
   [req.params.id,req.user.id,req.params.doctorId]);
  res.status(201).json({success:true,expiresInDays:30});
 }catch(e){next(e);}
});
router.get('/medical-files/:id/shares',requireRole('patient'),async(req,res,next)=>{
 try{
  const r=await query(`SELECT sh.doctor_id AS "doctorId",u.full_name AS "doctorName",sh.granted_at AS "grantedAt",sh.expires_at AS "expiresAt"
   FROM sehati.medical_file_shares sh JOIN sehati.users u ON u.id=sh.doctor_id
   JOIN sehati.medical_files f ON f.id=sh.file_id
   WHERE sh.file_id=$1 AND f.owner_user_id=$2 AND sh.revoked_at IS NULL AND sh.expires_at>now()
   ORDER BY u.full_name`,[req.params.id,req.user.id]);res.json({items:r.rows});
 }catch(e){next(e);}
});
router.delete('/medical-files/:id/share/:doctorId',requireRole('patient'),async(req,res,next)=>{
 try{
  const r=await query(`UPDATE sehati.medical_file_shares s SET revoked_at=now()
   FROM sehati.medical_files f WHERE s.file_id=f.id AND s.file_id=$1 AND s.doctor_id=$2
    AND s.patient_id=$3 AND f.owner_user_id=$3 AND s.revoked_at IS NULL`,
   [req.params.id,req.params.doctorId,req.user.id]);
  res.json({success:true,revoked:r.rowCount>0});
 }catch(e){next(e);}
});
router.get('/medical-files',requireRole('patient'),async(req,res,next)=>{
 try{const r=await query(`SELECT mf.id,mf.original_name AS "fileName",mf.mime_type AS "mimeType",mf.size_bytes AS "sizeBytes",mf.category,mf.family_member_id AS "familyMemberId",fm.full_name AS "familyMemberName",mf.created_at AS "createdAt"
  FROM sehati.medical_files mf LEFT JOIN sehati.family_members fm ON fm.id=mf.family_member_id AND fm.owner_user_id=mf.owner_user_id
  WHERE mf.owner_user_id=$1 ORDER BY mf.created_at DESC LIMIT 200`,[req.user.id]);res.json({items:r.rows});}
 catch(e){next(e);}
});
router.get('/medical-files/:id/download',requireRole('patient'),async(req,res,next)=>{
 try{if(!storageReady())return unavailable(res);const r=await query('SELECT storage_key,original_name AS "fileName",mime_type AS "mimeType" FROM sehati.medical_files WHERE id=$1 AND owner_user_id=$2',[req.params.id,req.user.id]);if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND',message:'الملف غير موجود.'});res.json({url:await createDownloadUrl(r.rows[0].storage_key),fileName:r.rows[0].fileName,mimeType:r.rows[0].mimeType,expiresInSeconds:120});}
 catch(e){next(e);}
});
router.delete('/medical-files/:id',requireRole('patient'),async(req,res,next)=>{
 try{const r=await query('SELECT storage_key FROM sehati.medical_files WHERE id=$1 AND owner_user_id=$2',[req.params.id,req.user.id]);if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND',message:'الملف غير موجود.'});await deleteStoredObject(r.rows[0].storage_key);await query('DELETE FROM sehati.medical_files WHERE id=$1 AND owner_user_id=$2',[req.params.id,req.user.id]);res.json({success:true});}
 catch(e){next(e);}
});
router.get('/doctor/patients/:patientId/medical-files',requireRole('doctor'),async(req,res,next)=>{
 try{
  const access=await query(`SELECT 1 FROM sehati.doctor_profiles dp WHERE dp.user_id=$1 AND dp.approved=true
   AND EXISTS(SELECT 1 FROM sehati.subscriptions s WHERE s.doctor_id=$1 AND s.status='active' AND (s.starts_at IS NULL OR s.starts_at<=now()) AND (s.expires_at IS NULL OR s.expires_at>now()))
   AND EXISTS(SELECT 1 FROM sehati.appointments a WHERE a.doctor_id=$1 AND a.patient_id=$2 AND a.status IN ('confirmed','done'))`,[req.user.id,req.params.patientId]);
  if(!access.rowCount)return res.status(403).json({error:'PATIENT_ACCESS_DENIED',message:'لا يوجد موعد مؤهل يتيح الوصول إلى ملفات هذا المريض.'});
  const r=await query(`SELECT mf.id,mf.original_name AS "fileName",mf.mime_type AS "mimeType",mf.size_bytes AS "sizeBytes",mf.category,mf.family_member_id AS "familyMemberId",fm.full_name AS "familyMemberName",mf.created_at AS "createdAt"
   FROM sehati.medical_files mf LEFT JOIN sehati.family_members fm ON fm.id=mf.family_member_id AND fm.owner_user_id=mf.owner_user_id WHERE mf.owner_user_id=$1 AND EXISTS(
    SELECT 1 FROM sehati.medical_file_shares sh WHERE sh.file_id=mf.id AND sh.patient_id=$1 AND sh.doctor_id=$2
     AND sh.revoked_at IS NULL AND sh.expires_at>now()
     AND EXISTS(SELECT 1 FROM sehati.appointments a WHERE a.patient_id=mf.owner_user_id AND a.doctor_id=$2 AND a.status IN ('confirmed','done') AND (mf.family_member_id IS NULL OR a.family_member_id=mf.family_member_id)))
   ORDER BY mf.created_at DESC LIMIT 200`,[req.params.patientId,req.user.id]);res.json({items:r.rows});
 }catch(e){next(e);}
});
router.get('/doctor/medical-files/:id/download',requireRole('doctor'),async(req,res,next)=>{
 try{
  if(!storageReady())return unavailable(res);
  const r=await query(`SELECT mf.storage_key,mf.original_name AS "fileName",mf.mime_type AS "mimeType"
   FROM sehati.medical_files mf WHERE mf.id=$1 AND EXISTS(
    SELECT 1 FROM sehati.medical_file_shares sh WHERE sh.file_id=mf.id AND sh.patient_id=mf.owner_user_id
     AND sh.doctor_id=$2 AND sh.revoked_at IS NULL AND sh.expires_at>now()
     AND EXISTS(SELECT 1 FROM sehati.doctor_profiles dp WHERE dp.user_id=$2 AND dp.approved=true)
     AND EXISTS(SELECT 1 FROM sehati.subscriptions sub WHERE sub.doctor_id=$2 AND sub.status='active'
       AND (sub.starts_at IS NULL OR sub.starts_at<=now()) AND (sub.expires_at IS NULL OR sub.expires_at>now()))
     AND EXISTS(SELECT 1 FROM sehati.appointments a WHERE a.patient_id=mf.owner_user_id AND a.doctor_id=$2 AND a.status IN ('confirmed','done') AND (mf.family_member_id IS NULL OR a.family_member_id=mf.family_member_id)))`,[req.params.id,req.user.id]);
  if(!r.rowCount)return res.status(403).json({error:'FILE_ACCESS_DENIED',message:'لا تملك صلاحية الوصول إلى هذا الملف.'});
  res.json({url:await createDownloadUrl(r.rows[0].storage_key),fileName:r.rows[0].fileName,mimeType:r.rows[0].mimeType,expiresInSeconds:120});
 }catch(e){next(e);}
});
export default router;
