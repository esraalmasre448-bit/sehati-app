import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_config.dart';
import '../../data/auth_repository.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.onAuthenticated});
  final VoidCallback onAuthenticated;
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final pass = TextEditingController();
  late final ApiClient api;
  late final AuthRepository auth;
  bool signup = false, busy = false, visible = false, verificationPending = false;
  String role = 'patient', message = '', specialtyId = '';
  List<Map<String,dynamic>> specialties = [];
  bool specialtiesLoading = false;

  @override
  void initState() {
    super.initState();
    api = ApiClient();
    auth = AuthRepository(api);
    _loadSpecialties();
  }

  Future<void> _loadSpecialties() async {
    setState(() => specialtiesLoading = true);
    try {
      final response = await api.get('/api/v1/specialties', auth: false);
      final rows = response['items'];
      if (rows is List && mounted) {
        setState(() => specialties = rows.whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList());
      }
    } catch (_) {
      if (mounted) setState(() => message = 'تعذر تحميل قائمة التخصصات. تحقق من اتصال الخادم.');
    } finally {
      if (mounted) setState(() => specialtiesLoading = false);
    }
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    email.dispose();
    pass.dispose();
    api.close();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    if (!ApiConfig.isConfigured) {
      setState(() => message = 'عنوان خادم صحتي غير مضبوط داخل هذه النسخة. يلزم إعادة بناء التطبيق بعنوان API صحيح.');
      return;
    }
    setState(() { busy = true; message = ''; });
    try {
      if (signup) {
        await auth.register(
          name: name.text,
          email: email.text,
          phone: phone.text,
          password: pass.text,
          accountType: role,
          specialtyId: role == 'patient' ? null : specialtyId,
        );
        if (!mounted) return;
        setState(() => verificationPending = true);
        await _verifyEmail();
      } else {
        await auth.login(email: email.text, password: pass.text);
        if (!mounted) return;
        widget.onAuthenticated();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() { message = e.message; if (e.code == 'EMAIL_NOT_VERIFIED' || e.code == 'EMAIL_PROVIDER_NOT_CONFIGURED' || e.code == 'EMAIL_DELIVERY_FAILED') verificationPending = true; });
    } on ApiConfigurationException catch (e) {
      if (!mounted) return;
      setState(() => message = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => message = 'حدث خطأ غير متوقع. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _verifyEmail() async {
    final code = TextEditingController();
    var dialogBusy = false;
    var dialogMessage = '';
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('تأكيد البريد الإلكتروني'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('أدخل رمز التحقق المكوّن من 6 أرقام الذي أرسلناه إلى ' + email.text.trim() + '.'),
            const SizedBox(height: 12),
            TextField(controller: code, keyboardType: TextInputType.number,
              maxLength: 6, decoration: const InputDecoration(labelText: 'رمز التحقق')),
            if (dialogMessage.isNotEmpty) Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(dialogMessage, style: TextStyle(color: Theme.of(dialogContext).colorScheme.error)),
            ),
          ]),
          actions: [
            TextButton(onPressed: dialogBusy ? null : () => Navigator.pop(dialogContext), child: const Text('لاحقاً')),
            TextButton(
              onPressed: dialogBusy ? null : () async {
                setDialogState(() => dialogBusy = true);
                try {
                  await auth.requestEmailVerification(email: email.text);
                  if (dialogContext.mounted) setDialogState(() => dialogMessage = 'إذا كان الحساب بحاجة إلى التحقق، فسيصلك رمز جديد.');
                } on ApiException catch (e) {
                  if (dialogContext.mounted) setDialogState(() => dialogMessage = e.message);
                } catch (_) {
                  if (dialogContext.mounted) setDialogState(() => dialogMessage = 'تعذر إعادة إرسال الرمز. حاول لاحقاً.');
                } finally {
                  if (dialogContext.mounted) setDialogState(() => dialogBusy = false);
                }
              },
              child: const Text('إعادة إرسال الرمز'),
            ),
            FilledButton(
              onPressed: dialogBusy ? null : () async {
                if (!RegExp(r'^[0-9]{6}                setDialogState(() => dialogBusy = true);
                try {
                  await auth.verifyEmail(email: email.text, code: code.text);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  if (!mounted) return;
                  setState(() { verificationPending = false; message = ''; });
                  widget.onAuthenticated();
                } on ApiException catch (e) {
                  if (dialogContext.mounted) setDialogState(() => dialogMessage = e.message);
                } catch (_) {
                  if (dialogContext.mounted) setDialogState(() => dialogMessage = 'تعذر التحقق من البريد. حاول مرة أخرى.');
                } finally {
                  if (dialogContext.mounted) setDialogState(() => dialogBusy = false);
                }
              },
              child: const Text('تأكيد البريد'),
            ),
          ],
        ),
      ),
    );
    code.dispose();
  }

  Future<void> reset() async {
    final address=email.text.trim();
    if(address.isEmpty||!address.contains('@')){setState(()=>message='اكتب بريدك الإلكتروني الصحيح أولاً.');return;}
    if(!ApiConfig.isConfigured){setState(()=>message='خادم طريق صحتي غير مربوط حالياً.');return;}
    setState(()=>busy=true);
    try{
      await auth.forgotPassword(email:address);
      if(!mounted)return;
      setState(()=>busy=false);
      final code=TextEditingController(),password=TextEditingController();
      await showDialog<void>(context:context,builder:(dialogContext)=>AlertDialog(
        title:const Text('استعادة كلمة السر'),
        content:Column(mainAxisSize:MainAxisSize.min,children:[
          const Text('إذا كان البريد مسجلاً، أدخل رمز التحقق الذي وصلك ثم كلمة السر الجديدة.'),
          const SizedBox(height:12),
          TextField(controller:code,keyboardType:TextInputType.number,maxLength:6,decoration:const InputDecoration(labelText:'رمز التحقق')),
          TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'كلمة السر الجديدة')),
        ]),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('إلغاء')),
          FilledButton(onPressed:busy?null:()async{
            if(code.text.trim().length!=6||password.text.length<10)return;
            setState(()=>busy=true);
            try{await auth.resetPassword(email:address,code:code.text,newPassword:password.text);if(dialogContext.mounted)Navigator.pop(dialogContext);if(mounted)setState(()=>message='تم تغيير كلمة السر. سجّل الدخول من جديد.');}
            on ApiException catch(e){if(mounted)setState(()=>message=e.message);}
            catch(_){if(mounted)setState(()=>message='تعذر تغيير كلمة السر.');}
            finally{if(mounted)setState(()=>busy=false);}
          },child:const Text('تغيير كلمة السر')),
        ],
      ));
      code.dispose();password.dispose();
    }on ApiException catch(e){if(mounted)setState(()=>message=e.message);}
    catch(_){if(mounted)setState(()=>message='تعذر طلب استعادة كلمة السر.');}
    finally{if(mounted)setState(()=>busy=false);}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('حساب طريق صحتي')),
    body: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Form(key: form, child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.health_and_safety, size: 58, color: Color(0xff087f8c)),
            Text(signup ? 'إنشاء حساب' : 'تسجيل الدخول',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall),
            if (signup) ...[
              TextFormField(controller: name,
                decoration: const InputDecoration(labelText: 'الاسم الكامل'),
                validator: (v) => v == null || v.trim().isEmpty ? 'مطلوب' : null),
              TextFormField(controller: phone,
                decoration: const InputDecoration(labelText: 'رقم الهاتف'),
                keyboardType: TextInputType.phone),
              DropdownButtonFormField<String>(
                value: role,
                decoration: const InputDecoration(labelText: 'نوع الحساب'),
                items: const [
                  DropdownMenuItem(value: 'patient', child: Text('مريض')),
                  DropdownMenuItem(value: 'doctor', child: Text('طبيب')),
                  DropdownMenuItem(value: 'clinic', child: Text('عيادة')),
                ],
                onChanged: busy ? null : (v) => setState(() { role = v ?? 'patient'; specialtyId = ''; })),
              if (role != 'patient') DropdownButtonFormField<String>(
                value: specialties.any((s) => s['id'].toString() == specialtyId) ? specialtyId : null,
                decoration: const InputDecoration(labelText: 'التخصص الطبي'),
                items: specialties.map((s) => DropdownMenuItem<String>(value: s['id'].toString(), child: Text((s['name'] ?? '').toString()))).toList(),
                onChanged: busy || specialtiesLoading ? null : (v) => setState(() => specialtyId = v ?? ''),
                validator: (v) => v == null || v.isEmpty ? 'اختر تخصصك الطبي' : null,
                hint: Text(specialtiesLoading ? 'جارٍ تحميل التخصصات...' : 'اختر تخصصك'),
              ),
            ],
            TextFormField(controller: email,
              decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
              keyboardType: TextInputType.emailAddress,
              validator: (v) => v == null || !v.contains('@') || !v.contains('.') ? 'أدخل بريداً صحيحاً' : null),
            TextFormField(controller: pass, obscureText: !visible,
              decoration: InputDecoration(labelText: 'كلمة السر',
                suffixIcon: IconButton(
                  onPressed: busy ? null : () => setState(() => visible = !visible),
                  icon: Icon(visible ? Icons.visibility_off : Icons.visibility))),
              validator: (v) => v == null || v.length < 10 ? '10 أحرف على الأقل' : null),
            if (message.isNotEmpty) Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(message, textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error))),
            FilledButton(onPressed: busy ? null : submit,
              child: busy ? const SizedBox(height: 20, width: 20,
                child: CircularProgressIndicator(strokeWidth: 2))
                : Text(signup ? 'إنشاء الحساب' : 'دخول')),
            if (verificationPending) TextButton(onPressed: busy ? null : _verifyEmail, child: const Text('تأكيد البريد الإلكتروني / إعادة إرسال الرمز')),
            if (!signup) TextButton(onPressed: busy ? null : reset,
              child: const Text('نسيت كلمة السر؟')),
            TextButton(onPressed: busy ? null : () => setState(() {
              signup = !signup; message = '';
            }), child: Text(signup ? 'لديك حساب؟ سجّل الدخول' : 'إنشاء حساب جديد')),
          ],
        )),
      ),
    )),
  );
}
).hasMatch(code.text.trim())) {
                  setDialogState(() => dialogMessage = 'أدخل رمزاً صحيحاً من 6 أرقام.');
                  return;
                }
                setDialogState(() => dialogBusy = true);
                try {
                  await auth.verifyEmail(email: email.text, code: code.text);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  if (!mounted) return;
                  setState(() { verificationPending = false; message = ''; });
                  widget.onAuthenticated();
                } on ApiException catch (e) {
                  if (mounted) setState(() => message = e.message);
                } catch (_) {
                  if (mounted) setState(() => message = 'تعذر التحقق من البريد.');
                } finally {
                  if (dialogContext.mounted) setDialogState(() => dialogBusy = false);
                }
              },
              child: const Text('تأكيد البريد'),
            ),
          ],
        ),
      ),
    );
    code.dispose();
  }

  Future<void> reset() async {
    final address=email.text.trim();
    if(address.isEmpty||!address.contains('@')){setState(()=>message='اكتب بريدك الإلكتروني الصحيح أولاً.');return;}
    if(!ApiConfig.isConfigured){setState(()=>message='خادم طريق صحتي غير مربوط حالياً.');return;}
    setState(()=>busy=true);
    try{
      await auth.forgotPassword(email:address);
      if(!mounted)return;
      setState(()=>busy=false);
      final code=TextEditingController(),password=TextEditingController();
      await showDialog<void>(context:context,builder:(dialogContext)=>AlertDialog(
        title:const Text('استعادة كلمة السر'),
        content:Column(mainAxisSize:MainAxisSize.min,children:[
          const Text('إذا كان البريد مسجلاً، أدخل رمز التحقق الذي وصلك ثم كلمة السر الجديدة.'),
          const SizedBox(height:12),
          TextField(controller:code,keyboardType:TextInputType.number,maxLength:6,decoration:const InputDecoration(labelText:'رمز التحقق')),
          TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'كلمة السر الجديدة')),
        ]),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('إلغاء')),
          FilledButton(onPressed:busy?null:()async{
            if(code.text.trim().length!=6||password.text.length<10)return;
            setState(()=>busy=true);
            try{await auth.resetPassword(email:address,code:code.text,newPassword:password.text);if(dialogContext.mounted)Navigator.pop(dialogContext);if(mounted)setState(()=>message='تم تغيير كلمة السر. سجّل الدخول من جديد.');}
            on ApiException catch(e){if(mounted)setState(()=>message=e.message);}
            catch(_){if(mounted)setState(()=>message='تعذر تغيير كلمة السر.');}
            finally{if(mounted)setState(()=>busy=false);}
          },child:const Text('تغيير كلمة السر')),
        ],
      ));
      code.dispose();password.dispose();
    }on ApiException catch(e){if(mounted)setState(()=>message=e.message);}
    catch(_){if(mounted)setState(()=>message='تعذر طلب استعادة كلمة السر.');}
    finally{if(mounted)setState(()=>busy=false);}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('حساب طريق صحتي')),
    body: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Form(key: form, child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.health_and_safety, size: 58, color: Color(0xff087f8c)),
            Text(signup ? 'إنشاء حساب' : 'تسجيل الدخول',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall),
            if (signup) ...[
              TextFormField(controller: name,
                decoration: const InputDecoration(labelText: 'الاسم الكامل'),
                validator: (v) => v == null || v.trim().isEmpty ? 'مطلوب' : null),
              TextFormField(controller: phone,
                decoration: const InputDecoration(labelText: 'رقم الهاتف'),
                keyboardType: TextInputType.phone),
              DropdownButtonFormField<String>(
                value: role,
                decoration: const InputDecoration(labelText: 'نوع الحساب'),
                items: const [
                  DropdownMenuItem(value: 'patient', child: Text('مريض')),
                  DropdownMenuItem(value: 'doctor', child: Text('طبيب')),
                  DropdownMenuItem(value: 'clinic', child: Text('عيادة')),
                ],
                onChanged: busy ? null : (v) => setState(() { role = v ?? 'patient'; specialtyId = ''; })),
              if (role != 'patient') DropdownButtonFormField<String>(
                value: specialties.any((s) => s['id'].toString() == specialtyId) ? specialtyId : null,
                decoration: const InputDecoration(labelText: 'التخصص الطبي'),
                items: specialties.map((s) => DropdownMenuItem<String>(value: s['id'].toString(), child: Text((s['name'] ?? '').toString()))).toList(),
                onChanged: busy || specialtiesLoading ? null : (v) => setState(() => specialtyId = v ?? ''),
                validator: (v) => v == null || v.isEmpty ? 'اختر تخصصك الطبي' : null,
                hint: Text(specialtiesLoading ? 'جارٍ تحميل التخصصات...' : 'اختر تخصصك'),
              ),
            ],
            TextFormField(controller: email,
              decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
              keyboardType: TextInputType.emailAddress,
              validator: (v) => v == null || !v.contains('@') || !v.contains('.') ? 'أدخل بريداً صحيحاً' : null),
            TextFormField(controller: pass, obscureText: !visible,
              decoration: InputDecoration(labelText: 'كلمة السر',
                suffixIcon: IconButton(
                  onPressed: busy ? null : () => setState(() => visible = !visible),
                  icon: Icon(visible ? Icons.visibility_off : Icons.visibility))),
              validator: (v) => v == null || v.length < 10 ? '10 أحرف على الأقل' : null),
            if (message.isNotEmpty) Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(message, textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error))),
            FilledButton(onPressed: busy ? null : submit,
              child: busy ? const SizedBox(height: 20, width: 20,
                child: CircularProgressIndicator(strokeWidth: 2))
                : Text(signup ? 'إنشاء الحساب' : 'دخول')),
            if (verificationPending) TextButton(onPressed: busy ? null : _verifyEmail, child: const Text('تأكيد البريد الإلكتروني / إعادة إرسال الرمز')),
            if (!signup) TextButton(onPressed: busy ? null : reset,
              child: const Text('نسيت كلمة السر؟')),
            TextButton(onPressed: busy ? null : () => setState(() {
              signup = !signup; message = '';
            }), child: Text(signup ? 'لديك حساب؟ سجّل الدخول' : 'إنشاء حساب جديد')),
          ],
        )),
      ),
    )),
  );
}
