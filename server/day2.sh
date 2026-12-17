#!/usr/bin/env bash
# Sehati server - day 2 (accounts, doctors, booking, queue). Run: bash day2.sh
set -euo pipefail
cd /root/sehati-server
cat > migrations/0002_core.sql <<'SEHATI_EOF'
-- Day 2: accounts, doctors, booking, queue.
create extension if not exists pgcrypto;
create table users(
  id uuid primary key default gen_random_uuid(),
  email text not null, password_hash text not null,
  name text not null, phone text,
  role text not null check (role in ('patient','doctor','clinic','admin')),
  created_at timestamptz not null default now());
create unique index users_email_uq on users(lower(email));
create table sessions(
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users(id) on delete cascade,
  access_hash text not null unique, refresh_hash text not null unique,
  access_expires timestamptz not null, refresh_expires timestamptz not null,
  revoked_at timestamptz, created_at timestamptz not null default now());
create table specialties(id serial primary key, name text not null unique);
insert into specialties(name) values ('طب الأسنان'),('تقويم أسنان'),('زراعة أسنان'),('أسنان أطفال'),('لثة وأنسجة داعمة'),('معالجة لبية'),('جراحة فم وفكين'),('طب الأطفال'),('حديثي الولادة'),('نسائية وتوليد'),('عقم وإخصاب'),('جراحة أطفال'),('جراحة نسائية'),('طب عام'),('طب الأسرة'),('باطنية'),('جهاز هضمي'),('أمراض الكبد'),('صدرية'),('كلية'),('مسالك بولية'),('غدد صماء وسكري'),('أمراض الدم'),('أمراض معدية'),('حساسية ومناعة'),('تغذية'),('قلبية'),('أوعية دموية'),('أعصاب'),('طب نفسي'),('عظمية ومفاصل'),('روماتيزم'),('علاج فيزيائي'),('طب رياضي'),('طب العيون'),('أنف وأذن وحنجرة'),('سمعيات ونطق'),('جلدية'),('شعر وزراعة'),('جراحة عامة'),('جراحة أعصاب'),('جراحة قلبية'),('جراحة عظمية'),('جراحة عمود فقري'),('جراحة تجميل'),('جراحة سمنة'),('جراحة عيون'),('جراحة أذن وأنف وحنجرة'),('جراحة غدد'),('جراحة هضمية'),('جراحة صدرية'),('جراحة أورام'),('جراحة يد وترميم'),('أورام'),('أشعة تشخيصية'),('مخبر وتحاليل'),('طب الطوارئ'),('تخدير وإنعاش'),('طب الشيخوخة'),('طب مهني'),('طب وقائي وصحة عامة'),('طب السفر'),('طب شرعي'),('طب تلطيفي'),('طب الألم'),('طب النوم'),('طب فيزيائي وإعادة تأهيل'),('طب الوراثة'),('أمراض استقلابية'),('قلبية أطفال'),('أعصاب أطفال'),('طب نفسي أطفال ومراهقين'),('أورام أطفال'),('طب الأم والجنين'),('جراحة الثدي'),('جراحة قولون ومستقيم'),('جراحة زراعة أعضاء'),('جراحة أوعية دموية'),('أشعة تداخلية'),('طب نووي'),('علم الأمراض'),('طب مخبري'),('علاج الأورام بالأشعة');
create table doctor_profiles(
  user_id uuid primary key references users(id) on delete cascade,
  specialty_id int references specialties(id),
  bio text, license_number text, years_experience int,
  city text, address text, clinic_name text, consultation_fee numeric,
  start_hour int not null default 9, end_hour int not null default 17,
  slot_minutes int not null default 30, daily_capacity int not null default 30,
  work_days int[] not null default '{1,2,3,4,5}',
  approval text not null default 'pending' check (approval in ('pending','approved','rejected','suspended')),
  updated_at timestamptz not null default now());
create table doctor_subscriptions(
  id uuid primary key default gen_random_uuid(),
  doctor_id uuid not null references users(id) on delete cascade,
  plan_name text, amount numeric, currency text, expires_at timestamptz,
  created_at timestamptz not null default now());
create table appointments(
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references users(id),
  doctor_id uuid not null references users(id),
  day date not null, number int not null, time_label text not null,
  visit_type text not null default 'CONSULTATION', note text,
  status text not null default 'pending' check (status in ('pending','confirmed','cancelled','done')),
  created_at timestamptz not null default now(),
  unique (doctor_id, day, number));
create unique index appt_active_uq on appointments(patient_id, doctor_id, day) where status in ('pending','confirmed');
create index appt_doctor_idx on appointments(doctor_id, day);
create table doctor_queues(
  doctor_id uuid not null references users(id) on delete cascade,
  day date not null, current_number int not null default 0,
  primary key (doctor_id, day));
SEHATI_EOF
cat > src/routes.js <<'SEHATI_EOF'
'use strict';
const crypto = require('crypto');
require('pg').types.setTypeParser(1082, v => v);
const { promisify } = require('util');
const scrypt = promisify(crypto.scrypt);
const sha = s => crypto.createHash('sha256').update(s).digest('hex');
const tok = () => crypto.randomBytes(32).toString('base64url');
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const fail = (status, error, message) => Object.assign(new Error(message), { statusCode: status, error });

async function hashPw(pw) {
  const salt = crypto.randomBytes(16);
  const key = await scrypt(pw, salt, 64);
  return 's1$' + salt.toString('hex') + '$' + key.toString('hex');
}
async function checkPw(pw, stored) {
  const [v, s, k] = String(stored).split('$');
  if (v !== 's1') return false;
  const key = await scrypt(pw, Buffer.from(s, 'hex'), 64);
  const want = Buffer.from(k, 'hex');
  return want.length === key.length && crypto.timingSafeEqual(want, key);
}
const hits = new Map();
function limit(req, name, max, windowMs) {
  const k = name + ':' + req.ip, now = Date.now();
  const h = (hits.get(k) || []).filter(t => now - t < windowMs);
  if (h.length >= max) throw fail(429, 'RATE_LIMITED', 'محاولات كثيرة. حاول بعد قليل.');
  h.push(now); hits.set(k, h);
}
setInterval(() => hits.clear(), 3600 * 1000).unref();

module.exports = function (app, pool) {
  const q = (sql, p) => pool.query(sql, p);
  // The app sends Content-Type: application/json even with an empty body (cancel, logout...).
  app.removeContentTypeParser('application/json');
  app.addContentTypeParser('application/json', { parseAs: 'string' }, (req, body, done) => {
    if (!body) return done(null, {});
    try { done(null, JSON.parse(body)); } catch (e) { e.statusCode = 400; e.error = 'INVALID_JSON'; done(e); }
  });
  app.setErrorHandler((err, req, reply) => {
    const status = err.statusCode && err.statusCode < 500 ? err.statusCode : 500;
    if (status === 500) req.log.error(err);
    reply.code(status).send({ error: status === 500 ? 'SERVER_ERROR' : (err.error || err.code || 'BAD_REQUEST'), message: status === 500 ? 'خطأ في الخادم.' : err.message });
  });
  const userJson = u => ({ id: u.id, name: u.name, fullName: u.name, email: u.email, phone: u.phone || '', role: u.role, accountType: u.role });
  async function newSession(userId) {
    const a = tok(), r = tok();
    await q("insert into sessions(user_id,access_hash,refresh_hash,access_expires,refresh_expires) values ($1,$2,$3,now()+interval '1 hour',now()+interval '30 days')", [userId, sha(a), sha(r)]);
    return { accessToken: a, refreshToken: r, expiresIn: 3600 };
  }
  async function auth(req) {
    const m = /^Bearer (.+)$/.exec(req.headers.authorization || '');
    if (!m) throw fail(401, 'UNAUTHENTICATED', 'يلزم تسجيل الدخول.');
    const r = await q('select u.* from sessions s join users u on u.id=s.user_id where s.access_hash=$1 and s.revoked_at is null and s.access_expires>now()', [sha(m[1])]);
    if (!r.rowCount) throw fail(401, 'UNAUTHENTICATED', 'انتهت الجلسة.');
    req.user = r.rows[0];
  }
  const need = (...roles) => async req => { await auth(req); if (!roles.includes(req.user.role)) throw fail(403, 'FORBIDDEN', 'غير مسموح.'); };
  const approved = async req => {
    await need('doctor', 'clinic')(req);
    const r = await q("select 1 from doctor_profiles where user_id=$1 and approval='approved'", [req.user.id]);
    if (!r.rowCount) throw fail(403, 'PENDING_APPROVAL', 'حساب الطبيب بانتظار اعتماد الإدارة.');
  };
  const P = '/api/v1';

  // ---------- auth ----------
  app.post(P + '/auth/register', async (req, reply) => {
    limit(req, 'reg', 10, 3600e3);
    const b = req.body || {};
    const name = String(b.name || '').trim(), email = String(b.email || '').trim().toLowerCase();
    const phone = String(b.phone || '').trim(), pw = String(b.password || '');
    const role = String(b.accountType || 'patient');
    if (name.length < 2 || name.length > 80) throw fail(400, 'INVALID_NAME', 'الاسم غير صالح.');
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email) || email.length > 120) throw fail(400, 'INVALID_EMAIL', 'البريد الإلكتروني غير صالح.');
    if (pw.length < 8 || pw.length > 100) throw fail(400, 'WEAK_PASSWORD', 'كلمة السر يجب أن تكون 8 أحرف على الأقل.');
    if (!['patient', 'doctor', 'clinic'].includes(role)) throw fail(400, 'INVALID_ROLE', 'نوع الحساب غير صالح.');
    let u;
    try {
      u = (await q('insert into users(email,password_hash,name,phone,role) values ($1,$2,$3,$4,$5) returning *', [email, await hashPw(pw), name, phone.slice(0, 30), role])).rows[0];
    } catch (e) {
      if (e.code === '23505') throw fail(409, 'EMAIL_EXISTS', 'هذا البريد مسجل مسبقاً.');
      throw e;
    }
    if (role !== 'patient') await q('insert into doctor_profiles(user_id) values ($1)', [u.id]);
    reply.code(201); return { ...(await newSession(u.id)), user: userJson(u) };
  });
  app.post(P + '/auth/login', async req => {
    limit(req, 'login', 15, 60e3);
    const b = req.body || {};
    const r = await q('select * from users where lower(email)=lower($1)', [String(b.email || '').trim()]);
    const ok = r.rowCount ? await checkPw(String(b.password || ''), r.rows[0].password_hash) : (await hashPw('x'), false);
    if (!ok) throw fail(401, 'INVALID_CREDENTIALS', 'البريد أو كلمة السر غير صحيحة.');
    return { ...(await newSession(r.rows[0].id)), user: userJson(r.rows[0]) };
  });
  app.post(P + '/auth/refresh', async req => {
    limit(req, 'refresh', 60, 60e3);
    const t = String((req.body || {}).refreshToken || '');
    const r = await q('update sessions set revoked_at=now() where refresh_hash=$1 and revoked_at is null and refresh_expires>now() returning user_id', [sha(t)]);
    if (!r.rowCount) throw fail(401, 'INVALID_REFRESH', 'انتهت الجلسة، سجّل الدخول من جديد.');
    return newSession(r.rows[0].user_id);
  });
  app.post(P + '/auth/logout', { preHandler: auth }, async req => {
    await q('update sessions set revoked_at=now() where user_id=$1 and revoked_at is null', [req.user.id]);
    return { ok: true };
  });
  app.get(P + '/auth/me', { preHandler: auth }, async req => ({ user: userJson(req.user) }));
  const noMail = async () => { throw fail(501, 'NOT_AVAILABLE', 'استرجاع كلمة السر غير متاح بعد. تواصل مع الدعم.'); };
  app.post(P + '/auth/forgot-password', noMail);
  app.post(P + '/auth/reset-password', noMail);

  // ---------- specialties / doctors ----------
  app.get(P + '/specialties', { preHandler: auth }, async () => ({ items: (await q('select id,name from specialties order by id')).rows }));
  app.get(P + '/doctors', { preHandler: auth }, async req => {
    const query = String(req.query.query || '').trim().slice(0, 60), sp = String(req.query.specialty || '').trim();
    const r = await q(`select u.id, u.name, s.name specialty, d.city, d.clinic_name, d.address, d.consultation_fee fee
      from doctor_profiles d join users u on u.id=d.user_id left join specialties s on s.id=d.specialty_id
      where d.approval='approved' and ($1='' or s.name=$1)
        and ($2='' or u.name ilike '%'||$2||'%' or d.city ilike '%'||$2||'%' or s.name ilike '%'||$2||'%')
      order by u.name limit 100`, [sp, query]);
    return { items: r.rows.map(d => ({ uid: d.id, id: d.id, name: d.name, specialty: d.specialty || '', city: d.city || '', clinicName: d.clinic_name, address: d.address, fee: d.fee })) };
  });
  const profJson = d => ({ specialtyId: d.specialty_id == null ? null : String(d.specialty_id), bio: d.bio, licenseNumber: d.license_number, yearsExperience: d.years_experience, city: d.city, address: d.address, clinicName: d.clinic_name, consultationFee: d.consultation_fee == null ? null : Number(d.consultation_fee), startHour: d.start_hour, endHour: d.end_hour, slotMinutes: d.slot_minutes, dailyCapacity: d.daily_capacity, workDays: d.work_days, approval: d.approval });
  app.get(P + '/doctor/profile', { preHandler: need('doctor', 'clinic') }, async req => {
    const r = await q('select * from doctor_profiles where user_id=$1', [req.user.id]);
    return { profile: r.rowCount ? profJson(r.rows[0]) : null };
  });
  app.put(P + '/doctor/profile', { preHandler: need('doctor', 'clinic') }, async req => {
    const b = req.body || {}, int = (v, lo, hi, d) => { const n = parseInt(v, 10); return Number.isInteger(n) && n >= lo && n <= hi ? n : d; };
    const sp = b.specialtyId == null || b.specialtyId === '' ? null : int(b.specialtyId, 1, 100000, null);
    if (sp !== null && !(await q('select 1 from specialties where id=$1', [sp])).rowCount) throw fail(400, 'INVALID_SPECIALTY', 'التخصص غير صالح.');
    const sh = int(b.startHour, 0, 23, 9), eh = int(b.endHour, 1, 24, 17);
    if (sh >= eh) throw fail(400, 'INVALID_HOURS', 'ساعة البداية يجب أن تكون قبل النهاية.');
    const days = Array.isArray(b.workDays) ? [...new Set(b.workDays.map(Number).filter(n => n >= 1 && n <= 7))] : [1, 2, 3, 4, 5];
    const t = (v, n) => v == null ? null : String(v).trim().slice(0, n);
    const fee = b.consultationFee == null ? null : Math.max(0, Number(b.consultationFee)) || 0;
    await q(`insert into doctor_profiles(user_id,specialty_id,bio,license_number,years_experience,city,address,clinic_name,consultation_fee,start_hour,end_hour,slot_minutes,daily_capacity,work_days)
      values ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14)
      on conflict (user_id) do update set specialty_id=$2,bio=$3,license_number=$4,years_experience=$5,city=$6,address=$7,clinic_name=$8,consultation_fee=$9,start_hour=$10,end_hour=$11,slot_minutes=$12,daily_capacity=$13,work_days=$14,updated_at=now()`,
      [req.user.id, sp, t(b.bio, 1000), t(b.licenseNumber, 60), int(b.yearsExperience, 0, 80, null), t(b.city, 60), t(b.address, 200), t(b.clinicName, 100), fee, sh, eh, int(b.slotMinutes, 5, 240, 30), int(b.dailyCapacity, 1, 500, 30), days]);
    return { ok: true };
  });

  // ---------- booking ----------
  const hhmm = m => String(Math.floor(m / 60)).padStart(2, '0') + ':' + String(m % 60).padStart(2, '0');
  const DATE = /^\d{4}-\d{2}-\d{2}$/;
  const validDate = s => DATE.test(s) && !isNaN(Date.parse(s + 'T00:00:00Z')) && new Date(s + 'T00:00:00Z').toISOString().slice(0, 10) === s;
  const apptJson = (a, upper) => ({ id: a.id, doctorId: a.doctor_id, patientId: a.patient_id, doctorName: a.doctor_name, patientName: a.patient_name, date: a.day, time: a.time_label, number: a.number, queueNumber: a.number, visitType: a.visit_type, note: a.note || '', status: upper ? a.status.toUpperCase() : a.status });
  app.post(P + '/appointments', { preHandler: need('patient') }, async req => {
    const b = req.body || {}, doctorId = String(b.doctorId || ''), date = String(b.date || '');
    const vt = b.visitType === 'FOLLOW_UP' ? 'FOLLOW_UP' : 'CONSULTATION', note = String(b.note || '').slice(0, 300);
    if (!UUID.test(doctorId)) throw fail(400, 'INVALID_DOCTOR', 'معرّف الطبيب غير صالح.');
    if (!validDate(date)) throw fail(400, 'INVALID_DATE', 'التاريخ غير صالح.');
    const today = new Date(Date.now() + 3 * 3600e3).toISOString().slice(0, 10);
    if (date < today) throw fail(400, 'PAST_DATE', 'لا يمكن الحجز بتاريخ سابق.');
    const c = await pool.connect();
    try {
      await c.query('begin');
      await c.query('select pg_advisory_xact_lock(hashtext($1))', [doctorId + date]);
      const d = (await c.query("select *, extract(isodow from $2::date)::int = any(work_days) as works from doctor_profiles where user_id=$1 and approval='approved'", [doctorId, date])).rows[0];
      let out;
      if (!d) out = { status: 'DOCTOR_UNAVAILABLE' };
      else if (!d.works) out = { status: 'DAY_OFF' };
      else {
        const ex = (await c.query("select id,number,status,time_label from appointments where patient_id=$1 and doctor_id=$2 and day=$3 and status in ('pending','confirmed')", [req.user.id, doctorId, date])).rows[0];
        if (ex) out = { status: ex.status === 'confirmed' ? 'EXIST' : 'PENDING_EXIST', number: ex.number, time: ex.time_label, id: ex.id };
        else {
          const st = (await c.query("select count(*) filter (where status in ('pending','confirmed'))::int active, coalesce(max(number),0)::int maxn from appointments where doctor_id=$1 and day=$2", [doctorId, date])).rows[0];
          const total = Math.floor((d.end_hour - d.start_hour) * 60 / d.slot_minutes), n = st.maxn + 1;
          if (st.active >= d.daily_capacity) out = { status: 'CAPACITY' };
          else if (n > total) out = { status: 'FULL' };
          else {
            const time = hhmm(d.start_hour * 60 + (n - 1) * d.slot_minutes);
            const id = (await c.query('insert into appointments(patient_id,doctor_id,day,number,time_label,visit_type,note) values ($1,$2,$3,$4,$5,$6,$7) returning id', [req.user.id, doctorId, date, n, time, vt, note])).rows[0].id;
            out = { status: 'OK', number: n, time, id };
          }
        }
      }
      await c.query('commit');
      return out;
    } catch (e) { await c.query('rollback').catch(() => {}); throw e; } finally { c.release(); }
  });
  const apptSelect = 'select a.*, to_char(a.day,\'YYYY-MM-DD\') day, du.name doctor_name, pu.name patient_name from appointments a join users du on du.id=a.doctor_id join users pu on pu.id=a.patient_id ';
  app.get(P + '/appointments', { preHandler: need('patient') }, async req =>
    ({ items: (await q(apptSelect + 'where a.patient_id=$1 order by a.day desc, a.number limit 100', [req.user.id])).rows.map(a => apptJson(a, false)) }));
  app.patch(P + '/appointments/:id/cancel', { preHandler: need('patient') }, async req => {
    if (!UUID.test(req.params.id)) throw fail(400, 'INVALID_ID', 'معرّف غير صالح.');
    const r = await q("update appointments set status='cancelled' where id=$1 and patient_id=$2 and status in ('pending','confirmed')", [req.params.id, req.user.id]);
    if (!r.rowCount) throw fail(404, 'NOT_FOUND', 'الموعد غير موجود أو لا يمكن إلغاؤه.');
    return { ok: true };
  });
  app.get(P + '/appointments/:id/queue-status', { preHandler: need('patient') }, async req => {
    if (!UUID.test(req.params.id)) throw fail(400, 'INVALID_ID', 'معرّف غير صالح.');
    const a = (await q('select * from appointments where id=$1 and patient_id=$2', [req.params.id, req.user.id])).rows[0];
    if (!a) throw fail(404, 'NOT_FOUND', 'الموعد غير موجود.');
    const cur = (await q('select current_number from doctor_queues where doctor_id=$1 and day=$2', [a.doctor_id, a.day])).rows[0];
    const current = cur ? cur.current_number : 0;
    const ahead = (await q("select count(*)::int n from appointments where doctor_id=$1 and day=$2 and status='confirmed' and number>$3 and number<$4", [a.doctor_id, a.day, current, a.number])).rows[0].n;
    return { item: { queueNumber: a.number, currentNumber: current, peopleAhead: ahead, time: a.time_label, status: a.status } };
  });

  // ---------- doctor side ----------
  app.get(P + '/doctor/appointments', { preHandler: approved }, async req =>
    ({ items: (await q(apptSelect + "where a.doctor_id=$1 and a.day>=current_date-7 order by a.day, a.number limit 300", [req.user.id])).rows.map(a => apptJson(a, true)) }));
  app.patch(P + '/doctor/appointments/:id/status', { preHandler: approved }, async req => {
    if (!UUID.test(req.params.id)) throw fail(400, 'INVALID_ID', 'معرّف غير صالح.');
    const to = String((req.body || {}).status || '').toLowerCase();
    const from = { confirmed: ['pending'], cancelled: ['pending', 'confirmed'], done: ['confirmed'] }[to];
    if (!from) throw fail(400, 'INVALID_STATUS', 'الحالة غير صالحة.');
    const r = await q('update appointments set status=$1 where id=$2 and doctor_id=$3 and status=any($4) returning id', [to, req.params.id, req.user.id, from]);
    if (!r.rowCount) throw fail(409, 'INVALID_TRANSITION', 'لا يمكن تغيير حالة هذا الموعد.');
    return { ok: true };
  });
  const dayOf = v => { const s = String(v || ''); if (!validDate(s)) throw fail(400, 'INVALID_DATE', 'التاريخ غير صالح.'); return s; };
  app.get(P + '/doctor/queues', { preHandler: approved }, async req => {
    const day = dayOf(req.query.date);
    const cur = (await q('select current_number from doctor_queues where doctor_id=$1 and day=$2', [req.user.id, day])).rows[0];
    const items = (await q(apptSelect + "where a.doctor_id=$1 and a.day=$2 and a.status in ('confirmed','done') order by a.number", [req.user.id, day])).rows;
    return { queue: { currentNumber: cur ? cur.current_number : 0, lastNumber: items.length ? items[items.length - 1].number : 0, items: items.map(a => ({ number: a.number, patientName: a.patient_name, status: a.status.toUpperCase(), time: a.time_label })) } };
  });
  app.post(P + '/doctor/queues/next', { preHandler: approved }, async req => {
    const day = dayOf((req.body || {}).date);
    const c = await pool.connect();
    try {
      await c.query('begin');
      await c.query('select pg_advisory_xact_lock(hashtext($1))', [req.user.id + day]);
      await c.query('insert into doctor_queues(doctor_id,day) values ($1,$2) on conflict do nothing', [req.user.id, day]);
      const cur = (await c.query('select current_number from doctor_queues where doctor_id=$1 and day=$2', [req.user.id, day])).rows[0].current_number;
      const nx = (await c.query("select a.number, u.name patient_name from appointments a join users u on u.id=a.patient_id where a.doctor_id=$1 and a.day=$2 and a.status='confirmed' and a.number>$3 order by a.number limit 1", [req.user.id, day, cur])).rows[0];
      let out = { message: 'لا يوجد مريض تالٍ.' };
      if (nx) { await c.query('update doctor_queues set current_number=$3 where doctor_id=$1 and day=$2', [req.user.id, day, nx.number]); out = { item: { number: nx.number, patientName: nx.patient_name } }; }
      await c.query('commit');
      return out;
    } catch (e) { await c.query('rollback').catch(() => {}); throw e; } finally { c.release(); }
  });

  // ---------- admin ----------
  app.get(P + '/admin/doctors', { preHandler: need('admin') }, async req => {
    const st = String(req.query.status || '');
    const r = await q(`select u.id,u.name,u.email,d.city,s.name specialty,d.approval status,d.license_number
      from doctor_profiles d join users u on u.id=d.user_id left join specialties s on s.id=d.specialty_id
      where ($1='' or d.approval=$1) order by d.updated_at desc limit 200`, [st]);
    return { items: r.rows.map(d => ({ id: d.id, name: d.name, email: d.email, city: d.city || '', specialty: d.specialty || '', status: d.status, licenseNumber: d.license_number || '' })) };
  });
  app.patch(P + '/admin/doctors/:id/approval', { preHandler: need('admin') }, async req => {
    const st = String((req.body || {}).status || '');
    if (!UUID.test(req.params.id) || !['pending', 'approved', 'rejected', 'suspended'].includes(st)) throw fail(400, 'INVALID_INPUT', 'بيانات غير صالحة.');
    const r = await q('update doctor_profiles set approval=$1, updated_at=now() where user_id=$2', [st, req.params.id]);
    if (!r.rowCount) throw fail(404, 'NOT_FOUND', 'الطبيب غير موجود.');
    return { ok: true };
  });
  app.post(P + '/admin/doctors/:id/subscription', { preHandler: need('admin') }, async req => {
    const b = req.body || {};
    if (!UUID.test(req.params.id) || isNaN(Date.parse(b.expiresAt))) throw fail(400, 'INVALID_INPUT', 'بيانات غير صالحة.');
    await q('insert into doctor_subscriptions(doctor_id,plan_name,amount,currency,expires_at) values ($1,$2,$3,$4,$5)', [req.params.id, String(b.planName || '').slice(0, 60), Number(b.amount) || 0, String(b.currency || 'SYP').slice(0, 5), b.expiresAt]);
    return { ok: true };
  });
};
SEHATI_EOF
if ! grep -q "require('./routes')" src/index.js; then
  sed -i "s|^async function start|require('./routes')(app, pool);\nasync function start|" src/index.js
fi
grep -c "require('./routes')" src/index.js
docker compose up -d --build
sleep 12
echo "---- health ----"
curl -s http://127.0.0.1/health; echo
echo "---- smoke test ----"
T="test$RANDOM$RANDOM@example.com"; PW="$(openssl rand -hex 8)Aa1"
H='Content-Type: application/json'; U=http://127.0.0.1/api/v1
curl -s -o /dev/null -w "register: %{http_code} (expected 201)\n" -X POST $U/auth/register -H "$H" -d "{\"name\":\"Test User\",\"email\":\"$T\",\"password\":\"$PW\",\"accountType\":\"patient\"}"
LOGIN=$(curl -s -X POST $U/auth/login -H "$H" -d "{\"email\":\"$T\",\"password\":\"$PW\"}")
echo "$LOGIN" | grep -q accessToken && echo "login: OK" || echo "login: FAILED"
AT=$(echo "$LOGIN" | sed -n 's/.*"accessToken":"\([^"]*\)".*/\1/p')
curl -s -o /dev/null -w "me-with-token: %{http_code} (expected 200)\n" $U/auth/me -H "Authorization: Bearer $AT"
curl -s -o /dev/null -w "logout-empty-body: %{http_code} (expected 200)\n" -X POST $U/auth/logout -H "$H" -H "Authorization: Bearer $AT"
curl -s -o /dev/null -w "wrong-password: %{http_code} (expected 401)\n" -X POST $U/auth/login -H "$H" -d "{\"email\":\"$T\",\"password\":\"wrongpass1\"}"
curl -s -o /dev/null -w "me-without-token: %{http_code} (expected 401)\n" $U/auth/me
docker compose exec -T db psql -U sehati -d sehati -c "delete from users where email='$T'" >/dev/null
docker compose ps
echo DONE
