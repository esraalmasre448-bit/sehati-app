import jwt from 'jsonwebtoken';
import { query } from '../db.js';
export async function requireAuth(req, res, next) {
  try {
    const header = req.get('authorization') || '';
    const match = header.match(/^Bearer\s+(.+)$/i);
    if (!match) return res.status(401).json({ error: 'UNAUTHENTICATED', message: 'يلزم تسجيل الدخول.' });
    const claims = jwt.verify(match[1], process.env.JWT_ACCESS_SECRET, { algorithms: ['HS256'] });
    const result = await query(
      'SELECT u.id,u.full_name,u.email,u.phone,u.role,u.is_active,dp.provider_type FROM sehati.users u LEFT JOIN sehati.doctor_profiles dp ON dp.user_id=u.id WHERE u.id=$1',
      [claims.sub]
    );
    const user = result.rows[0];
    if (!user || !user.is_active) return res.status(401).json({ error: 'SESSION_INVALID', message: 'الجلسة غير صالحة.' });
    req.user = user;
    next();
  } catch (error) {
    if (error.name === 'JsonWebTokenError' || error.name === 'TokenExpiredError') {
      return res.status(401).json({ error: 'SESSION_INVALID', message: 'انتهت الجلسة أو أصبحت غير صالحة.' });
    }
    next(error);
  }
}
export function requireRole(...roles) {
  return (req, res, next) => roles.includes(req.user?.role)
    ? next()
    : res.status(403).json({ error: 'FORBIDDEN', message: 'هذا الإجراء غير مسموح لهذا الحساب.' });
}
