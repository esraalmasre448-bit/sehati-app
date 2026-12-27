import { Router } from 'express';
import { pool, query } from '../db.js';
import { requireAuth, requireRole } from '../middleware/auth.js';
const router = Router();
router.use(requireAuth);


router.get('/emergency/doctors', requireRole('patient'), async (req,res,next) => {
  try {
    const result = await query(`
      SELECT u.id AS uid,u.full_name AS name,
        COALESCE(NULLIF(dp.profile_data->>'emergencyPhone',''),u.phone) AS phone,
        dp.city,dp.address,dp.clinic_name AS "clinicName",
        s.name_ar AS specialty,dp.profile_data->>'photo' AS photo
      FROM sehati.users u
      JOIN sehati.doctor_profiles dp ON dp.user_id=u.id
      LEFT JOIN sehati.specialties s ON s.id=dp.specialty_id
      WHERE u.is_active=true AND u.role='doctor' AND dp.approved=true
        AND dp.profile_data->>'emergency'='true'
        AND EXISTS(SELECT 1 FROM sehati.subscriptions sub WHERE sub.doctor_id=u.id AND sub.status='active'
          AND (sub.starts_at IS NULL OR sub.starts_at<=now()) AND (sub.expires_at IS NULL OR sub.expires_at>now()))
      ORDER BY u.full_name
      LIMIT 50
    `);
    res.json({items:result.rows});
  } catch(e) { next(e); }
});

router.get('/doctors', async (req,res,next) => {
  try {
    const term = String(req.query.query || '').trim().slice(0,100);
    const city = String(req.query.city || '').trim().slice(0,100);
    const specialty = String(req.query.specialty || '').trim().slice(0,100);
    const result = await query(`
      SELECT u.id AS uid,u.full_name AS name,dp.city,dp.address,dp.clinic_name AS "clinicName",
             s.name_ar AS specialty,dp.bio,dp.profile_data->>'photo' AS photo,dp.consultation_fee AS "consultationFee",
             dp.logo_path AS "logoPath",dp.is_available AS available,dp.work_days AS "workDays",
             dp.start_hour AS "startHour",dp.end_hour AS "endHour",dp.slot_minutes AS "slotMinutes",
             dp.daily_capacity AS "dailyCapacity",primary_branch.latitude,primary_branch.longitude
      FROM sehati.users u JOIN sehati.doctor_profiles dp ON dp.user_id=u.id
      LEFT JOIN sehati.specialties s ON s.id=dp.specialty_id
      LEFT JOIN LATERAL (
        SELECT b.latitude,b.longitude
        FROM sehati.doctor_branches b
        WHERE b.doctor_id=u.id
        ORDER BY b.is_primary DESC
        LIMIT 1
      ) primary_branch ON true
      WHERE u.is_active=true AND u.role='doctor' AND dp.approved=true
        AND EXISTS(SELECT 1 FROM sehati.subscriptions sub WHERE sub.doctor_id=u.id AND sub.status='active'
          AND (sub.starts_at IS NULL OR sub.starts_at<=now()) AND (sub.expires_at IS NULL OR sub.expires_at>now()))
        AND ($1='' OR u.full_name ILIKE '%'||$1||'%' OR dp.city ILIKE '%'||$1||'%' OR s.name_ar ILIKE '%'||$1||'%'
          OR EXISTS(SELECT 1 FROM sehati.doctor_branches b WHERE b.doctor_id=u.id AND (b.city ILIKE '%'||$1||'%' OR b.name ILIKE '%'||$1||'%')))
        AND ($2='' OR dp.city ILIKE '%'||$2||'%' OR EXISTS(SELECT 1 FROM sehati.doctor_branches b WHERE b.doctor_id=u.id AND b.city ILIKE '%'||$2||'%'))
        AND ($3='' OR s.name_ar=$3 OR ($3='الكلى والمسالك' AND s.name_ar IN ('كلية','مسالك بولية')))
      ORDER BY u.full_name LIMIT 100`,[term,city,specialty]);
    res.json({ items:result.rows });
  } catch(e) { next(e); }
});
router.get('/specialties/popular', async (_req,res,next) => {
  try {
    const r=await query(`
      SELECT s.name_ar AS name,COUNT(a.id)::int AS requests
      FROM sehati.specialties s
      LEFT JOIN sehati.doctor_profiles dp ON dp.specialty_id=s.id
      LEFT JOIN sehati.appointments a ON a.doctor_id=dp.user_id
        AND a.status IN ('pending','confirmed','done')
      WHERE s.is_active=true
      GROUP BY s.id,s.name_ar,s.sort_order
      ORDER BY requests DESC,s.sort_order,s.name_ar
    `);
    res.json({items:r.rows});
  } catch(e){next(e);}
});
router.get('/specialties', async (_req,res,next) => {
  try { const r=await query('SELECT id,name_ar AS name,name_en AS "nameEn",icon_key AS "iconKey" FROM sehati.specialties WHERE is_active=true ORDER BY sort_order,name_ar'); res.json({items:r.rows}); }
  catch(e){next(e);}
});

router.get('/health-profile', requireRole('patient'), async(req,res,next)=>{
  try { const r=await query(`SELECT blood_type AS "bloodType",allergies,chronic_conditions AS conditions,medical_history AS "medicalHistory",surgeries,notes,data FROM sehati.health_profiles WHERE owner_user_id=$1 AND family_member_id IS NULL ORDER BY updated_at DESC LIMIT 1`,[req.user.id]);res.json({profile:r.rows[0]||null});}
  catch(e){next(e);}
});
router.put('/health-profile', requireRole('patient'), async(req,res,next)=>{
  try {
    const b=req.body||{};
    await query(`INSERT INTO sehati.health_profiles(owner_user_id,blood_type,allergies,chronic_conditions,medical_history,surgeries,notes,data)
      VALUES($1,$2,$3,$4,$5,$6,$7,$8::jsonb)
      ON CONFLICT (owner_user_id) WHERE family_member_id IS NULL
      DO UPDATE SET blood_type=EXCLUDED.blood_type,allergies=EXCLUDED.allergies,
        chronic_conditions=EXCLUDED.chronic_conditions,medical_history=EXCLUDED.medical_history,
        surgeries=EXCLUDED.surgeries,notes=EXCLUDED.notes,data=EXCLUDED.data,updated_at=now()`,
      [req.user.id,String(b.bloodType||'').slice(0,8)||null,String(b.allergies||'').slice(0,2000)||null,String(b.conditions||'').slice(0,2000)||null,String(b.medicalHistory||'').slice(0,4000)||null,String(b.surgeries||'').slice(0,2000)||null,String(b.notes||'').slice(0,4000)||null,JSON.stringify({emergencyContact:String(b.emergencyContact||'').slice(0,32)})]);
    res.json({success:true});
  } catch(e){next(e);}
});
router.get('/prescriptions', requireRole('patient'), async(req,res,next)=>{
  try {const r=await query(`SELECT p.id,p.kind,p.document_text AS "documentText",p.appointment_id AS "appointmentId",
    p.diagnosis,p.instructions,p.issued_at AS "createdAt",p.status,
    COALESCE(json_agg(json_build_object('medicine',i.medicine,'dose',i.dose,'frequency',i.frequency,'duration',i.duration,'instructions',i.instructions) ORDER BY i.sort_order) FILTER(WHERE i.id IS NOT NULL),'[]') AS items
    FROM sehati.prescriptions p LEFT JOIN sehati.prescription_items i ON i.prescription_id=p.id
    WHERE p.patient_id=$1 AND p.patient_deleted_at IS NULL GROUP BY p.id ORDER BY p.issued_at DESC LIMIT 200`,[req.user.id]);res.json({items:r.rows});}
  catch(e){next(e);}
});

router.delete('/prescriptions/:id',requireRole('patient'),async(req,res,next)=>{
  try {
    const r=await query(`UPDATE sehati.prescriptions SET patient_deleted_at=now()
      WHERE id=$1 AND patient_id=$2 AND patient_deleted_at IS NULL RETURNING id`,[req.params.id,req.user.id]);
    if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND',message:'الوصفة غير موجودة.'});
    res.json({success:true,hiddenFor:'patient'});
  } catch(e){next(e);}
});
router.get('/patients/me/profile', requireRole('patient'), async (req,res,next) => {
  try { const r=await query('SELECT u.full_name AS name,u.email,u.phone,p.birth_date AS "birthDate",p.gender,p.blood_type AS "bloodType",p.city,p.address,p.emergency_phone AS "emergencyPhone",p.extra FROM sehati.users u JOIN sehati.patient_profiles p ON p.user_id=u.id WHERE u.id=$1',[req.user.id]); res.json({profile:r.rows[0]||null}); }
  catch(e){next(e);}
});
router.put('/patients/me/profile', requireRole('patient'), async (req,res,next) => {
  try {
    const b=req.body||{};
    const birthDate=String(b.birthDate||'').trim();
    if(birthDate){const parsed=new Date(birthDate+'T00:00:00Z');if(!/^\d{4}-\d{2}-\d{2}$/.test(birthDate)||Number.isNaN(parsed.getTime())||parsed.toISOString().slice(0,10)!==birthDate||birthDate>new Date().toISOString().slice(0,10))return res.status(400).json({error:'INVALID_BIRTH_DATE',message:'تاريخ الميلاد غير صالح.'});}
    const gender=String(b.gender||'').trim().toLowerCase();
    if(gender&&!['male','female','other'].includes(gender))return res.status(400).json({error:'INVALID_GENDER',message:'قيمة الجنس غير صالحة.'});
    await query(`UPDATE sehati.patient_profiles SET birth_date=$2,gender=$3,blood_type=$4,city=$5,address=$6,emergency_phone=$7,updated_at=now() WHERE user_id=$1`,
      [req.user.id,birthDate||null,gender||null,String(b.bloodType||'').slice(0,8)||null,String(b.city||'').slice(0,100)||null,String(b.address||'').slice(0,1000)||null,String(b.emergencyPhone||'').slice(0,32)||null]);
    res.json({success:true});
  } catch(e){next(e);}
});
router.get('/health-profile/shares',requireRole('patient'),async(req,res,next)=>{
 try{
  const r=await query(`SELECT u.id AS "doctorId",u.full_name AS name,s.name_ar AS specialty,
   hs.expires_at AS "expiresAt",(hs.revoked_at IS NULL AND hs.expires_at>now()) AS shared
   FROM sehati.appointments a JOIN sehati.users u ON u.id=a.doctor_id
   JOIN sehati.doctor_profiles dp ON dp.user_id=u.id LEFT JOIN sehati.specialties s ON s.id=dp.specialty_id
   LEFT JOIN sehati.health_profile_shares hs ON hs.patient_id=a.patient_id AND hs.doctor_id=a.doctor_id
   WHERE a.patient_id=$1 AND a.status IN ('confirmed','done') AND dp.approved=true
    AND EXISTS(SELECT 1 FROM sehati.subscriptions sub WHERE sub.doctor_id=u.id AND sub.status='active'
     AND (sub.starts_at IS NULL OR sub.starts_at<=now()) AND (sub.expires_at IS NULL OR sub.expires_at>now()))
   GROUP BY u.id,u.full_name,s.name_ar,hs.expires_at,hs.revoked_at ORDER BY u.full_name`,[req.user.id]);
  res.json({items:r.rows});
 }catch(e){next(e);}
});
router.post('/health-profile/share/:doctorId',requireRole('patient'),async(req,res,next)=>{
 try{
  const eligible=await query(`SELECT 1 FROM sehati.appointments a JOIN sehati.doctor_profiles dp ON dp.user_id=a.doctor_id
   WHERE a.patient_id=$1 AND a.doctor_id=$2 AND a.status IN ('confirmed','done') AND dp.approved=true
    AND EXISTS(SELECT 1 FROM sehati.subscriptions sub WHERE sub.doctor_id=$2 AND sub.status='active'
     AND (sub.starts_at IS NULL OR sub.starts_at<=now()) AND (sub.expires_at IS NULL OR sub.expires_at>now())) LIMIT 1`,
   [req.user.id,req.params.doctorId]);
  if(!eligible.rowCount)return res.status(403).json({error:'DOCTOR_NOT_ELIGIBLE',message:'لا يمكن مشاركة الملف إلا مع طبيب لديه موعد مؤكد أو مكتمل.'});
  await query(`INSERT INTO sehati.health_profile_shares(patient_id,doctor_id,granted_at,expires_at,revoked_at)
   VALUES($1,$2,now(),now()+interval '30 days',NULL)
   ON CONFLICT(patient_id,doctor_id) DO UPDATE SET granted_at=now(),expires_at=now()+interval '30 days',revoked_at=NULL`,
   [req.user.id,req.params.doctorId]);
  res.status(201).json({success:true,expiresInDays:30});
 }catch(e){next(e);}
});
router.delete('/health-profile/share/:doctorId',requireRole('patient'),async(req,res,next)=>{
 try{
  const r=await query('UPDATE sehati.health_profile_shares SET revoked_at=now() WHERE patient_id=$1 AND doctor_id=$2 AND revoked_at IS NULL AND expires_at>now() RETURNING doctor_id',[req.user.id,req.params.doctorId]);
  if(!r.rowCount)return res.status(404).json({error:'SHARE_NOT_FOUND',message:'لا توجد مشاركة نشطة لهذا الطبيب.'});
  res.json({success:true});
 }catch(e){next(e);}
});
router.get('/favorites',requireRole('patient'),async(req,res,next)=>{
  try{
    const r=await query(`SELECT f.doctor_id AS "doctorId",u.id AS uid,u.full_name AS name,
      s.name_ar AS specialty,dp.clinic_name AS "clinicName",dp.city,dp.address,
      dp.profile_data->>'photo' AS photo,f.created_at AS "savedAt"
      FROM sehati.patient_favorites f
      JOIN sehati.users u ON u.id=f.doctor_id
      JOIN sehati.doctor_profiles dp ON dp.user_id=u.id
      LEFT JOIN sehati.specialties s ON s.id=dp.specialty_id
      WHERE f.patient_id=$1 AND u.is_active=true AND dp.approved=true
      ORDER BY f.created_at DESC`,[req.user.id]);
    res.json({items:r.rows});
  }catch(e){next(e);}
});
router.post('/favorites/:doctorId',requireRole('patient'),async(req,res,next)=>{
  try{
    if(req.params.doctorId===req.user.id)return res.status(400).json({error:'INVALID_FAVORITE',message:'لا يمكنك إضافة حسابك إلى المفضلة.'});
    const doctor=await query("SELECT 1 FROM sehati.users u JOIN sehati.doctor_profiles dp ON dp.user_id=u.id WHERE u.id=$1 AND u.role='doctor' AND u.is_active=true AND dp.approved=true",[req.params.doctorId]);
    if(!doctor.rowCount)return res.status(404).json({error:'DOCTOR_NOT_FOUND',message:'الطبيب غير موجود أو غير معتمد.'});
    await query('INSERT INTO sehati.patient_favorites(patient_id,doctor_id) VALUES($1,$2) ON CONFLICT(patient_id,doctor_id) DO NOTHING',[req.user.id,req.params.doctorId]);
    res.status(201).json({success:true,doctorId:req.params.doctorId});
  }catch(e){next(e);}
});
router.delete('/favorites/:doctorId',requireRole('patient'),async(req,res,next)=>{
  try{
    const r=await query('DELETE FROM sehati.patient_favorites WHERE patient_id=$1 AND doctor_id=$2',[req.user.id,req.params.doctorId]);
    if(!r.rowCount)return res.status(404).json({error:'FAVORITE_NOT_FOUND',message:'الطبيب غير موجود في المفضلة.'});
    res.json({success:true});
  }catch(e){next(e);}
});
router.get('/family-members', requireRole('patient'), async(req,res,next)=>{
  try { const r=await query('SELECT id,full_name AS name,relation,birth_date AS "birthDate",gender,created_at AS "createdAt" FROM sehati.family_members WHERE owner_user_id=$1 ORDER BY created_at DESC',[req.user.id]);res.json({items:r.rows});}
  catch(e){next(e);}
});
router.post('/family-members', requireRole('patient'), async(req,res,next)=>{
  try {const name=String(req.body?.name||'').trim().slice(0,100),relation=String(req.body?.relation||'').trim().slice(0,40);
    if(!name||!relation)return res.status(400).json({error:'VALIDATION_ERROR',message:'الاسم وصلة القرابة مطلوبان.'});
    const r=await query('INSERT INTO sehati.family_members(owner_user_id,full_name,relation) VALUES($1,$2,$3) RETURNING id,full_name AS name,relation',[req.user.id,name,relation]);res.status(201).json({item:r.rows[0]});}
  catch(e){next(e);}
});
router.put('/family-members/:id', requireRole('patient'), async(req,res,next)=>{
  try {
    const name=String(req.body?.name||'').trim().slice(0,100);
    const relation=String(req.body?.relation||'').trim().slice(0,40);
    if(!name||!relation)return res.status(400).json({error:'VALIDATION_ERROR',message:'الاسم وصلة القرابة مطلوبان.'});
    const r=await query('UPDATE sehati.family_members SET full_name=$3,relation=$4,updated_at=now() WHERE id=$1 AND owner_user_id=$2 RETURNING id,full_name AS name,relation,birth_date AS "birthDate",gender',[req.params.id,req.user.id,name,relation]);
    if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND',message:'فرد العائلة غير موجود.'});
    res.json({item:r.rows[0]});
  } catch(e){next(e);}
});
router.delete('/family-members/:id', requireRole('patient'), async(req,res,next)=>{
  try {const r=await query('DELETE FROM sehati.family_members WHERE id=$1 AND owner_user_id=$2',[req.params.id,req.user.id]);if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND',message:'فرد العائلة غير موجود.'});res.json({success:true});}
  catch(e){next(e);}
});
router.get('/family-members/:id/health-profile',requireRole('patient'),async(req,res,next)=>{
 try{
  const member=await query('SELECT 1 FROM sehati.family_members WHERE id=$1 AND owner_user_id=$2',[req.params.id,req.user.id]);
  if(!member.rowCount)return res.status(404).json({error:'FAMILY_MEMBER_NOT_FOUND',message:'فرد العائلة غير موجود.'});
  const r=await query(`SELECT blood_type AS "bloodType",allergies,chronic_conditions AS conditions,medical_history AS "medicalHistory",surgeries,notes,data
   FROM sehati.health_profiles WHERE owner_user_id=$1 AND family_member_id=$2 LIMIT 1`,[req.user.id,req.params.id]);
  const p=r.rows[0]||null;if(p)p.emergencyContact=p.data?.emergencyContact||'';res.json({profile:p});
 }catch(e){next(e);}
});
router.put('/family-members/:id/health-profile',requireRole('patient'),async(req,res,next)=>{
 try{
  const member=await query('SELECT 1 FROM sehati.family_members WHERE id=$1 AND owner_user_id=$2',[req.params.id,req.user.id]);
  if(!member.rowCount)return res.status(404).json({error:'FAMILY_MEMBER_NOT_FOUND',message:'فرد العائلة غير موجود.'});
  const b=req.body||{};
  await query(`INSERT INTO sehati.health_profiles(owner_user_id,family_member_id,blood_type,allergies,chronic_conditions,medical_history,surgeries,notes,data)
   VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9::jsonb)
   ON CONFLICT(family_member_id) WHERE family_member_id IS NOT NULL
   DO UPDATE SET blood_type=EXCLUDED.blood_type,allergies=EXCLUDED.allergies,chronic_conditions=EXCLUDED.chronic_conditions,
    medical_history=EXCLUDED.medical_history,surgeries=EXCLUDED.surgeries,notes=EXCLUDED.notes,data=EXCLUDED.data,updated_at=now()`,
   [req.user.id,req.params.id,String(b.bloodType||'').slice(0,8)||null,String(b.allergies||'').slice(0,2000)||null,
    String(b.conditions||'').slice(0,2000)||null,String(b.medicalHistory||'').slice(0,4000)||null,
    String(b.surgeries||'').slice(0,2000)||null,String(b.notes||'').slice(0,4000)||null,
    JSON.stringify({emergencyContact:String(b.emergencyContact||'').slice(0,32)})]);
  res.json({success:true});
 }catch(e){next(e);}
});
router.get('/medication-plans', requireRole('patient'), async(req,res,next)=>{
  try {const r=await query(`SELECT mp.id,mp.family_member_id AS "familyMemberId",fm.full_name AS "familyMemberName",mp.medicine,mp.dose,mp.time_label AS time,to_char(mp.end_date,'YYYY-MM-DD') AS "endDate",mp.active,mp.archived,mp.created_at AS "createdAt",mp.updated_at AS "updatedAt"
    FROM sehati.medication_plans mp LEFT JOIN sehati.family_members fm ON fm.id=mp.family_member_id
    WHERE mp.owner_user_id=$1 ORDER BY mp.created_at DESC`,[req.user.id]);res.json({items:r.rows});}
  catch(e){next(e);}
});
router.post('/medication-plans', requireRole('patient'), async(req,res,next)=>{
  try {
    const b=req.body||{},medicine=String(b.medicine||'').trim().slice(0,100),dose=String(b.dose||'').trim().slice(0,80),time=String(b.time||'').trim().slice(0,40),familyId=b.familyMemberId||null,endDate=String(b.endDate||'').trim()||null;
    const times=time.split(',').map(x=>x.trim()).filter(Boolean);
    const validTimes=times.length>0&&times.length<=4&&new Set(times).size===times.length&&times.every(x=>/^(?:[01]\d|2[0-3]):[0-5]\d$/.test(x));
    if(!medicine||!dose||!validTimes)return res.status(400).json({error:'VALIDATION_ERROR',message:'أدخل اسم الدواء والجرعة وما يصل إلى أربعة أوقات صحيحة بصيغة HH:mm.'});
    if(endDate){const parsed=new Date(endDate+'T00:00:00Z');if(!/^\d{4}-\d{2}-\d{2}$/.test(endDate)||Number.isNaN(parsed.getTime())||parsed.toISOString().slice(0,10)!==endDate)return res.status(400).json({error:'INVALID_END_DATE',message:'تاريخ انتهاء الخطة غير صالح.'});}
    if(familyId){const member=await query('SELECT 1 FROM sehati.family_members WHERE id=$1 AND owner_user_id=$2',[familyId,req.user.id]);if(!member.rowCount)return res.status(404).json({error:'FAMILY_MEMBER_NOT_FOUND',message:'فرد العائلة غير موجود.'});}
    const r=await query(`INSERT INTO sehati.medication_plans(owner_user_id,family_member_id,medicine,dose,time_label,end_date) VALUES($1,$2,$3,$4,$5,$6) RETURNING id,family_member_id AS "familyMemberId",medicine,dose,time_label AS time,to_char(end_date,'YYYY-MM-DD') AS "endDate",active,archived`,[req.user.id,familyId,medicine,dose,time,endDate]);res.status(201).json({item:r.rows[0]});}
  catch(e){next(e);}
});
router.patch('/medication-plans/:id', requireRole('patient'), async(req,res,next)=>{
  try {const b=req.body||{},r=await query('UPDATE sehati.medication_plans SET active=COALESCE($3,active),archived=COALESCE($4,archived),archived_at=CASE WHEN COALESCE($4,archived) THEN now() ELSE NULL END WHERE id=$1 AND owner_user_id=$2 RETURNING id,active,archived',[req.params.id,req.user.id,typeof b.active==='boolean'?b.active:null,typeof b.archived==='boolean'?b.archived:null]);if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND',message:'خطة الدواء غير موجودة.'});res.json({item:r.rows[0]});}
  catch(e){next(e);}
});
router.delete('/medication-plans/:id', requireRole('patient'), async(req,res,next)=>{
  try {const r=await query('DELETE FROM sehati.medication_plans WHERE id=$1 AND owner_user_id=$2',[req.params.id,req.user.id]);if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND',message:'خطة الدواء غير موجودة.'});res.json({success:true});}
  catch(e){next(e);}
});
router.get('/patients/me/export', requireRole('patient'), async(req,res,next)=>{
  const client = await pool.connect();
  try {
    await client.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
    const user = await client.query(`SELECT id,full_name AS name,email,phone,created_at AS "createdAt"
      FROM sehati.users WHERE id=$1 AND is_active=true`,[req.user.id]);
    if(!user.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'ACCOUNT_NOT_FOUND',message:'الحساب غير موجود.'});}
    const profile = await client.query('SELECT birth_date AS "birthDate",gender,blood_type AS "bloodType",city,address,emergency_phone AS "emergencyPhone",extra FROM sehati.patient_profiles WHERE user_id=$1',[req.user.id]);
    const healthProfiles = await client.query('SELECT family_member_id AS "familyMemberId",blood_type AS "bloodType",allergies,chronic_conditions AS conditions,medical_history AS "medicalHistory",surgeries,notes,data,updated_at AS "updatedAt" FROM sehati.health_profiles WHERE owner_user_id=$1 ORDER BY updated_at DESC',[req.user.id]);
    const familyMembers = await client.query('SELECT id,full_name AS name,relation,birth_date AS "birthDate",gender,created_at AS "createdAt" FROM sehati.family_members WHERE owner_user_id=$1 ORDER BY created_at',[req.user.id]);
    const medicationPlans = await client.query('SELECT mp.id,mp.family_member_id AS "familyMemberId",fm.full_name AS "familyMemberName",mp.medicine,mp.dose,mp.time_label AS time,mp.end_date AS "endDate",mp.active,mp.archived,mp.created_at AS "createdAt",mp.updated_at AS "updatedAt" FROM sehati.medication_plans mp LEFT JOIN sehati.family_members fm ON fm.id=mp.family_member_id AND fm.owner_user_id=mp.owner_user_id WHERE mp.owner_user_id=$1 ORDER BY mp.created_at',[req.user.id]);
    const appointments = await client.query('SELECT id,doctor_id AS "doctorId",branch_id AS "branchId",family_member_id AS "familyMemberId",appointment_date AS date,appointment_time AS time,queue_number AS "queueNumber",status,note,visit_type AS "visitType",patient_name_snapshot AS "patientNameAtBooking",doctor_name_snapshot AS "doctorNameAtBooking",clinic_snapshot AS "clinicNameAtBooking",address_snapshot AS "addressAtBooking",created_at AS "createdAt" FROM sehati.appointments WHERE patient_id=$1 ORDER BY appointment_date,appointment_time',[req.user.id]);
    const prescriptions = await client.query(`SELECT p.id,p.kind,p.document_text AS "documentText",p.appointment_id AS "appointmentId",p.diagnosis,p.instructions,p.issued_at AS "issuedAt",p.status,
      COALESCE(json_agg(json_build_object('medicine',i.medicine,'dose',i.dose,'frequency',i.frequency,'duration',i.duration,'instructions',i.instructions) ORDER BY i.sort_order) FILTER(WHERE i.id IS NOT NULL),'[]') AS items
      FROM sehati.prescriptions p LEFT JOIN sehati.prescription_items i ON i.prescription_id=p.id
      WHERE p.patient_id=$1 GROUP BY p.id ORDER BY p.issued_at`,[req.user.id]);
    const favorites = await client.query('SELECT f.doctor_id AS "doctorId",u.full_name AS "doctorName",dp.clinic_name AS "clinicName",dp.city,s.name_ar AS specialty,f.created_at AS "savedAt" FROM sehati.patient_favorites f JOIN sehati.users u ON u.id=f.doctor_id LEFT JOIN sehati.doctor_profiles dp ON dp.user_id=u.id LEFT JOIN sehati.specialties s ON s.id=dp.specialty_id WHERE f.patient_id=$1 ORDER BY f.created_at',[req.user.id]);
    const medicalFiles = await client.query('SELECT id,family_member_id AS "familyMemberId",original_name AS "fileName",mime_type AS "mimeType",size_bytes AS "sizeBytes",category,created_at AS "createdAt" FROM sehati.medical_files WHERE owner_user_id=$1 ORDER BY created_at',[req.user.id]);
    const fileShares = await client.query('SELECT sh.file_id AS "fileId",sh.doctor_id AS "doctorId",u.full_name AS "doctorName",sh.granted_at AS "grantedAt",sh.expires_at AS "expiresAt",sh.revoked_at AS "revokedAt" FROM sehati.medical_file_shares sh LEFT JOIN sehati.users u ON u.id=sh.doctor_id WHERE sh.patient_id=$1 ORDER BY sh.granted_at',[req.user.id]);
    const healthShares = await client.query('SELECT hs.doctor_id AS "doctorId",u.full_name AS "doctorName",hs.granted_at AS "grantedAt",hs.expires_at AS "expiresAt",hs.revoked_at AS "revokedAt" FROM sehati.health_profile_shares hs LEFT JOIN sehati.users u ON u.id=hs.doctor_id WHERE hs.patient_id=$1 ORDER BY hs.granted_at',[req.user.id]);
    const conversations = await client.query(`SELECT c.id,c.doctor_id AS "doctorId",c.appointment_id AS "appointmentId",c.created_at AS "createdAt",
      COALESCE((SELECT json_agg(json_build_object('id',m.id,'senderId',m.sender_id,'body',m.body,'messageType',m.message_type,'attachmentUrl',m.attachment_url,'createdAt',m.created_at,'readAt',m.read_at) ORDER BY m.created_at)
        FROM sehati.messages m WHERE m.conversation_id=c.id),'[]') AS messages
      FROM sehati.conversations c WHERE c.patient_id=$1 ORDER BY c.created_at`,[req.user.id]);
    const visitSummaries = await client.query('SELECT id,appointment_id AS "appointmentId",summary,diagnosis,recommendations,created_at AS "createdAt" FROM sehati.visit_summaries WHERE patient_id=$1 ORDER BY created_at',[req.user.id]);
    const notifications = await client.query('SELECT id,title,body,data,read_at AS "readAt",created_at AS "createdAt" FROM sehati.notifications WHERE user_id=$1 ORDER BY created_at',[req.user.id]);
    const payload={schemaVersion:1,generatedAt:new Date().toISOString(),account:user.rows[0],patientProfile:profile.rows[0]||null,
      healthProfiles:healthProfiles.rows,familyMembers:familyMembers.rows,medicationPlans:medicationPlans.rows,
      appointments:appointments.rows,prescriptions:prescriptions.rows,favorites:favorites.rows,medicalFiles:medicalFiles.rows,
      medicalFileShares:fileShares.rows,healthProfileShares:healthShares.rows,conversations:conversations.rows,
      visitSummaries:visitSummaries.rows,notifications:notifications.rows,
      note:'Medical file export contains file metadata only; original binary files must be downloaded separately from the app. Device-local medication dose history is not included.'};
    await client.query('COMMIT');
    res.set('Cache-Control','no-store, private');
    res.set('Content-Disposition','attachment; filename="my-health-journey-data.json"');
    res.type('application/json').send(JSON.stringify(payload));
  } catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}
  finally{client.release();}
});
router.get('/appointments', async(req,res,next)=>{
  try {
    const patient = req.user.role==='patient';
    if(!patient && req.user.role!=='doctor') return res.status(403).json({error:'FORBIDDEN',message:'غير مسموح.'});
    const column=patient?'patient_id':'doctor_id';
    const r=await query(`SELECT id,patient_id AS "patientId",doctor_id AS "doctorId",appointment_date AS date,appointment_time AS time,queue_number AS number,status,note,visit_type AS "visitType",created_at AS "createdAt" FROM sehati.appointments WHERE ${column}=$1 ORDER BY appointment_date DESC,queue_number DESC LIMIT 300`,[req.user.id]);
    res.json({items:r.rows});
  } catch(e){next(e);}
});
export default router;
