import nodemailer from 'nodemailer';

let cachedTransport;
function transport(){
  const host=process.env.SMTP_HOST,port=Number(process.env.SMTP_PORT||587);
  const user=process.env.SMTP_USER,password=process.env.SMTP_PASS;
  if(!host||!user||!password||!process.env.SMTP_FROM)throw new Error('EMAIL_PROVIDER_NOT_CONFIGURED');
  if(!cachedTransport)cachedTransport=nodemailer.createTransport({host,port,secure:process.env.SMTP_SECURE==='true'||port===465,auth:{user,pass:password},connectionTimeout:10000,greetingTimeout:10000,socketTimeout:15000});
  return cachedTransport;
}
export async function sendPasswordResetCode(to,code){
  const from=process.env.SMTP_FROM;
  await transport().sendMail({from,to,subject:'رمز استعادة كلمة مرور صحتي',text:`رمز استعادة كلمة المرور هو: ${code}\nصلاحية الرمز 15 دقيقة. إذا لم تطلب الاستعادة فتجاهل هذه الرسالة.`,html:`<div dir="rtl" style="font-family:Arial,sans-serif"><h2>استعادة كلمة مرور صحتي</h2><p>رمز التحقق الخاص بك:</p><strong style="font-size:28px;letter-spacing:5px">${code}</strong><p>تنتهي صلاحية الرمز خلال 15 دقيقة.</p><p>إذا لم تطلب الاستعادة فتجاهل هذه الرسالة.</p></div>`});
}

export async function sendEmailVerificationCode(to,code){
  const from=process.env.SMTP_FROM;
  await transport().sendMail({
    from,to,subject:'رمز تفعيل حساب طريق صحتي',
    text:`رمز تفعيل حسابك هو: ${code}\\nصلاحية الرمز 15 دقيقة. إذا لم تنشئ الحساب فتجاهل هذه الرسالة.`,
    html:`<div dir="rtl" style="font-family:Arial,sans-serif"><h2>تفعيل حساب طريق صحتي</h2><p>رمز التحقق الخاص بك:</p><strong style="font-size:28px;letter-spacing:5px">${code}</strong><p>تنتهي صلاحية الرمز خلال 15 دقيقة.</p><p>إذا لم تنشئ الحساب فتجاهل هذه الرسالة.</p></div>`
  });
}
