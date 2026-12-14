import { Router } from 'express';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { query } from '../db.js';
import { requireAuth } from '../middleware/auth.js';
const router = Router();
const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
function publicUser(row) {
  return { id: row.id, uid: row.id, name: row.full_name, fullName: row.full_name,
    email: row.email, phone: row.phone, role: row.role, accountType: row.role };
}
function issueAccessToken(user) {
  return jwt.sign({ role: user.role }, process.env.JWT_ACCESS_SECRET,
    { subject: user.id, expiresIn: process.env.JWT_ACCESS_TTL || '15m', algorithm: 'HS256' });
}
router.post('/register', async (req, res, next) => {
  try {
    const name = String(req.body?.name || '').trim().slice(0,160);
    const email = String(req.body?.email || '').trim().toLowerCase();
    const phone = String(req.body?.phone || '').trim().slice(0,32) || null;
    const password = String(req.body?.password || '');
    const requestedRole = String(req.body?.accountType || 'patient').toLowerCase();
    const role = requestedRole === 'clinic' ? 'doctor' : requestedRole;
    if (name.length < 2 || !emailPattern.test(email) || password.length < 10 || !['patient','doctor'].includes(role)) {
      return res.status(400).json({ error:'VALIDATION_ERROR', message:'تحقق من الاسم والبريد وكلمة المرور ونوع الحساب. كلمة المرور 10 أحرف على الأقل.' });
    }
    const passwordHash = await bcrypt.hash(password, 12);
    const created = await query(
      'INSERT INTO sehati.users(email,phone,password_hash,full_name,role) VALUES($1,$2,$3,$4,$5) RETURNING id,full_name,email,phone,role',
      [email,phone,passwordHash,name,role]
    );
    const user = created.rows[0];
    if (role === 'patient') await query('INSERT INTO sehati.patient_profiles(user_id) VALUES($1)',[user.id]);
    if (role === 'doctor') await query(
      "INSERT INTO sehati.doctor_profiles(user_id,approval_status,approved) VALUES($1,'pending',false)",[user.id]);
    return res.status(201).json({ accessToken: issueAccessToken(user), user: publicUser(user) });
  } catch (error) {
    if (error.code === '23505') return res.status(409).json({ error:'ACCOUNT_EXISTS', message:'البريد أو رقم الهاتف مستخدم مسبقاً.' });
    next(error);
  }
});
router.post('/login', async (req,res,next) => {
  try {
    const email = String(req.body?.email || '').trim().toLowerCase();
    const password = String(req.body?.password || '');
    const result = await query('SELECT id,full_name,email,phone,role,password_hash,is_active FROM sehati.users WHERE email=$1',[email]);
    const user = result.rows[0];
    if (!user || !user.is_active || !(await bcrypt.compare(password,user.password_hash))) {
      return res.status(401).json({ error:'INVALID_CREDENTIALS', message:'البريد الإلكتروني أو كلمة المرور غير صحيحة.' });
    }
    await query('UPDATE sehati.users SET last_login_at=now() WHERE id=$1',[user.id]);
    return res.json({ accessToken: issueAccessToken(user), user: publicUser(user) });
  } catch(error) { next(error); }
});
router.get('/me', requireAuth, async (req,res) => res.json({ user: publicUser(req.user) }));
router.post('/logout', requireAuth, async (_req,res) => res.json({ success:true }));
router.post('/forgot-password', (_req,res) => res.status(501).json({
  error:'PASSWORD_RESET_NOT_CONFIGURED',
  message:'خدمة استعادة كلمة المرور تحتاج إعداد مزود بريد ورموز تحقق على السيرفر.'
}));
export default router;
