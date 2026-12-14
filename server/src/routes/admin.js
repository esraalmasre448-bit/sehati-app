import { Router } from 'express';
import { query } from '../db.js';
import { requireAuth, requireRole } from '../middleware/auth.js';
const router=Router();
router.use('/admin',requireAuth,requireRole('admin'));

router.get('/admin/doctors',async(req,res,next)=>{
  try{
    const status=String(req.query.status||'').trim();
    const r=await query(`SELECT u.id,u.full_name AS name,u.email,u.phone,dp.city,dp.clinic_name AS "clinicName",
      dp.approval_status AS status,dp.approved,s.name_ar AS specialty,dp.created_at AS "createdAt"
      FROM sehati.users u JOIN sehati.doctor_profiles dp ON dp.user_id=u.id
      LEFT JOIN sehati.specialties s ON s.id=dp.specialty_id
      WHERE u.role='doctor' AND ($1='' OR dp.approval_status=$1)
      ORDER BY dp.created_at DESC LIMIT 300`,[status]);
    res.json({items:r.rows});
  }catch(e){next(e);}
});
router.patch('/admin/doctors/:id/approval',async(req,res,next)=>{
  try{
    const status=String(req.body?.status||'').toLowerCase();
    if(!['approved','rejected','suspended','pending'].includes(status))
      return res.status(400).json({error:'INVALID_STATUS',message:'حالة الاعتماد غير صالحة.'});
    if(status==='approved'){
      const profile=await query(`SELECT license_number,specialty_id,city,address,clinic_name FROM sehati.doctor_profiles WHERE user_id=$1`,[req.params.id]);
      const p=profile.rows[0];
      if(!p||!p.license_number||!p.specialty_id||!p.city||!p.address||!p.clinic_name)
        return res.status(409).json({error:'PROFILE_INCOMPLETE',message:'لا يمكن اعتماد الطبيب قبل إكمال الترخيص والتخصص والمدينة والعنوان واسم العيادة.'});
    }
    const r=await query(`UPDATE sehati.doctor_profiles SET approval_status=$2::varchar,approved=($2::text='approved'),updated_at=now()
      WHERE user_id=$1 RETURNING user_id AS id,approval_status AS status,approved`,[req.params.id,status]);
    if(!r.rowCount)return res.status(404).json({error:'DOCTOR_NOT_FOUND',message:'حساب الطبيب غير موجود.'});
    await query(`INSERT INTO sehati.audit_logs(actor_user_id,action,entity_type,entity_id,metadata)
      VALUES($1,'doctor.approval.updated','doctor',$2,$3::jsonb)`,[req.user.id,req.params.id,JSON.stringify({status})]);
    res.json({item:r.rows[0]});
  }catch(e){next(e);}
});
router.post('/admin/doctors/:id/subscription',async(req,res,next)=>{
  try{
    const plan=String(req.body?.planName||'').trim().slice(0,100);
    const amount=Number(req.body?.amount);
    const currency=String(req.body?.currency||'SYP').toUpperCase();
    const expiresAt=req.body?.expiresAt||null;
    if(!plan||!Number.isFinite(amount)||amount<0||!/^[A-Z]{3}$/.test(currency))
      return res.status(400).json({error:'VALIDATION_ERROR',message:'بيانات الاشتراك غير صحيحة.'});
    const exists=await query("SELECT 1 FROM sehati.users u JOIN sehati.doctor_profiles dp ON dp.user_id=u.id WHERE u.id=$1 AND u.role='doctor' AND dp.approved=true",[req.params.id]);
    if(!exists.rowCount)return res.status(404).json({error:'DOCTOR_NOT_FOUND',message:'حساب الطبيب غير موجود.'});
    const r=await query(`INSERT INTO sehati.subscriptions(doctor_id,plan_name,status,starts_at,expires_at,amount,currency)
      VALUES($1,$2,'active',now(),$3,$4,$5) RETURNING id,status,starts_at AS "startsAt",expires_at AS "expiresAt"`,
      [req.params.id,plan,expiresAt,amount,currency]);
    await query(`INSERT INTO sehati.audit_logs(actor_user_id,action,entity_type,entity_id,metadata)
      VALUES($1,'doctor.subscription.created','subscription',$2,$3::jsonb)`,[req.user.id,r.rows[0].id,JSON.stringify({doctorId:req.params.id,plan,amount,currency})]);
    res.status(201).json({item:r.rows[0]});
  }catch(e){next(e);}
});
export default router;
