import 'dotenv/config';
import express from 'express';
import helmet from 'helmet';
import cors from 'cors';
import rateLimit from 'express-rate-limit';
import { pool, query } from './db.js';
import authRoutes from './routes/auth.js';
import patientRoutes from './routes/patient.js';
import appointmentRoutes from './routes/appointments.js';
import doctorRoutes from './routes/doctor.js';
import adminRoutes from './routes/admin.js';
import communicationRoutes from './routes/communication.js';
import medicalFileRoutes from './routes/medical-files.js';
import { startNotificationListener, stopNotificationListener, notificationListenerStatus } from './services/notification_stream.js';
import { notificationPushStatus } from './services/notification_push.js';
const app=express();
app.set('trust proxy',1);
app.disable('x-powered-by');
app.use(helmet());
const allowed=(process.env.CORS_ORIGINS||'').split(',').map(x=>x.trim()).filter(Boolean);
if(!process.env.JWT_ACCESS_SECRET || Buffer.byteLength(process.env.JWT_ACCESS_SECRET)<32) throw new Error('JWT_ACCESS_SECRET must contain at least 32 bytes');
app.use(cors({origin:(origin,cb)=>!origin||allowed.includes(origin)?cb(null,true):cb(new Error('Origin not allowed')),credentials:false}));
app.use(express.json({limit:'1mb'}));
app.use(rateLimit({windowMs:15*60*1000,limit:300,standardHeaders:'draft-7',legacyHeaders:false}));
app.get('/healthz',async(_req,res)=>{
  try{await pool.query('SELECT 1');const notifications=notificationListenerStatus();const healthy=notifications.connected;res.status(healthy?200:503).json({status:healthy?'ok':'degraded',database:'connected',notificationStream:notifications,notificationPush:notificationPushStatus()});}
  catch(_){res.status(503).json({status:'degraded',database:'unavailable'});}
});
app.use('/api/v1/auth',rateLimit({windowMs:15*60*1000,limit:30,standardHeaders:'draft-7',legacyHeaders:false}),authRoutes);
app.get('/api/v1/specialties',async(_req,res,next)=>{
  try{const r=await query('SELECT id,name_ar AS name,name_en AS "nameEn",icon_key AS "iconKey" FROM sehati.specialties WHERE is_active=true ORDER BY sort_order,name_ar');res.json({items:r.rows});}
  catch(e){next(e);}
});
app.use('/api/v1',patientRoutes);
app.use('/api/v1',appointmentRoutes);
app.use('/api/v1',doctorRoutes);
app.use('/api/v1',adminRoutes);
app.use('/api/v1',communicationRoutes);
app.use('/api/v1',medicalFileRoutes);
app.use((req,res)=>res.status(404).json({error:'NOT_FOUND',message:'المسار غير موجود.'}));
app.use((error,_req,res,_next)=>{
  console.error('API error:',error.message);
  res.status(500).json({error:'INTERNAL_ERROR',message:'حدث خطأ داخلي. حاول لاحقاً.'});
});
const port=Number(process.env.PORT||8080);
const server=app.listen(port,'0.0.0.0',()=>console.log('Sehati API listening on '+port));
await startNotificationListener();
async function shutdown(){await stopNotificationListener();await new Promise(resolve=>server.close(resolve));await pool.end();process.exit(0);}
process.on('SIGTERM',shutdown);process.on('SIGINT',shutdown);
