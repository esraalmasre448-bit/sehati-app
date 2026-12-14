import { Router } from 'express';
import { pool, query } from '../db.js';
import { requireAuth, requireRole } from '../middleware/auth.js';
const router=Router();
router.use(requireAuth);

router.get('/doctor/profile',requireRole('doctor'),async(req,res,next)=>{
  try{
    const r=await query(`SELECT u.full_name AS name,u.email,u.phone,dp.specialty_id AS "specialtyId",
      s.name_ar AS specialty,dp.bio,dp.license_number AS "licenseNumber",dp.years_experience AS "yearsExperience",
      dp.approved,dp.approval_status AS "approvalStatus",dp.city,dp.address,dp.clinic_name AS "clinicName",
      dp.consultation_fee AS "consultationFee",dp.start_hour AS "startHour",dp.end_hour AS "endHour",
      dp.slot_minutes AS "slotMinutes",dp.daily_capacity AS "dailyCapacity",dp.work_days AS "workDays"
      FROM sehati.users u JOIN sehati.doctor_profiles dp ON dp.user_id=u.id
      LEFT JOIN sehati.specialties s ON s.id=dp.specialty_id WHERE u.id=$1`,[req.user.id]);
    res.json({profile:r.rows[0]||null});
  }catch(e){next(e);}
});
router.put('/doctor/profile',requireRole('doctor'),async(req,res,next)=>{
  try{
    const b=req.body||{};
    const workDays=Array.isArray(b.workDays)?[...new Set(b.workDays.map(Number).filter(x=>Number.isInteger(x)&&x>=1&&x<=7))]:[];
    const start=Number.isInteger(b.startHour)?b.startHour:null,end=Number.isInteger(b.endHour)?b.endHour:null;
    const slot=Number.isInteger(b.slotMinutes)?b.slotMinutes:null,capacity=Number.isInteger(b.dailyCapacity)?b.dailyCapacity:null;
    const fee=b.consultationFee==null?null:Number(b.consultationFee);
    if((start!==null&&(start<0||start>23))||(end!==null&&(end<1||end>24))||(start!==null&&end!==null&&end<=start)||(slot!==null&&(slot<10||slot>180))||(capacity!==null&&(capacity<1||capacity>500))||(fee!==null&&(!Number.isFinite(fee)||fee<0||fee>100000000))||(b.yearsExperience!=null&&(!Number.isInteger(b.yearsExperience)||b.yearsExperience<0||b.yearsExperience>80)))
      return res.status(400).json({error:'VALIDATION_ERROR',message:'أوقات العمل أو سعة الحجوزات غير صحيحة.'});
    if(b.specialtyId){
      const specialty=await query('SELECT 1 FROM sehati.specialties WHERE id=$1 AND is_active=true',[b.specialtyId]);
      if(!specialty.rowCount)return res.status(400).json({error:'INVALID_SPECIALTY',message:'التخصص المحدد غير موجود.'});
    }
    await query(`UPDATE sehati.doctor_profiles SET specialty_id=COALESCE($2,specialty_id),
      bio=COALESCE($3,bio),license_number=COALESCE($4,license_number),
      years_experience=COALESCE($5,years_experience),city=COALESCE($6,city),
      address=COALESCE($7,address),clinic_name=COALESCE($8,clinic_name),
      consultation_fee=COALESCE($9,consultation_fee),start_hour=COALESCE($10,start_hour),
      end_hour=COALESCE($11,end_hour),slot_minutes=COALESCE($12,slot_minutes),
      daily_capacity=COALESCE($13,daily_capacity),
      work_days=CASE WHEN $14::boolean THEN $15::smallint[] ELSE work_days END,updated_at=now()
      WHERE user_id=$1`,[req.user.id,b.specialtyId||null,b.bio==null?null:String(b.bio).slice(0,5000),
        b.licenseNumber==null?null:String(b.licenseNumber).slice(0,120),
        Number.isInteger(b.yearsExperience)?b.yearsExperience:null,
        b.city==null?null:String(b.city).slice(0,100),b.address==null?null:String(b.address).slice(0,1000),
        b.clinicName==null?null:String(b.clinicName).slice(0,160),
        fee,start,end,slot,capacity,
        Array.isArray(b.workDays),workDays]);
    res.json({success:true,approvalStatus:'pending_or_existing'});
  }catch(e){next(e);}
});

router.post('/doctor/prescriptions',requireRole('doctor'),async(req,res,next)=>{
  const client=await pool.connect();
  try{
    const active=await client.query(`SELECT 1 FROM sehati.doctor_profiles dp WHERE dp.user_id=$1 AND dp.approved=true
      AND EXISTS(SELECT 1 FROM sehati.subscriptions s WHERE s.doctor_id=$1 AND s.status='active'
      AND (s.starts_at IS NULL OR s.starts_at<=now()) AND (s.expires_at IS NULL OR s.expires_at>now()))`,[req.user.id]);
    if(!active.rowCount)return res.status(403).json({error:'DOCTOR_NOT_ACTIVE',message:'حساب الطبيب غير معتمد أو الاشتراك غير فعال.'});
    const patientId=String(req.body?.patientId||'');
    const diagnosis=String(req.body?.diagnosis||'').trim().slice(0,4000);
    const instructions=String(req.body?.instructions||'').trim().slice(0,4000);
    const items=Array.isArray(req.body?.items)?req.body.items.slice(0,30).map((item)=>({
      medicine:String(item?.medicine||'').trim().slice(0,160),
      dose:String(item?.dose||'').slice(0,100),frequency:String(item?.frequency||'').slice(0,100),
      duration:String(item?.duration||'').slice(0,100),instructions:String(item?.instructions||'').slice(0,1000)
    })).filter((item)=>item.medicine):[];
    if(!/^[0-9a-f-]{36}$/i.test(patientId)||!diagnosis||items.length===0)
      return res.status(400).json({error:'VALIDATION_ERROR',message:'المريض والتشخيص ودواء واحد على الأقل مطلوبة.'});
    await client.query('BEGIN');
    const p=await client.query(`INSERT INTO sehati.prescriptions(patient_id,doctor_id,diagnosis,instructions)
      SELECT $1,$2,$3,$4 WHERE EXISTS(SELECT 1 FROM sehati.users WHERE id=$1 AND role='patient' AND is_active=true)
      RETURNING id`,[patientId,req.user.id,diagnosis,instructions]);
    if(!p.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'PATIENT_NOT_FOUND',message:'حساب المريض غير موجود.'});}
    for(let i=0;i<items.length;i++){
      const item=items[i];
      await client.query(`INSERT INTO sehati.prescription_items(prescription_id,medicine,dose,frequency,duration,instructions,sort_order)
        VALUES($1,$2,$3,$4,$5,$6,$7)`,[p.rows[0].id,item.medicine,item.dose,item.frequency,item.duration,item.instructions,i]);
    }
    await client.query('COMMIT');
    res.status(201).json({id:p.rows[0].id,success:true});
  }catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}
  finally{client.release();}
});
export default router;
