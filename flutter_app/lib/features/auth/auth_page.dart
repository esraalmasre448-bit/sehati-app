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
  bool signup = false, busy = false, visible = false;
  String role = 'patient', message = '';

  @override
  void initState() {
    super.initState();
    api = ApiClient();
    auth = AuthRepository(api);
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
      setState(() => message = 'خادم صحتي غير مربوط حالياً. سيتم ضبط عنوانه بعد تجهيز السيرفر.');
      return;
    }
    setState(() { busy = true; message = ''; });
    try {
      if (signup) {
        final user = await auth.register(
          name: name.text,
          email: email.text,
          phone: phone.text,
          password: pass.text,
          accountType: role,
        );
        if (!mounted) return;
        setState(() => message = user['message']?.toString() ??
            'تم إرسال طلب إنشاء الحساب. اتبع تعليمات التحقق التي يعرضها الخادم.');
      } else {
        await auth.login(email: email.text, password: pass.text);
        if (!mounted) return;
        widget.onAuthenticated();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => message = e.message);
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

  Future<void> reset() async {
    if (email.text.trim().isEmpty || !email.text.contains('@')) {
      setState(() => message = 'اكتب بريدك الإلكتروني الصحيح أولاً.');
      return;
    }
    if (!ApiConfig.isConfigured) {
      setState(() => message = 'خادم صحتي غير مربوط حالياً.');
      return;
    }
    setState(() { busy = true; message = ''; });
    try {
      await auth.forgotPassword(email: email.text);
      if (mounted) setState(() => message = 'إذا كان البريد مسجلاً، ستصلك تعليمات استعادة كلمة السر.');
    } on ApiException catch (e) {
      if (mounted) setState(() => message = e.message);
    } catch (_) {
      if (mounted) setState(() => message = 'تعذر طلب استعادة كلمة السر.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('حساب صحتي')),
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
                onChanged: busy ? null : (v) => setState(() => role = v ?? 'patient')),
            ],
            TextFormField(controller: email,
              decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
              keyboardType: TextInputType.emailAddress,
              validator: (v) => v == null || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+
                ? 'أدخل بريداً صحيحاً' : null),
            TextFormField(controller: pass, obscureText: !visible,
              decoration: InputDecoration(labelText: 'كلمة السر',
                suffixIcon: IconButton(
                  onPressed: busy ? null : () => setState(() => visible = !visible),
                  icon: Icon(visible ? Icons.visibility_off : Icons.visibility))),
              validator: (v) => v == null || v.length < 8 ? '8 أحرف على الأقل' : null),
            if (message.isNotEmpty) Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(message, textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error))),
            FilledButton(onPressed: busy ? null : submit,
              child: busy ? const SizedBox(height: 20, width: 20,
                child: CircularProgressIndicator(strokeWidth: 2))
                : Text(signup ? 'إنشاء الحساب' : 'دخول')),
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
).hasMatch(v.trim())
                ? 'أدخل بريداً صحيحاً' : null),
            TextFormField(controller: pass, obscureText: !visible,
              decoration: InputDecoration(labelText: 'كلمة السر',
                suffixIcon: IconButton(
                  onPressed: busy ? null : () => setState(() => visible = !visible),
                  icon: Icon(visible ? Icons.visibility_off : Icons.visibility))),
              validator: (v) => v == null || v.length < 8 ? '8 أحرف على الأقل' : null),
            if (message.isNotEmpty) Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(message, textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error))),
            FilledButton(onPressed: busy ? null : submit,
              child: busy ? const SizedBox(height: 20, width: 20,
                child: CircularProgressIndicator(strokeWidth: 2))
                : Text(signup ? 'إنشاء الحساب' : 'دخول')),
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
).hasMatch(v.trim())
                ? 'أدخل بريداً صحيحاً' : null),
            TextFormField(controller: pass, obscureText: !visible,
              decoration: InputDecoration(labelText: 'كلمة السر',
                suffixIcon: IconButton(
                  onPressed: busy ? null : () => setState(() => visible = !visible),
                  icon: Icon(visible ? Icons.visibility_off : Icons.visibility))),
              validator: (v) => v == null || v.length < 8 ? '8 أحرف على الأقل' : null),
            if (message.isNotEmpty) Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(message, textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error))),
            FilledButton(onPressed: busy ? null : submit,
              child: busy ? const SizedBox(height: 20, width: 20,
                child: CircularProgressIndicator(strokeWidth: 2))
                : Text(signup ? 'إنشاء الحساب' : 'دخول')),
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
).hasMatch(v.trim())
                ? 'أدخل بريداً صحيحاً' : null),
            TextFormField(controller: pass, obscureText: !visible,
              decoration: InputDecoration(labelText: 'كلمة السر',
                suffixIcon: IconButton(
                  onPressed: busy ? null : () => setState(() => visible = !visible),
                  icon: Icon(visible ? Icons.visibility_off : Icons.visibility))),
              validator: (v) => v == null || v.length < 8 ? '8 أحرف على الأقل' : null),
            if (message.isNotEmpty) Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(message, textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error))),
            FilledButton(onPressed: busy ? null : submit,
              child: busy ? const SizedBox(height: 20, width: 20,
                child: CircularProgressIndicator(strokeWidth: 2))
                : Text(signup ? 'إنشاء الحساب' : 'دخول')),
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
