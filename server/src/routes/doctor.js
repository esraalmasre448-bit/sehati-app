import { Router } from 'express';
import { pool, query } from '../db.js';
import { requireAuth, requireRole } from '../middleware/auth.js';
const router=Router();
router.use(requireAuth);
function normalizeWorkingHours(value){
  if(value==null)return {};
  if(typeof value!=='object'||Array.isArray(value))throw new Error('invalid schedule');
  const result={};
  for(const [day,entry] of Object.entries(value)){
    if(!/^[1-7]$/.test(day)||!entry||typeof entry!=='object'||Array.isArray(entry))throw new Error('invalid day');
    if(entry.enabled===false){result[day]={enabled:false};continue;}
    const startHour=Number(entry.startHour),endHour=Number(entry.endHour),slotMinutes=Number(entry.slotMinutes??30),dailyCapacity=Number(entry.dailyCapacity??30);
    if(!Number.isInteger(startHour)||startHour<0||startHour>23||!Number.isInteger(endHour)||endHour<1||endHour>24||endHour<=startHour||!Number.isInteger(slotMinutes)||slotMinutes<10||slotMinutes>180||!Number.isInteger(dailyCapacity)||dailyCapacity<1||dailyCapacity>500)throw new Error('invalid hours');
    result[day]={enabled:true,startHour,endHour,slotMinutes,dailyCapacity};
  }
  return result;
}

router.get('/doctor/profile',requireRole('doctor'),async(req,res,next)=>{
  try{
    const r=await query(`SELECT u.full_name AS name,u.email,u.phone,dp.specialty_id AS "specialtyId",
      s.name_ar AS specialty,dp.bio,dp.license_number AS "licenseNumber",dp.years_experience AS "yearsExperience",
      dp.approved,dp.approval_status AS "approvalStatus",dp.city,dp.address,dp.clinic_name AS "clinicName",
      dp.consultation_fee AS "consultationFee",dp.start_hour AS "startHour",dp.end_hour AS "endHour",
      dp.slot_minutes AS "slotMinutes",dp.daily_capacity AS "dailyCapacity",dp.work_days AS "workDays",
      dp.logo_path AS "logoPath",dp.profile_data->>'photo' AS photo,dp.is_available AS "isAvailable",EXISTS(SELECT 1 FROM sehati.subscriptions sub WHERE sub.doctor_id=u.id AND sub.status='active' AND (sub.starts_at IS NULL OR sub.starts_at<=now()) AND (sub.expires_at IS NULL OR sub.expires_at>now())) AS "subscriptionActive",dp.profile_data->>'emergency'='true' AS "emergencyAvailable",COALESCE(NULLIF(dp.profile_data->>'emergencyPhone',''),u.phone) AS "emergencyPhone",dp.profile_data->>'hospitalName' AS "hospitalName",dp.profile_data->>'hospitalHours' AS "hospitalHours"
      FROM sehati.users u JOIN sehati.doctor_profiles dp ON dp.user_id=u.id
      LEFT JOIN sehati.specialties s ON s.id=dp.specialty_id WHERE u.id=$1`,[req.user.id]);
    res.json({profile:r.rows[0]||null});
  }catch(e){next(e);}
});
router.put('/doctor/profile',requireRole('doctor'),async(req,res,next)=>{
  try{
    const b=req.body||{};
    const displayName=b.name===undefined?null:String(b.name).trim();
    if(displayName!==null&&(!displayName||displayName.length>160))
      return res.status(400).json({error:'INVALID_NAME',message:'اسم الطبيب مطلوب ويجب ألا يتجاوز 160 حرفاً.'});
    const workDays=Array.isArray(b.workDays)?[...new Set(b.workDays.map(Number).filter(x=>Number.isInteger(x)&&x>=1&&x<=7))]:[];
    const start=Number.isInteger(b.startHour)?b.startHour:null,end=Number.isInteger(b.endHour)?b.endHour:null;
    const slot=Number.isInteger(b.slotMinutes)?b.slotMinutes:null,capacity=Number.isInteger(b.dailyCapacity)?b.dailyCapacity:null;
    const fee=b.consultationFee==null?null:Number(b.consultationFee);
    const isAvailable=typeof b.isAvailable==='boolean'?b.isAvailable:null;
    if(isAvailable===true){
      const eligibility=await query(`SELECT dp.approved,EXISTS(SELECT 1 FROM sehati.subscriptions sub WHERE sub.doctor_id=dp.user_id AND sub.status='active' AND (sub.starts_at IS NULL OR sub.starts_at<=now()) AND (sub.expires_at IS NULL OR sub.expires_at>now())) AS subscription_active FROM sehati.doctor_profiles dp WHERE dp.user_id=$1`,[req.user.id]);
      if(!eligibility.rowCount||!eligibility.rows[0].approved||!eligibility.rows[0].subscription_active)
        return res.status(403).json({error:'DOCTOR_NOT_ELIGIBLE',message:'يجب اعتماد حساب الطبيب وتفعيل الاشتراك قبل استقبال الحجوزات.'});
    }
    const emergencyAvailable=typeof b.emergencyAvailable==='boolean'?b.emergencyAvailable:null;
    const emergencyPhone=b.emergencyPhone===undefined?undefined:String(b.emergencyPhone||'').trim().slice(0,32);
    if(emergencyPhone!==undefined&&emergencyPhone!==''&&!/^\+?[0-9\s()\-]{7,32}$/.test(emergencyPhone))return res.status(400).json({error:'INVALID_EMERGENCY_PHONE',message:'رقم الطوارئ غير صالح.'});
    const profileDataPatch={};if(emergencyAvailable!==null)profileDataPatch.emergency=emergencyAvailable;if(emergencyPhone!==undefined)profileDataPatch.emergencyPhone=emergencyPhone;
    if(b.photo!==undefined){
      const photo=String(b.photo??'').trim();
      if(photo.length>120000|| (photo!==''&&!/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(photo)))
        return res.status(400).json({error:'INVALID_DOCTOR_PHOTO',message:'صيغة صورة الطبيب غير صالحة أو حجمها كبير.'});
      if(photo!==''){
        const bytes=Buffer.from(photo,'base64');
        const jpeg=bytes.length>=3&&bytes[0]===0xff&&bytes[1]===0xd8&&bytes[2]===0xff;
        const png=bytes.length>=8&&bytes.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]));
        const webp=bytes.length>=12&&bytes.toString('ascii',0,4)==='RIFF'&&bytes.toString('ascii',8,12)==='WEBP';
        if(bytes.length>90000||(!jpeg&&!png&&!webp))
          return res.status(400).json({error:'INVALID_DOCTOR_PHOTO',message:'استخدم صورة JPEG أو PNG أو WebP بحجم لا يتجاوز 90 كيلوبايت.'});
      }
      profileDataPatch.photo=photo;
    }
    for(const key of ['hospitalName','hospitalHours'])if(b[key]!==undefined)profileDataPatch[key]=String(b[key]||'').trim().slice(0,key==='hospitalName'?160:500);
    const logoPath=b.logoPath===undefined?undefined:(b.logoPath==null||String(b.logoPath).trim()===''?null:String(b.logoPath).trim());
    if(logoPath!==undefined&&logoPath!==null&&(logoPath.length>512||!logoPath.startsWith('doctors/'+req.user.id+'/')||logoPath.includes('\\')||logoPath.includes('..')||logoPath.startsWith('http://')||logoPath.startsWith('https://')))
      return res.status(400).json({error:'INVALID_LOGO_PATH',message:'مسار الشعار يجب أن يكون مساراً داخلياً تابعاً لحساب الطبيب.'});
    if((start!==null&&(start<0||start>23))||(end!==null&&(end<1||end>24))||(start!==null&&end!==null&&end<=start)||(slot!==null&&(slot<10||slot>180))||(capacity!==null&&(capacity<1||capacity>500))||(fee!==null&&(!Number.isFinite(fee)||fee<0||fee>100000000))||(b.yearsExperience!=null&&(!Number.isInteger(b.yearsExperience)||b.yearsExperience<0||b.yearsExperience>80)))
      return res.status(400).json({error:'VALIDATION_ERROR',message:'أوقات العمل أو سعة الحجوزات غير صحيحة.'});
    if(b.specialtyId){
      const specialty=await query('SELECT 1 FROM sehati.specialties WHERE id=$1 AND is_active=true',[b.specialtyId]);
      if(!specialty.rowCount)return res.status(400).json({error:'INVALID_SPECIALTY',message:'التخصص المحدد غير موجود.'});
    }
    await query(`WITH user_update AS (
      UPDATE sehati.users SET full_name=COALESCE($20::text,full_name),updated_at=now() WHERE id=$1
    )
    UPDATE sehati.doctor_profiles SET specialty_id=COALESCE($2,specialty_id),
      bio=COALESCE($3,bio),license_number=COALESCE($4,license_number),
      years_experience=COALESCE($5,years_experience),city=COALESCE($6,city),
      address=COALESCE($7,address),clinic_name=COALESCE($8,clinic_name),
      consultation_fee=COALESCE($9,consultation_fee),start_hour=COALESCE($10,start_hour),
      end_hour=COALESCE($11,end_hour),slot_minutes=COALESCE($12,slot_minutes),
      daily_capacity=COALESCE($13,daily_capacity),
      work_days=CASE WHEN $14::boolean THEN $15::smallint[] ELSE work_days END,
      is_available=COALESCE($16::boolean,is_available),
      logo_path=CASE WHEN $17::boolean THEN $18::text ELSE logo_path END,
      profile_data=profile_data || $19::jsonb,
      availability_updated_at=CASE WHEN $16::boolean IS NULL THEN availability_updated_at ELSE now() END,
      updated_at=now()
      WHERE user_id=$1`,[req.user.id,b.specialtyId||null,b.bio==null?null:String(b.bio).slice(0,5000),
        b.licenseNumber==null?null:String(b.licenseNumber).slice(0,120),
        Number.isInteger(b.yearsExperience)?b.yearsExperience:null,
        b.city==null?null:String(b.city).slice(0,100),b.address==null?null:String(b.address).slice(0,1000),
        b.clinicName==null?null:String(b.clinicName).slice(0,160),
        fee,start,end,slot,capacity,
        Array.isArray(b.workDays),workDays,isAvailable,logoPath!==undefined,logoPath??null,JSON.stringify(profileDataPatch),displayName]);
    res.json({success:true,approvalStatus:'pending_or_existing'});
  }catch(e){next(e);}
});


function parseWorkplace(body){
 const name=String(body.name||'').trim().slice(0,120),latitude=Number(body.latitude),longitude=Number(body.longitude),radiusMeters=Number(body.radiusMeters??180);
 if(!name||!Number.isFinite(latitude)||latitude< -90||latitude>90||!Number.isFinite(longitude)||longitude< -180||longitude>180||!Number.isInteger(radiusMeters)||radiusMeters<50||radiusMeters>1000)return null;
 return {name,latitude,longitude,radiusMeters};
}
router.get('/doctor/workplaces',requireRole('doctor'),async(req,res,next)=>{try{const r=await query(`SELECT id,workplace_type AS "workplaceType",name,latitude,longitude,radius_meters AS "radiusMeters",is_enabled AS "isEnabled" FROM sehati.doctor_workplaces WHERE doctor_id=$1 ORDER BY workplace_type`,[req.user.id]);res.json({items:r.rows});}catch(e){next(e);}});
router.put('/doctor/workplaces/:type',requireRole('doctor'),async(req,res,next)=>{try{
 const type=String(req.params.type);if(!['clinic','hospital'].includes(type))return res.status(400).json({error:'INVALID_WORKPLACE_TYPE',message:'نوع مكان العمل غير صالح.'});
 const v=parseWorkplace(req.body||{});if(!v)return res.status(400).json({error:'INVALID_WORKPLACE',message:'تحقق من الاسم والإحداثيات ونطاق نصف القطر.'});
 const r=await query(`INSERT INTO sehati.doctor_workplaces(doctor_id,workplace_type,name,latitude,longitude,radius_meters,is_enabled) VALUES($1,$2,$3,$4,$5,$6,true)
 ON CONFLICT(doctor_id,workplace_type) DO UPDATE SET name=EXCLUDED.name,latitude=EXCLUDED.latitude,longitude=EXCLUDED.longitude,radius_meters=EXCLUDED.radius_meters,is_enabled=true,updated_at=now()
 RETURNING id,workplace_type AS "workplaceType",name,latitude,longitude,radius_meters AS "radiusMeters",is_enabled AS "isEnabled"`,[req.user.id,type,v.name,v.latitude,v.longitude,v.radiusMeters]);res.json({item:r.rows[0]});
 }catch(e){next(e);}});
router.delete('/doctor/workplaces/:type',requireRole('doctor'),async(req,res,next)=>{try{if(!['clinic','hospital'].includes(String(req.params.type)))return res.status(400).json({error:'INVALID_WORKPLACE_TYPE',message:'نوع مكان العمل غير صالح.'});const client=await pool.connect();try{await client.query('BEGIN');await client.query(`UPDATE sehati.doctor_workplace_presence SET workplace_id=NULL,status='OFFSITE',updated_at=now() WHERE doctor_id=$1 AND workplace_id IN (SELECT id FROM sehati.doctor_workplaces WHERE doctor_id=$1 AND workplace_type=$2)`,[req.user.id,req.params.type]);await client.query('DELETE FROM sehati.doctor_workplaces WHERE doctor_id=$1 AND workplace_type=$2',[req.user.id,req.params.type]);await client.query('COMMIT');res.json({success:true});}catch(e){await client.query('ROLLBACK').catch(()=>{});throw e;}finally{client.release();}}catch(e){next(e);}});
router.post('/doctor/workplace-presence',requireRole('doctor'),async(req,res,next)=>{try{
 const status=String(req.body?.status||''),workplaceId=req.body?.workplaceId==null?null:String(req.body.workplaceId);
 if(!['AT_WORK','OFFSITE'].includes(status)||(status==='AT_WORK'&&!workplaceId)||(status==='OFFSITE'&&workplaceId))return res.status(400).json({error:'INVALID_WORKPLACE_PRESENCE',message:'حالة موقع العمل غير صالحة.'});
 if(workplaceId){const owned=await query('SELECT 1 FROM sehati.doctor_workplaces WHERE id=$1 AND doctor_id=$2 AND is_enabled=true',[workplaceId,req.user.id]);if(!owned.rowCount)return res.status(404).json({error:'WORKPLACE_NOT_FOUND',message:'مكان العمل غير موجود.'});}
 const r=await query(`INSERT INTO sehati.doctor_workplace_presence(doctor_id,workplace_id,status,updated_at) VALUES($1,$2,$3,now()) ON CONFLICT(doctor_id) DO UPDATE SET workplace_id=EXCLUDED.workplace_id,status=EXCLUDED.status,updated_at=now() RETURNING workplace_id AS "workplaceId",status,updated_at AS "updatedAt"`,[req.user.id,workplaceId,status]);res.json({presence:r.rows[0]});
 }catch(e){next(e);}});
router.get('/doctor/analytics',requireRole('doctor'),async(req,res,next)=>{
 try{
  const active=await query(`SELECT 1 FROM sehati.doctor_profiles dp WHERE dp.user_id=$1 AND dp.approved=true
   AND EXISTS(SELECT 1 FROM sehati.subscriptions s WHERE s.doctor_id=$1 AND s.status='active'
    AND (s.starts_at IS NULL OR s.starts_at<=now()) AND (s.expires_at IS NULL OR s.expires_at>now()))`,[req.user.id]);
  if(!active.rowCount)return res.status(403).json({error:'DOCTOR_NOT_ACTIVE',message:'حساب الطبيب أو الاشتراك غير فعال.'});
  const to=String(req.query.to||new Date().toISOString().slice(0,10));
  const from=String(req.query.from||new Date(Date.now()-29*86400000).toISOString().slice(0,10));
  const valid=(v)=>/^\d{4}-\d{2}-\d{2}$/.test(v)&&!Number.isNaN(Date.parse(v+'T00:00:00Z'))&&new Date(v+'T00:00:00Z').toISOString().slice(0,10)===v;
  if(!valid(from)||!valid(to)||from>to||(Date.parse(to)-Date.parse(from))/86400000>366)
   return res.status(400).json({error:'INVALID_DATE_RANGE',message:'الفترة الزمنية غير صالحة أو تتجاوز سنة.'});
  const summary=await query(`SELECT count(*)::int AS total,
    count(*) FILTER(WHERE status='pending')::int AS pending,
    count(*) FILTER(WHERE status='confirmed')::int AS confirmed,
    count(*) FILTER(WHERE status='done')::int AS completed,
    count(*) FILTER(WHERE status='cancelled')::int AS cancelled,
    count(DISTINCT patient_id)::int AS "uniquePatients"
   FROM sehati.appointments WHERE doctor_id=$1 AND appointment_date BETWEEN $2 AND $3`,[req.user.id,from,to]);
  const daily=await query(`SELECT appointment_date AS date,count(*)::int AS total,
    count(*) FILTER(WHERE status='done')::int AS completed
   FROM sehati.appointments WHERE doctor_id=$1 AND appointment_date BETWEEN $2 AND $3
   GROUP BY appointment_date ORDER BY appointment_date`,[req.user.id,from,to]);
  const revenue=await query(`SELECT currency,sum(ar.amount)::float8 AS amount,count(*)::int AS appointments
   FROM sehati.appointment_revenue ar JOIN sehati.appointments a ON a.id=ar.appointment_id
   WHERE ar.doctor_id=$1 AND a.appointment_date BETWEEN $2 AND $3
   GROUP BY currency ORDER BY currency`,[req.user.id,from,to]);
  res.json({from,to,summary:summary.rows[0],daily:daily.rows,revenueByCurrency:revenue.rows});
 }catch(e){next(e);}
});
router.get('/doctor/branches',requireRole('doctor'),async(req,res,next)=>{
 try{const r=await query(`SELECT id,name,city,address,latitude,longitude,phone,map_url AS "mapUrl",is_active AS active,is_primary AS "isPrimary",working_hours AS "workingHours"
  FROM sehati.doctor_branches WHERE doctor_id=$1 ORDER BY is_primary DESC,created_at`,[req.user.id]);res.json({items:r.rows});}
 catch(e){next(e);}
});
router.post('/doctor/branches',requireRole('doctor'),async(req,res,next)=>{
 try{
  const b=req.body||{},name=String(b.name||'').trim().slice(0,160),city=String(b.city||'').trim().slice(0,100),address=String(b.address||'').trim().slice(0,1000),phone=String(b.phone||'').trim().slice(0,32),mapUrl=String(b.mapUrl||'').trim().slice(0,2048);
  if(mapUrl&&!/^https:\/\/(maps\.google\.com|www\.google\.com|google\.com|maps\.app\.goo\.gl)\//i.test(mapUrl))return res.status(400).json({error:'INVALID_MAP_URL',message:'رابط الخريطة يجب أن يكون رابط خرائط Google آمناً.'});
  let workingHours;try{workingHours=normalizeWorkingHours(b.workingHours);}catch(_){return res.status(400).json({error:'INVALID_WORKING_HOURS',message:'جدول دوام الفرع غير صالح.'});}
  const lat=b.latitude==null?null:Number(b.latitude),lng=b.longitude==null?null:Number(b.longitude);
  if(!city||!address||(lat!==null&&(!Number.isFinite(lat)||lat< -90||lat>90))||(lng!==null&&(!Number.isFinite(lng)||lng< -180||lng>180))||(lat===null)!==(lng===null))
   return res.status(400).json({error:'VALIDATION_ERROR',message:'المدينة والعنوان والإحداثيات الصحيحة مطلوبة.'});
  const client=await pool.connect();try{await client.query('BEGIN');const primary=b.isPrimary===true; if(primary)await client.query('UPDATE sehati.doctor_branches SET is_primary=false WHERE doctor_id=$1',[req.user.id]);
   const r=await client.query(`INSERT INTO sehati.doctor_branches(doctor_id,name,city,address,latitude,longitude,phone,map_url,is_active,is_primary,working_hours)
    VALUES($1,$2,$3,$4,$5,$6,$7,$8,true,$9,$10::jsonb) RETURNING id,name,city,address,latitude,longitude,phone,map_url AS "mapUrl",is_active AS active,is_primary AS "isPrimary",working_hours AS "workingHours"`,
    [req.user.id,name||null,city,address,lat,lng,phone||null,mapUrl||null,primary,JSON.stringify(workingHours)]);await client.query('COMMIT');res.status(201).json({item:r.rows[0]});
  }catch(e){await client.query('ROLLBACK').catch(()=>{});throw e;}finally{client.release();}
 }catch(e){next(e);}
});
router.put('/doctor/branches/:id',requireRole('doctor'),async(req,res,next)=>{
 try{
  const b=req.body||{},lat=b.latitude==null?null:Number(b.latitude),lng=b.longitude==null?null:Number(b.longitude),mapUrl=b.mapUrl==null?null:String(b.mapUrl).trim().slice(0,2048);
  if(mapUrl!==null&&mapUrl!==''&&!/^https:\/\/(maps\.google\.com|www\.google\.com|google\.com|maps\.app\.goo\.gl)\//i.test(mapUrl))return res.status(400).json({error:'INVALID_MAP_URL',message:'رابط الخريطة يجب أن يكون رابط خرائط Google آمناً.'});
  let workingHours=null;try{if(b.workingHours!=null)workingHours=normalizeWorkingHours(b.workingHours);}catch(_){return res.status(400).json({error:'INVALID_WORKING_HOURS',message:'جدول دوام الفرع غير صالح.'});}
  if((b.latitude!=null&&(!Number.isFinite(lat)||lat< -90||lat>90))||(b.longitude!=null&&(!Number.isFinite(lng)||lng< -180||lng>180))||(b.latitude!=null||b.longitude!=null)&&((b.latitude==null)!==(b.longitude==null)))
   return res.status(400).json({error:'INVALID_COORDINATES',message:'إحداثيات الموقع غير صحيحة.'});
  const client=await pool.connect();try{await client.query('BEGIN');if(b.isPrimary===true)await client.query('UPDATE sehati.doctor_branches SET is_primary=false WHERE doctor_id=$1',[req.user.id]);
   const r=await client.query(`UPDATE sehati.doctor_branches SET name=COALESCE($3,name),city=COALESCE($4,city),address=COALESCE($5,address),
    latitude=CASE WHEN $6::boolean THEN $7 ELSE latitude END,longitude=CASE WHEN $6::boolean THEN $8 ELSE longitude END,
    phone=COALESCE($9,phone),is_primary=COALESCE($10,is_primary),working_hours=COALESCE($11::jsonb,working_hours),
    map_url=CASE WHEN $12::boolean THEN NULLIF($13,'') ELSE map_url END,is_active=COALESCE($14,is_active),updated_at=now()
    WHERE id=$1 AND doctor_id=$2 RETURNING id,name,city,address,latitude,longitude,phone,map_url AS "mapUrl",is_active AS active,is_primary AS "isPrimary",working_hours AS "workingHours"`,
    [req.params.id,req.user.id,b.name==null?null:String(b.name).slice(0,160),b.city==null?null:String(b.city).slice(0,100),b.address==null?null:String(b.address).slice(0,1000),b.latitude!=null||b.longitude!=null,lat,lng,b.phone==null?null:String(b.phone).slice(0,32),typeof b.isPrimary==='boolean'?b.isPrimary:null,workingHours==null?null:JSON.stringify(workingHours),b.mapUrl!=null,mapUrl,typeof b.active==='boolean'?b.active:null]);
   if(!r.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'NOT_FOUND',message:'الفرع غير موجود.'});}
   await client.query('COMMIT');res.json({item:r.rows[0]});
  }catch(e){await client.query('ROLLBACK').catch(()=>{});throw e;}finally{client.release();}
 }catch(e){next(e);}
});
router.delete('/doctor/branches/:id',requireRole('doctor'),async(req,res,next)=>{
 try{const r=await query('DELETE FROM sehati.doctor_branches WHERE id=$1 AND doctor_id=$2',[req.params.id,req.user.id]);if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND',message:'الفرع غير موجود.'});res.json({success:true});}
 catch(e){next(e);}
});
router.get('/doctors/:id/branches',async(req,res,next)=>{
 try{const r=await query(`SELECT id,name,city,address,latitude,longitude,phone,map_url AS "mapUrl",is_active AS active,is_primary AS "isPrimary",working_hours AS "workingHours"
  FROM sehati.doctor_branches WHERE doctor_id=$1 AND is_active=true ORDER BY is_primary DESC,created_at`,[req.params.id]);res.json({items:r.rows});}
 catch(e){next(e);}
});

router.get('/doctor/prescriptions',requireRole('doctor'),async(req,res,next)=>{
  try {
    const r=await query(`SELECT p.id,p.kind,p.document_text AS "documentText",p.appointment_id AS "appointmentId",
      p.diagnosis,p.instructions,p.issued_at AS "createdAt",u.full_name AS "patientName",
      COALESCE(json_agg(json_build_object('medicine',i.medicine,'dose',i.dose,'frequency',i.frequency,'duration',i.duration,'instructions',i.instructions) ORDER BY i.sort_order) FILTER(WHERE i.id IS NOT NULL),'[]') AS items
      FROM sehati.prescriptions p
      JOIN sehati.users u ON u.id=p.patient_id
      LEFT JOIN sehati.prescription_items i ON i.prescription_id=p.id
      WHERE p.doctor_id=$1 AND p.doctor_deleted_at IS NULL
      GROUP BY p.id,u.full_name ORDER BY p.issued_at DESC LIMIT 200`,[req.user.id]);
    res.json({items:r.rows});
  } catch(e){next(e);}
});
router.delete('/doctor/prescriptions/:id',requireRole('doctor'),async(req,res,next)=>{
  try {
    const r=await query(`UPDATE sehati.prescriptions SET doctor_deleted_at=now()
      WHERE id=$1 AND doctor_id=$2 AND doctor_deleted_at IS NULL RETURNING id`,[req.params.id,req.user.id]);
    if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND',message:'الوصفة غير موجودة.'});
    res.json({success:true,hiddenFor:'doctor'});
  } catch(e){next(e);}
});
router.post('/doctor/prescriptions',requireRole('doctor'),async(req,res,next)=>{
  const client=await pool.connect();
  try{
    const active=await client.query(`SELECT 1 FROM sehati.doctor_profiles dp WHERE dp.user_id=$1 AND dp.approved=true
      AND EXISTS(SELECT 1 FROM sehati.subscriptions s WHERE s.doctor_id=$1 AND s.status='active'
      AND (s.starts_at IS NULL OR s.starts_at<=now()) AND (s.expires_at IS NULL OR s.expires_at>now()))`,[req.user.id]);
    if(!active.rowCount)return res.status(403).json({error:'DOCTOR_NOT_ACTIVE',message:'حساب الطبيب غير معتمد أو الاشتراك غير فعال.'});
    const patientId=String(req.body?.patientId||'');
    const appointmentId=String(req.body?.appointmentId||'');
    const kind=String(req.body?.kind||'rx').trim().toLowerCase();
    const diagnosis=String(req.body?.diagnosis||'').trim().slice(0,4000);
    const instructions=String(req.body?.instructions||'').trim().slice(0,4000);
    const documentText=String(req.body?.documentText||'').trim().slice(0,4000);
    const items=Array.isArray(req.body?.items)?req.body.items.slice(0,30).map((item)=>({
      medicine:String(item?.medicine||'').trim().slice(0,160),
      dose:String(item?.dose||'').slice(0,100),frequency:String(item?.frequency||'').slice(0,100),
      duration:String(item?.duration||'').slice(0,100),instructions:String(item?.instructions||'').slice(0,1000)
    })).filter((item)=>item.medicine):[];
    if(!/^[0-9a-f-]{36}$/i.test(patientId)||!(/^[0-9a-f-]{36}$/i.test(appointmentId))||
      !['rx','lab'].includes(kind)||(kind==='lab'&&!documentText)||(kind==='rx'&&!diagnosis&&!documentText&&items.length===0))
      return res.status(400).json({error:'VALIDATION_ERROR',message:'المريض والموعد ونوع المستند ومحتواه مطلوبة.'});
    await client.query('BEGIN');
    const appointment=await client.query(`SELECT id FROM sehati.appointments
      WHERE id=$1 AND patient_id=$2 AND doctor_id=$3 AND status IN ('confirmed','done') FOR SHARE`,
      [appointmentId,patientId,req.user.id]);
    if(!appointment.rowCount){await client.query('ROLLBACK');return res.status(403).json({error:'APPOINTMENT_NOT_ELIGIBLE',message:'يجب ربط المستند بموعد مؤكد أو مكتمل يخص هذا الطبيب والمريض.'});}
    const p=await client.query(`INSERT INTO sehati.prescriptions
      (patient_id,doctor_id,appointment_id,kind,document_text,diagnosis,instructions)
      SELECT $1,$2,$3,$4,$5,$6,$7
      WHERE EXISTS(SELECT 1 FROM sehati.users WHERE id=$1 AND role='patient' AND is_active=true)
      RETURNING id`,[patientId,req.user.id,appointmentId,kind,documentText||null,diagnosis||null,instructions||null]);
    if(!p.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'PATIENT_NOT_FOUND',message:'حساب المريض غير موجود.'});}
    for(let i=0;i<items.length;i++){
      const item=items[i];
      await client.query(`INSERT INTO sehati.prescription_items(prescription_id,medicine,dose,frequency,duration,instructions,sort_order)
        VALUES($1,$2,$3,$4,$5,$6,$7)`,[p.rows[0].id,item.medicine,item.dose,item.frequency,item.duration,item.instructions,i]);
    }
    const title=kind==='lab'?'طلب تحاليل جديد':'وصفة طبية جديدة';
    const body=kind==='lab'?'أرسل الطبيب طلب تحاليل إلى ملفك':'أضاف الطبيب وصفة طبية إلى ملفك';
    await client.query(`INSERT INTO sehati.notifications(user_id,title,body,data)
      VALUES($1,$2,$3,jsonb_build_object('type','prescription','kind',$4::text,'prescriptionId',$5::text))`,
      [patientId,title,body,kind,p.rows[0].id]);
    await client.query('COMMIT');
    res.status(201).json({id:p.rows[0].id,success:true,kind});
  }catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}
  finally{client.release();}
});

router.get('/doctor/patients/:patientId/health-profile',requireRole('doctor'),async(req,res,next)=>{
 try{
  const access=await query(`SELECT 1 FROM sehati.health_profile_shares hs
   WHERE hs.patient_id=$1 AND hs.doctor_id=$2 AND hs.revoked_at IS NULL AND hs.expires_at>now()
   AND EXISTS(SELECT 1 FROM sehati.users pu WHERE pu.id=$1 AND pu.is_active=true AND pu.deleted_at IS NULL)
   AND EXISTS(SELECT 1 FROM sehati.appointments a WHERE a.patient_id=$1 AND a.doctor_id=$2 AND a.status IN ('confirmed','done'))
   AND EXISTS(SELECT 1 FROM sehati.doctor_profiles dp WHERE dp.user_id=$2 AND dp.approved=true)
   AND EXISTS(SELECT 1 FROM sehati.subscriptions sub WHERE sub.doctor_id=$2 AND sub.status='active'
    AND (sub.starts_at IS NULL OR sub.starts_at<=now()) AND (sub.expires_at IS NULL OR sub.expires_at>now()))`,
   [req.params.patientId,req.user.id]);
  if(!access.rowCount)return res.status(403).json({error:'HEALTH_PROFILE_ACCESS_DENIED',message:'لم يمنحك المريض صلاحية نشطة لعرض ملفه الصحي.'});
  const profile=await query(`SELECT hp.blood_type AS "bloodType",hp.allergies,hp.chronic_conditions AS conditions,
   hp.medical_history AS "medicalHistory",hp.surgeries,hp.notes,hp.data->>'emergencyContact' AS "emergencyContact"
   FROM sehati.health_profiles hp WHERE hp.owner_user_id=$1 AND hp.family_member_id IS NULL
   ORDER BY hp.updated_at DESC LIMIT 1`,[req.params.patientId]);
  res.json({profile:profile.rows[0]||null});
 }catch(e){next(e);}
});
router.get('/doctor/renewal-requests',requireRole('doctor'),async(req,res,next)=>{
 try{const r=await query(`SELECT id,months,amount_declared AS amount,currency,status,note,decided_at AS "decidedAt",created_at AS "createdAt" FROM sehati.renewal_requests WHERE doctor_id=$1 ORDER BY created_at DESC LIMIT 100`,[req.user.id]);res.json({items:r.rows});}catch(e){next(e);}
});
router.post('/doctor/renewal-requests',requireRole('doctor'),async(req,res,next)=>{
 const client=await pool.connect();try{const months=Number(req.body?.months),amount=Number(req.body?.amountDeclared),currency=String(req.body?.currency||'SYP').toUpperCase(),note=String(req.body?.note||'').trim().slice(0,1000);
 if(![1,2,3,6,12].includes(months)||!Number.isFinite(amount)||amount<0||!/^[A-Z]{3}$/.test(currency))return res.status(400).json({error:'VALIDATION_ERROR',message:'مدة الاشتراك أو المبلغ غير صالح.'});
 await client.query('BEGIN');const pending=await client.query("SELECT 1 FROM sehati.renewal_requests WHERE doctor_id=$1 AND status='pending' LIMIT 1 FOR UPDATE",[req.user.id]);if(pending.rowCount){await client.query('ROLLBACK');return res.status(409).json({error:'PENDING_REQUEST_EXISTS',message:'لديك طلب تجديد قيد المراجعة.'});}
 const r=await client.query("INSERT INTO sehati.renewal_requests(doctor_id,months,amount_declared,currency,note) VALUES($1,$2,$3,$4,$5) RETURNING id,months,amount_declared AS amount,currency,status,created_at AS \"createdAt\"",[req.user.id,months,amount,currency,note||null]);
 await client.query("INSERT INTO sehati.audit_logs(actor_user_id,action,entity_type,entity_id,metadata) VALUES($1,'renewal.request.created','renewal_request',$2,$3::jsonb)",[req.user.id,r.rows[0].id,JSON.stringify({months,amount,currency})]);
 await client.query('COMMIT');res.status(201).json({item:r.rows[0]});
 }catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}finally{client.release();}
});
export default router;
