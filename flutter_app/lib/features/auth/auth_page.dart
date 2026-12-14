import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class AuthPage extends StatefulWidget {
 const AuthPage({super.key});
 @override State<AuthPage> createState()=>_AuthPageState();
}
class _AuthPageState extends State<AuthPage> {
 final form=GlobalKey<FormState>();
 final name=TextEditingController(), phone=TextEditingController(), email=TextEditingController(), pass=TextEditingController();
 bool signup=false, busy=false, visible=false;
 String role='patient', message='';
 @override void dispose(){name.dispose();phone.dispose();email.dispose();pass.dispose();super.dispose();}
 Future<void> submit() async {
  if(!form.currentState!.validate()) return;
  setState(()=>busy=true);
  try {
   final auth=FirebaseAuth.instance;
   if(signup) {
    final c=await auth.createUserWithEmailAndPassword(email:email.text.trim(),password:pass.text);
    await c.user!.updateDisplayName(name.text.trim());
    await FirebaseFirestore.instance.collection('users').doc(c.user!.uid).set({
     'name':name.text.trim(),'phone':phone.text.trim(),'email':email.text.trim(),
     'accountType':role,'createdAt':FieldValue.serverTimestamp(),'emailVerified':false,
    });
    await c.user!.sendEmailVerification();
    await auth.signOut();
    message='تم إنشاء الحساب. تحقق من بريدك ثم سجّل الدخول.';
   } else {
    final c=await auth.signInWithEmailAndPassword(email:email.text.trim(),password:pass.text);
    await c.user!.reload();
    if(!FirebaseAuth.instance.currentUser!.emailVerified) {
     await FirebaseAuth.instance.currentUser!.sendEmailVerification();
     await auth.signOut();
     message='تحقق من بريدك؛ أرسلنا رابطاً جديداً.';
    }
   }
  } on FirebaseAuthException catch(e) {
   message=switch(e.code) {
    'email-already-in-use'=>'البريد مسجل مسبقاً.',
    'weak-password'=>'كلمة السر ضعيفة.',
    'invalid-email'=>'البريد غير صحيح.',
    'user-not-found'||'wrong-password'||'invalid-credential'=>'بيانات الدخول غير صحيحة.',
    'network-request-failed'=>'تحقق من الإنترنت.',
    _=>'تعذر إكمال العملية: ${e.code}',
   };
  } catch(_) { message='تعذر إكمال العملية؛ تحقق من إعدادات Firebase.'; }
  finally { if(mounted)setState(()=>busy=false); }
 }
 Future<void> reset() async {
  if(email.text.trim().isEmpty){setState(()=>message='اكتب بريدك أولاً.');return;}
  try { await FirebaseAuth.instance.sendPasswordResetEmail(email:email.text.trim());setState(()=>message='أرسلنا رابط إعادة تعيين كلمة السر.'); }
  catch(_){setState(()=>message='تعذر إرسال رابط الاستعادة.');}
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('حساب صحتي')),
  body:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(22),child:ConstrainedBox(
   constraints:const BoxConstraints(maxWidth:480),
   child:Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const Icon(Icons.health_and_safety,size:58,color:Color(0xff087f8c)),
    Text(signup?'إنشاء حساب':'تسجيل الدخول',textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineSmall),
    if(signup)...[
     TextFormField(controller:name,decoration:const InputDecoration(labelText:'الاسم الكامل'),validator:(v)=>v==null||v.trim().isEmpty?'مطلوب':null),
     TextFormField(controller:phone,decoration:const InputDecoration(labelText:'رقم الهاتف'),keyboardType:TextInputType.phone),
     DropdownButtonFormField<String>(initialValue:role,decoration:const InputDecoration(labelText:'نوع الحساب'),items:const [DropdownMenuItem(value:'patient',child:Text('مريض')),DropdownMenuItem(value:'doctor',child:Text('طبيب')),DropdownMenuItem(value:'clinic',child:Text('عيادة'))],onChanged:(v)=>setState(()=>role=v??'patient')),
    ],
    TextFormField(controller:email,decoration:const InputDecoration(labelText:'البريد الإلكتروني'),validator:(v)=>v==null||!v.contains('@')?'أدخل بريداً صحيحاً':null),
    TextFormField(controller:pass,obscureText:!visible,decoration:InputDecoration(labelText:'كلمة السر',suffixIcon:IconButton(onPressed:()=>setState(()=>visible=!visible),icon:Icon(visible?Icons.visibility_off:Icons.visibility))),validator:(v)=>v==null||v.length<6?'6 أحرف على الأقل':null),
    if(message.isNotEmpty)Text(message,style:TextStyle(color:Theme.of(context).colorScheme.error)),
    FilledButton(onPressed:busy?null:submit,child:busy?const CircularProgressIndicator():Text(signup?'إنشاء الحساب':'دخول')),
    if(!signup)TextButton(onPressed:reset,child:const Text('نسيت كلمة السر؟')),
    TextButton(onPressed:()=>setState((){signup=!signup;message='';}),child:Text(signup?'لديك حساب؟ سجّل الدخول':'إنشاء حساب جديد')),
   ])),
  ))),
 );
}