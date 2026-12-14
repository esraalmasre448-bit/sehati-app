import { Router } from 'express';
import { pool, query } from '../db.js';
import { requireAuth, requireRole } from '../middleware/auth.js';
const router=Router();
router.use(requireAuth);
const timeLabel=(minutes)=>String(Math.floor(minutes/60)).padStart(2,'0')+':'+String(minutes%60).padStart(2,'0');

router.post('/appointments',requireRole('patient'),async(req,res,next)=>{
  const client=await pool.connect();
  try{
    const doctorId=String(req.body?.doctorId||'');
    const date=String(req.body?.date||'');
    const visitType=String(req.body?.visitType||'CONSULTATION').toUpperCase();
    const note=String(req.body?.note||'').trim().slice(0,300);
    const beneficiaryName=String(req.body?.beneficiaryName||'').trim().slice(0,100);
    const beneficiaryRelation=String(req.body?.beneficiaryRelation||'').trim().slice(0,40);
    if(!/^[0-9a-f-]{36}$/i.test(doctorId)||!/^\d{4}-\d{2}-\d{2}$/.test(date)||!['CONSULTATION','FOLLOW_UP'].includes(visitType)){
      return res.status(400).json({status:'INVALID',error:'invalid_booking',message:'بيانات الحجز غير صحيحة.'});
    }
    const parsed=new Date(date+'T00:00:00Z');
    if(Number.isNaN(parsed.getTime())||parsed.toISOString().slice(0,10)!==date||date<new Date().toISOString().slice(0,10)){
      return res.status(400).json({status:'INVALID',error:'invalid_date',message:'تاريخ الموعد غير صالح.'});
    }
    await client.query('BEGIN');
    const doctorResult=await client.query(`
      SELECT u.id,u.full_name,dp.approved,dp.city,dp.address,dp.clinic_name,
             COALESCE(dp.work_days,'{}'::smallint[]) AS work_days,
             COALESCE(dp.daily_capacity,30) AS capacity,
             COALESCE(dp.start_hour,9) AS start_hour,
             COALESCE(dp.end_hour,17) AS end_hour,
             COALESCE(dp.slot_minutes,30) AS slot_minutes,
             EXISTS(SELECT 1 FROM sehati.subscriptions s WHERE s.doctor_id=u.id AND s.status='active'
               AND (s.starts_at IS NULL OR s.starts_at<=now()) AND (s.expires_at IS NULL OR s.expires_at>now())) AS subscription_active
      FROM sehati.users u JOIN sehati.doctor_profiles dp ON dp.user_id=u.id
      WHERE u.id=$1 AND u.role='doctor' AND u.is_active=true FOR UPDATE OF u,dp`,[doctorId]);
    const doctor=doctorResult.rows[0];
    if(!doctor||!doctor.approved||!doctor.subscription_active){
      await client.query('ROLLBACK');
      return res.status(409).json({status:'DOCTOR_UNAVAILABLE',message:'الطبيب غير متاح للحجز حالياً.'});
    }
    const day=((parsed.getUTCDay()+6)%7)+1; // ISO weekday: Monday=1, Sunday=7
    if(doctor.work_days.length&&!doctor.work_days.map(Number).includes(day)){
      await client.query('ROLLBACK');return res.status(200).json({status:'DAY_OFF'});
    }
    await client.query(`INSERT INTO sehati.daily_queues(doctor_id,queue_date) VALUES($1,$2)
      ON CONFLICT(doctor_id,queue_date) DO NOTHING`,[doctorId,date]);
    const q=await client.query('SELECT last_number,current_number FROM sehati.daily_queues WHERE doctor_id=$1 AND queue_date=$2 FOR UPDATE',[doctorId,date]);
    const duplicate=await client.query(`SELECT queue_number,appointment_time,status FROM sehati.appointments
      WHERE patient_id=$1 AND doctor_id=$2 AND appointment_date=$3 AND status IN ('pending','confirmed')
      ORDER BY created_at DESC LIMIT 1`,[req.user.id,doctorId,date]);
    if(duplicate.rowCount){
      const d=duplicate.rows[0];await client.query('ROLLBACK');
      return res.json({status:d.status==='confirmed'?'EXIST':'PENDING_EXIST',number:d.queue_number,time:d.appointment_time});
    }
    const last=Number(q.rows[0].last_number),current=Number(q.rows[0].current_number),capacity=Math.min(500,Math.max(1,Number(doctor.capacity)));
    if(last>=capacity){await client.query('ROLLBACK');return res.json({status:'CAPACITY'});}
    const step=Math.min(180,Math.max(10,Number(doctor.slot_minutes)));
    const next=last+1;
    const slot=Number(doctor.start_hour)*60+(next-1)*step;
    if(slot+step>Number(doctor.end_hour)*60){await client.query('ROLLBACK');return res.json({status:'FULL'});}
    const patient=await client.query('SELECT full_name,phone FROM sehati.users WHERE id=$1',[req.user.id]);
    const p=patient.rows[0];
    const inserted=await client.query(`INSERT INTO sehati.appointments(
      patient_id,doctor_id,appointment_date,slot_minutes_from_midnight,appointment_time,queue_number,
      status,visit_type,note,patient_name_snapshot,doctor_name_snapshot,clinic_snapshot,address_snapshot)
      VALUES($1,$2,$3,$4,$5,$6,'pending',$7,$8,$9,$10,$11,$12) RETURNING id`,
      [req.user.id,doctorId,date,slot,timeLabel(slot),next,visitType==='FOLLOW_UP'?'follow_up':'consultation',note,
       beneficiaryName||p.full_name,doctor.full_name,doctor.clinic_name,doctor.address]);
    await client.query('UPDATE sehati.daily_queues SET last_number=$3,updated_at=now() WHERE doctor_id=$1 AND queue_date=$2',[doctorId,date,next]);
    await client.query(`INSERT INTO sehati.notifications(user_id,title,body,data)
      VALUES($1,'طلب حجز جديد',$2,jsonb_build_object('type','appointment','appointmentId',$3::text))`,
      [doctorId,'طلب حجز جديد من '+p.full_name+' بتاريخ '+date,inserted.rows[0].id]);
    await client.query('COMMIT');
    return res.status(201).json({status:'OK',appointmentId:inserted.rows[0].id,number:next,time:timeLabel(slot),date});
  }catch(error){await client.query('ROLLBACK').catch(()=>{});next(error);}
  finally{client.release();}
});

router.patch('/appointments/:id/cancel',requireRole('patient'),async(req,res,next)=>{
 try{
  const r=await query(`UPDATE sehati.appointments SET status='cancelled'
   WHERE id=$1 AND patient_id=$2 AND status IN ('pending','confirmed')
   RETURNING id,doctor_id AS "doctorId",appointment_date AS date`,[req.params.id,req.user.id]);
  if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND_OR_INVALID_TRANSITION',message:'الموعد غير موجود أو لا يمكن إلغاؤه.'});
  await query(`INSERT INTO sehati.notifications(user_id,title,body,data)
   VALUES($1,'إلغاء موعد','قام المريض بإلغاء طلب الموعد',jsonb_build_object('type','appointment','appointmentId',$2::text,'status','cancelled'))`,[r.rows[0].doctorId,r.rows[0].id]);
  res.json({success:true,item:{id:r.rows[0].id,status:'cancelled'}});
 }catch(e){next(e);}
});
router.get('/doctor/appointments',requireRole('doctor'),async(req,res,next)=>{
  try{
    const active=await query(`SELECT 1 FROM sehati.doctor_profiles dp WHERE dp.user_id=$1 AND dp.approved=true
      AND EXISTS(SELECT 1 FROM sehati.subscriptions s WHERE s.doctor_id=$1 AND s.status='active'
      AND (s.starts_at IS NULL OR s.starts_at<=now()) AND (s.expires_at IS NULL OR s.expires_at>now()))`,[req.user.id]);
    if(!active.rowCount)return res.status(403).json({error:'DOCTOR_NOT_ACTIVE',message:'حساب الطبيب غير معتمد أو الاشتراك غير فعال.'});
    const r=await query(`SELECT a.id,a.patient_name_snapshot AS "patientName",a.appointment_date AS date,
      a.appointment_time AS time,a.queue_number AS number,upper(a.status) AS status,a.note,
      upper(a.visit_type) AS "visitType",a.patient_id AS "patientId"
      FROM sehati.appointments a WHERE a.doctor_id=$1 ORDER BY a.appointment_date DESC,a.queue_number LIMIT 300`,[req.user.id]);
    res.json({items:r.rows});
  }catch(e){next(e);}
});
router.patch('/doctor/appointments/:id/status',requireRole('doctor'),async(req,res,next)=>{
  try{
    const status=String(req.body?.status||'').toLowerCase();
    if(!['confirmed','cancelled','done','rejected','no_show'].includes(status))
      return res.status(400).json({error:'INVALID_STATUS',message:'حالة الموعد غير صالحة.'});
    const active=await query(`SELECT 1 FROM sehati.doctor_profiles dp WHERE dp.user_id=$1 AND dp.approved=true
      AND EXISTS(SELECT 1 FROM sehati.subscriptions s WHERE s.doctor_id=$1 AND s.status='active'
      AND (s.starts_at IS NULL OR s.starts_at<=now()) AND (s.expires_at IS NULL OR s.expires_at>now()))`,[req.user.id]);
    if(!active.rowCount)return res.status(403).json({error:'DOCTOR_NOT_ACTIVE',message:'حساب الطبيب غير معتمد أو الاشتراك غير فعال.'});
    const r=await query(`UPDATE sehati.appointments SET status=$3 WHERE id=$1 AND doctor_id=$2
      AND (($3='confirmed' AND status='pending') OR ($3='cancelled' AND status IN ('pending','confirmed'))
        OR ($3='done' AND status='confirmed') OR ($3='rejected' AND status='pending') OR ($3='no_show' AND status='confirmed'))
      RETURNING id,patient_id AS "patientId",upper(status) AS status`,[req.params.id,req.user.id,status]);
    if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND_OR_INVALID_TRANSITION',message:'الموعد غير موجود أو لا يمكن تغيير حالته.'});
    const labels={confirmed:'تم تأكيد موعدك.',cancelled:'تم إلغاء موعدك.',done:'تم إنهاء الزيارة.',rejected:'تم رفض طلب الموعد.',no_show:'تم تسجيل عدم الحضور.'};
    await query(`INSERT INTO sehati.notifications(user_id,title,body,data)
      VALUES($1,'تحديث الموعد',$2,jsonb_build_object('type','appointment','appointmentId',$3::text,'status',$4::text))`,
      [r.rows[0].patientId,labels[status],r.rows[0].id,status]);
    res.json({item:r.rows[0]});
  }catch(e){next(e);}
});
export default router;
