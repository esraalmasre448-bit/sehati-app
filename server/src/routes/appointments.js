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
    const branchId=req.body?.branchId==null||req.body.branchId===''?null:String(req.body.branchId);
    const date=String(req.body?.date||'');
    const visitType=String(req.body?.visitType||'CONSULTATION').toUpperCase();
    const note=String(req.body?.note||'').trim().slice(0,300);
    let beneficiaryName=String(req.body?.beneficiaryName||'').trim().slice(0,100);
    let beneficiaryRelation=String(req.body?.beneficiaryRelation||'').trim().slice(0,40);
    const familyMemberId=req.body?.familyMemberId==null||req.body.familyMemberId===''?null:String(req.body.familyMemberId);
    if(familyMemberId&&!/^[0-9a-f-]{36}$/i.test(familyMemberId))return res.status(400).json({status:'INVALID_FAMILY_MEMBER',message:'معرّف فرد العائلة غير صالح.'});
    if(!/^[0-9a-f-]{36}$/i.test(doctorId)||(branchId&&!/^[0-9a-f-]{36}$/i.test(branchId))||!/^\d{4}-\d{2}-\d{2}$/.test(date)||!['CONSULTATION','FOLLOW_UP'].includes(visitType)){
      return res.status(400).json({status:'INVALID',error:'invalid_booking',message:'بيانات الحجز غير صحيحة.'});
    }
    const parsed=new Date(date+'T00:00:00Z');
    if(Number.isNaN(parsed.getTime())||parsed.toISOString().slice(0,10)!==date||date<new Date().toISOString().slice(0,10)){
      return res.status(400).json({status:'INVALID',error:'invalid_date',message:'تاريخ الموعد غير صالح.'});
    }
    await client.query('BEGIN');
    if(familyMemberId){
      const family=await client.query('SELECT full_name,relation FROM sehati.family_members WHERE id=$1 AND owner_user_id=$2 FOR UPDATE',[familyMemberId,req.user.id]);
      if(!family.rowCount){await client.query('ROLLBACK');return res.status(404).json({status:'FAMILY_MEMBER_NOT_FOUND',message:'فرد العائلة غير موجود في حسابك.'});}
      beneficiaryName=family.rows[0].full_name;
      beneficiaryRelation=family.rows[0].relation;
    }
    const doctorResult=await client.query(`
      SELECT u.id,u.full_name,dp.approved,dp.is_available,dp.city,dp.address,dp.clinic_name,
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
    if(!doctor||!doctor.approved||!doctor.is_available||!doctor.subscription_active){
      await client.query('ROLLBACK');
      return res.status(409).json({status:'DOCTOR_UNAVAILABLE',message:'الطبيب غير متاح للحجز حالياً.'});
    }
    const day=((parsed.getUTCDay()+6)%7)+1; // ISO weekday: Monday=1, Sunday=7
    const branchCount=await client.query('SELECT count(*)::int AS total,count(*) FILTER(WHERE is_active=true)::int AS active FROM sehati.doctor_branches WHERE doctor_id=$1',[doctorId]);
    if(!branchId&&Number(branchCount.rows[0]?.active||0)>0){
      await client.query('ROLLBACK');return res.status(200).json({status:'BRANCH_REQUIRED',message:'اختر فرع العيادة لإكمال الحجز.'});
    }
    if(!branchId&&Number(branchCount.rows[0]?.total||0)>0){
      await client.query('ROLLBACK');return res.status(409).json({status:'NO_ACTIVE_BRANCHES',message:'لا يوجد فرع متاح للحجز حالياً.'});
    }
    let branch=null,branchHours=null;
    if(branchId){
      const branchResult=await client.query('SELECT id,name,city,address,working_hours,is_active FROM sehati.doctor_branches WHERE id=$1 AND doctor_id=$2 FOR UPDATE',[branchId,doctorId]);
      branch=branchResult.rows[0];
      if(!branch||!branch.is_active){await client.query('ROLLBACK');return res.status(409).json({status:'BRANCH_UNAVAILABLE',message:'فرع العيادة غير متاح للحجز.'});}
      const schedule=branch.working_hours&&typeof branch.working_hours==='object'&&!Array.isArray(branch.working_hours)?branch.working_hours:{};
      if(Object.keys(schedule).length){
        branchHours=schedule[String(day)];
        if(!branchHours||branchHours.enabled!==true){await client.query('ROLLBACK');return res.status(200).json({status:'BRANCH_DAY_OFF',message:'الفرع لا يستقبل الحجوزات في هذا اليوم.'});}
      }
    }
    if(!branchHours&&doctor.work_days.length&&!doctor.work_days.map(Number).includes(day)){
      await client.query('ROLLBACK');return res.status(200).json({status:'DAY_OFF'});
    }
    await client.query(`INSERT INTO sehati.daily_queues(doctor_id,queue_date) VALUES($1,$2)
      ON CONFLICT(doctor_id,queue_date) DO NOTHING`,[doctorId,date]);
    const q=await client.query('SELECT last_number,current_number FROM sehati.daily_queues WHERE doctor_id=$1 AND queue_date=$2 FOR UPDATE',[doctorId,date]);
    const duplicate=await client.query(`SELECT queue_number,appointment_time,status FROM sehati.appointments
      WHERE patient_id=$1 AND doctor_id=$2 AND appointment_date=$3 AND family_member_id IS NOT DISTINCT FROM $4 AND status IN ('pending','confirmed')
      ORDER BY created_at DESC LIMIT 1`,[req.user.id,doctorId,date,familyMemberId]);
    if(duplicate.rowCount){
      const d=duplicate.rows[0];await client.query('ROLLBACK');
      return res.json({status:d.status==='confirmed'?'EXIST':'PENDING_EXIST',number:d.queue_number,time:d.appointment_time});
    }
    const last=Number(q.rows[0].last_number),current=Number(q.rows[0].current_number);
    const activeBranchBookings=branchId?await client.query(`SELECT count(*)::int AS total FROM sehati.appointments WHERE branch_id=$1 AND appointment_date=$2 AND status IN ('pending','confirmed')`,[branchId,date]):null;
    const branchBooked=Number(activeBranchBookings?.rows[0]?.total||0);
    const capacity=Math.min(500,Math.max(1,Number(branchHours?.dailyCapacity??doctor.capacity)));
    if((branchId?branchBooked:last)>=capacity){await client.query('ROLLBACK');return res.json({status:'CAPACITY'});}
    const step=Math.min(180,Math.max(10,Number(branchHours?.slotMinutes??doctor.slot_minutes)));
    const startHour=Number(branchHours?.startHour??doctor.start_hour);
    const endHour=Number(branchHours?.endHour??doctor.end_hour);
    const next=last+1;
    const slot=startHour*60+(branchId?branchBooked:last)*step;
    if(slot+step>endHour*60){await client.query('ROLLBACK');return res.json({status:'FULL'});}
    const patient=await client.query('SELECT full_name,phone FROM sehati.users WHERE id=$1',[req.user.id]);
    const p=patient.rows[0];
    const inserted=await client.query(`INSERT INTO sehati.appointments(
      patient_id,doctor_id,branch_id,family_member_id,appointment_date,slot_minutes_from_midnight,appointment_time,queue_number,
      status,visit_type,note,patient_name_snapshot,doctor_name_snapshot,clinic_snapshot,address_snapshot)
      VALUES($1,$2,$3,$4,$5,$6,$7,$8,'pending',$9,$10,$11,$12,$13,$14) RETURNING id`,
      [req.user.id,doctorId,branchId,familyMemberId,date,slot,timeLabel(slot),next,visitType==='FOLLOW_UP'?'follow_up':'consultation',note,
       beneficiaryName||p.full_name,doctor.full_name,branch?.name||doctor.clinic_name,branch?.address||doctor.address]);
    await client.query('UPDATE sehati.daily_queues SET last_number=$3,updated_at=now() WHERE doctor_id=$1 AND queue_date=$2',[doctorId,date,next]);
    await client.query(`INSERT INTO sehati.notifications(user_id,title,body,data)
      VALUES($1,'طلب حجز جديد',$2,jsonb_build_object('type','appointment','event','doctor_new_booking_request','soundKey','doctor_new_booking_request','appointmentId',$3::text))`,
      [doctorId,'طلب حجز جديد من '+p.full_name+' بتاريخ '+date,inserted.rows[0].id]);
    await client.query(`INSERT INTO sehati.notifications(user_id,title,body,data)
      VALUES($1,'تم استلام طلب الحجز',$2,jsonb_build_object('type','appointment','event','booking_created','soundKey','booking_created','appointmentId',$3::text))`,
      [req.user.id,'تم استلام طلب حجزك لدى '+doctor.full_name+' بتاريخ '+date,inserted.rows[0].id]);
    await client.query('COMMIT');
    return res.status(201).json({status:'OK',appointmentId:inserted.rows[0].id,number:next,time:timeLabel(slot),date});
  }catch(error){await client.query('ROLLBACK').catch(()=>{});next(error);}
  finally{client.release();}
});

router.get('/appointments/:id/queue-status',requireRole('patient'),async(req,res,next)=>{
 try{
  const r=await query(`SELECT a.id,a.queue_number AS "queueNumber",a.appointment_date AS date,a.appointment_time AS time,
    a.status,q.current_number AS "currentNumber",(SELECT count(*)::int FROM sehati.appointments ahead WHERE ahead.doctor_id=a.doctor_id AND ahead.appointment_date=a.appointment_date AND ahead.queue_number>q.current_number AND ahead.queue_number<a.queue_number AND ahead.status='confirmed') AS "peopleAhead"
   FROM sehati.appointments a JOIN sehati.daily_queues q ON q.doctor_id=a.doctor_id AND q.queue_date=a.appointment_date
   WHERE a.id=$1 AND a.patient_id=$2`,[req.params.id,req.user.id]);
  if(!r.rowCount)return res.status(404).json({error:'NOT_FOUND',message:'الموعد غير موجود.'});
  res.json({item:r.rows[0]});
 }catch(e){next(e);}
});
router.get('/doctor/queues',requireRole('doctor'),async(req,res,next)=>{
 try{
  const active=await query(`SELECT 1 FROM sehati.doctor_profiles dp WHERE dp.user_id=$1 AND dp.approved=true
   AND EXISTS(SELECT 1 FROM sehati.subscriptions s WHERE s.doctor_id=$1 AND s.status='active' AND (s.starts_at IS NULL OR s.starts_at<=now()) AND (s.expires_at IS NULL OR s.expires_at>now()))`,[req.user.id]);
  if(!active.rowCount)return res.status(403).json({error:'DOCTOR_NOT_ACTIVE',message:'حساب الطبيب أو الاشتراك غير فعال.'});
  const date=String(req.query.date||'');
  if(!/^\d{4}-\d{2}-\d{2}$/.test(date))return res.status(400).json({error:'INVALID_DATE',message:'تاريخ الطابور غير صالح.'});
  const r=await query(`SELECT q.queue_date AS date,q.current_number AS "currentNumber",q.last_number AS "lastNumber",
    COALESCE(json_agg(json_build_object('id',a.id,'patientId',a.patient_id,'patientName',a.patient_name_snapshot,'number',a.queue_number,'time',a.appointment_time,'status',a.status) ORDER BY a.queue_number) FILTER(WHERE a.id IS NOT NULL),'[]') AS items
   FROM sehati.daily_queues q LEFT JOIN sehati.appointments a ON a.doctor_id=q.doctor_id AND a.appointment_date=q.queue_date
   WHERE q.doctor_id=$1 AND q.queue_date=$2 GROUP BY q.doctor_id,q.queue_date,q.current_number,q.last_number`,[req.user.id,date]);
  res.json({queue:r.rows[0]||{date,currentNumber:0,lastNumber:0,items:[]}});
 }catch(e){next(e);}
});
router.post('/doctor/queues/next',requireRole('doctor'),async(req,res,next)=>{
 const client=await pool.connect();
 try{
  const active=await client.query(`SELECT 1 FROM sehati.doctor_profiles dp WHERE dp.user_id=$1 AND dp.approved=true
   AND EXISTS(SELECT 1 FROM sehati.subscriptions s WHERE s.doctor_id=$1 AND s.status='active' AND (s.starts_at IS NULL OR s.starts_at<=now()) AND (s.expires_at IS NULL OR s.expires_at>now()))`,[req.user.id]);
  if(!active.rowCount)return res.status(403).json({error:'DOCTOR_NOT_ACTIVE',message:'حساب الطبيب أو الاشتراك غير فعال.'});
  const date=String(req.body?.date||'');
  if(!/^\d{4}-\d{2}-\d{2}$/.test(date))return res.status(400).json({error:'INVALID_DATE',message:'تاريخ الطابور غير صالح.'});
  await client.query('BEGIN');
  const q=await client.query('SELECT current_number,last_number FROM sehati.daily_queues WHERE doctor_id=$1 AND queue_date=$2 FOR UPDATE',[req.user.id,date]);
  if(!q.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'QUEUE_NOT_FOUND',message:'لا يوجد طابور لهذا اليوم.'});}
  const current=Number(q.rows[0].current_number);
  const nextPatient=await client.query(`SELECT id,patient_id AS "patientId",patient_name_snapshot AS "patientName",queue_number AS number,appointment_time AS time
   FROM sehati.appointments WHERE doctor_id=$1 AND appointment_date=$2 AND queue_number>$3 AND status='confirmed'
   ORDER BY queue_number LIMIT 1`,[req.user.id,date,current]);
  if(!nextPatient.rowCount){await client.query('ROLLBACK');return res.status(200).json({item:null,message:'لا يوجد مريض مؤكد تالٍ في الطابور.'});}
  await client.query('UPDATE sehati.daily_queues SET current_number=$3,updated_at=now() WHERE doctor_id=$1 AND queue_date=$2',[req.user.id,date,nextPatient.rows[0].number]);
  await client.query(`INSERT INTO sehati.notifications(user_id,title,body,data)
   VALUES($1,'اقترب دورك','حان وقت الاستعداد لمراجعة الطبيب',jsonb_build_object('type','queue','appointmentId',$2::text,'queueNumber',$3::int))`,[nextPatient.rows[0].patientId,nextPatient.rows[0].id,nextPatient.rows[0].number]);
  await client.query('COMMIT');res.json({item:nextPatient.rows[0]});
 }catch(e){await client.query('ROLLBACK').catch(()=>{});next(e);}
 finally{client.release();}
});
router.patch('/appointments/:id/cancel',requireRole('patient'),async(req,res,next)=>{
 try{
  const r=await query(`UPDATE sehati.appointments a SET status='cancelled'
   WHERE a.id=$1 AND a.patient_id=$2 AND a.status IN ('pending','confirmed')
    AND (a.status='pending' OR EXISTS(SELECT 1 FROM sehati.daily_queues q
      WHERE q.doctor_id=a.doctor_id AND q.queue_date=a.appointment_date AND a.queue_number>q.current_number))
   RETURNING a.id,a.doctor_id AS "doctorId",a.appointment_date AS date`,[req.params.id,req.user.id]);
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
      upper(a.visit_type) AS "visitType",a.patient_id AS "patientId",
      ar.amount::float8 AS "paidAmount",ar.currency AS "paidCurrency",ar.recorded_at AS "paidRecordedAt"
      FROM sehati.appointments a LEFT JOIN sehati.appointment_revenue ar ON ar.appointment_id=a.id
      WHERE a.doctor_id=$1 ORDER BY a.appointment_date DESC,a.queue_number LIMIT 300`,[req.user.id]);
    res.json({items:r.rows});
  }catch(e){next(e);}
});
router.get('/doctor/patients',requireRole('doctor'),async(req,res,next)=>{
  try{
    const active=await query(`SELECT 1 FROM sehati.doctor_profiles dp WHERE dp.user_id=$1 AND dp.approved=true
      AND EXISTS(SELECT 1 FROM sehati.subscriptions s WHERE s.doctor_id=$1 AND s.status='active'
      AND (s.starts_at IS NULL OR s.starts_at<=now()) AND (s.expires_at IS NULL OR s.expires_at>now()))`,[req.user.id]);
    if(!active.rowCount)return res.status(403).json({error:'DOCTOR_NOT_ACTIVE',message:'حساب الطبيب غير معتمد أو الاشتراك غير فعال.'});
    const result=await query(`WITH patient_activity AS (
      SELECT patient_id,count(*)::int AS appointment_count,max(appointment_date) AS last_appointment
      FROM sehati.appointments WHERE doctor_id=$1 AND status<>'cancelled' GROUP BY patient_id
    ), latest_name AS (
      SELECT DISTINCT ON (patient_id) patient_id,patient_name_snapshot FROM sehati.appointments
      WHERE doctor_id=$1 AND status<>'cancelled' ORDER BY patient_id,appointment_date DESC,created_at DESC
    )
    SELECT pa.patient_id AS "patientId",COALESCE(NULLIF(ln.patient_name_snapshot,''),u.full_name) AS name,
      u.phone,pa.appointment_count AS "appointmentCount",pa.last_appointment AS "lastAppointment"
    FROM patient_activity pa JOIN sehati.users u ON u.id=pa.patient_id
    LEFT JOIN latest_name ln ON ln.patient_id=pa.patient_id ORDER BY name,pa.patient_id`,[req.user.id]);
    res.json({items:result.rows});
  }catch(e){next(e);}
});
router.post('/doctor/appointments/:id/payment',requireRole('doctor'),async(req,res,next)=>{
 try{
  const amount=Number(req.body?.amount),currency=String(req.body?.currency||'SYP').toUpperCase();
  if(!Number.isFinite(amount)||amount<=0||amount>100000000000||!['SYP','EUR','USD'].includes(currency))
   return res.status(400).json({error:'INVALID_PAYMENT_AMOUNT',message:'أدخل مبلغاً صحيحاً وعملة مدعومة.'});
  const client=await pool.connect();
  try{
   await client.query('BEGIN');
   const appointment=await client.query("SELECT id FROM sehati.appointments WHERE id=$1 AND doctor_id=$2 AND status='done' FOR UPDATE",[req.params.id,req.user.id]);
   if(!appointment.rowCount){await client.query('ROLLBACK');return res.status(404).json({error:'COMPLETED_APPOINTMENT_NOT_FOUND',message:'يمكن تسجيل المبلغ لموعد مكتمل تابع لحسابك فقط.'});}
   const saved=await client.query('INSERT INTO sehati.appointment_revenue(appointment_id,doctor_id,amount,currency,recorded_by) VALUES($1,$2,$3,$4,$2) ON CONFLICT(appointment_id) DO NOTHING RETURNING appointment_id AS "appointmentId",amount::float8 AS amount,currency,recorded_at AS "recordedAt"',
    [req.params.id,req.user.id,amount,currency]);
   if(!saved.rowCount){await client.query('ROLLBACK');return res.status(409).json({error:'PAYMENT_ALREADY_RECORDED',message:'تم تسجيل مبلغ هذا الموعد مسبقاً ولا يمكن تغييره.'});}
   await client.query('COMMIT');
   res.status(201).json({item:saved.rows[0],manual:true});
  }catch(e){await client.query('ROLLBACK').catch(()=>{});throw e;}finally{client.release();}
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
      VALUES($1,$2,$3,jsonb_build_object('type','appointment','appointmentId',$4::text,'status',$5::text,
        'event',CASE WHEN $5='confirmed' THEN 'booking_accepted' ELSE 'appointment_status' END,
        'soundKey',CASE WHEN $5='confirmed' THEN 'booking_accepted' ELSE 'appointment_status' END))`,
      [r.rows[0].patientId,status==='confirmed'?'تم قبول الحجز':'تحديث الموعد',labels[status],r.rows[0].id,status]);
    res.json({item:r.rows[0]});
  }catch(e){next(e);}
});
export default router;
