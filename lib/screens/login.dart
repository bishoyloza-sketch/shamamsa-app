import 'package:flutter/material.dart';

import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// دخول برقم الموبايل: أول مرة كود SMS، وبعد كده كلمة السر.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final phone = TextEditingController();
  final code = TextEditingController();
  final pw = TextEditingController();
  final pw2 = TextEditingController();

  Store get s => Store.i;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Store.i, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(22, 30, 22, 30), children: [
          const Center(child: Logo(size: 130)),
          const SizedBox(height: 16),
          const Text('شمامسة مارجرجس الظاهر',
              textAlign: TextAlign.center, style: TextStyle(color: C.wine, fontSize: 26, fontWeight: FontWeight.w800)),
          const Text('كنيسة الشهيد العظيم مارجرجس بالظاهر', textAlign: TextAlign.center, style: TextStyle(color: C.muted)),
          const SizedBox(height: 6),
          const Text('✠  ✠  ✠', textAlign: TextAlign.center, style: TextStyle(color: C.gold, fontSize: 16)),
          const SizedBox(height: 18),
          PaperCard(padding: const EdgeInsets.all(18), child: _step()),
          const SizedBox(height: 14),
          if (s.step == AuthStep.phone)
            Text(s.live ? 'أول مرة هتسجّل بياناتك وتعمل كلمة سر، والمسئول بيوافق على حسابك.' : 'أول مرة بس هيوصلك كود في رسالة SMS، وبعد كده هتدخل بكلمة سر.',
                textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 12.5)),
          const SizedBox(height: 18),
          if (!s.live) _demoHint(),
        ]),
      ),
    );
  }

  Widget _err() => s.error == null
      ? const SizedBox.shrink()
      : Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.error!, style: const TextStyle(color: C.red, fontSize: 13)));

  Widget _title(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 12), child: Text(t, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)));

  Widget _step() {
    switch (s.step) {
      case AuthStep.phone:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _title('تسجيل الدخول'),
          const Text('رقم الموبايل', style: TextStyle(color: C.muted)),
          const SizedBox(height: 6),
          Directionality(
            textDirection: TextDirection.ltr,
            child: TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: 1),
              decoration: const InputDecoration(prefixText: '🇪🇬 +20  ', hintText: '01xxxxxxxxx'),
              onSubmitted: (_) => s.submitPhone(phone.text),
            ),
          ),
          _err(),
          const SizedBox(height: 16),
          FilledButton(onPressed: s.busy ? null : () => s.submitPhone(phone.text), child: Text(s.busy ? 'لحظة…' : 'التالي')),
        ]);
      case AuthStep.code:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _title('كود التأكيد'),
          Text('بعتنالك كود في رسالة SMS على ${s.phone}', style: const TextStyle(color: C.muted)),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.ltr,
            child: TextField(
              controller: code,
              autofocus: true,
              maxLength: 6,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 14),
              decoration: const InputDecoration(counterText: '', hintText: '------'),
              onSubmitted: (_) => s.submitCode(code.text),
            ),
          ),
          _err(),
          const SizedBox(height: 16),
          FilledButton(onPressed: s.busy ? null : () => s.submitCode(code.text), child: Text(s.busy ? 'لحظة…' : 'تأكيد ودخول')),
          TextButton(onPressed: () => setState(() => s.step = AuthStep.phone), child: const Text('غيّر الرقم', style: TextStyle(color: C.wine))),
        ]);
      case AuthStep.password:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _title('أهلًا بيك'),
          Text('رقم ${s.phone}', style: const TextStyle(color: C.muted)),
          const SizedBox(height: 10),
          TextField(controller: pw, obscureText: true, autofocus: true, decoration: const InputDecoration(labelText: 'كلمة السر'),
              onSubmitted: (_) => s.submitPassword(pw.text)),
          _err(),
          const SizedBox(height: 16),
          FilledButton(onPressed: s.busy ? null : () => s.submitPassword(pw.text), child: Text(s.busy ? 'لحظة…' : 'دخول')),
          TextButton(onPressed: s.forgotPassword, child: Text(s.live ? 'نسيت كلمة السر؟' : 'نسيت كلمة السر؟ ابعتلي كود', style: const TextStyle(color: C.wine))),
          if (s.live)
            TextButton(onPressed: () => setState(() { s.error = null; s.step = AuthStep.register; }), child: const Text('أول مرة؟ سجّل حساب جديد', style: TextStyle(color: C.wine))),
          TextButton(onPressed: () => setState(() { s.error = null; s.step = AuthStep.phone; }), child: const Text('غيّر الرقم', style: TextStyle(color: C.muted))),
        ]);
      case AuthStep.setPassword:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _title('اعمل كلمة سر'),
          Text('أهلًا يا ${s.me?.firstTwo ?? ''}. المرة الجاية هتدخل بالرقم وكلمة السر من غير رسالة.', style: const TextStyle(color: C.muted)),
          const SizedBox(height: 12),
          TextField(controller: pw, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة السر')),
          _err(),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => s.setPassword(pw.text), child: const Text('حفظ ودخول')),
        ]);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _demoHint() => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: C.goldSoft.withValues(alpha: .5), borderRadius: BorderRadius.circular(12), border: Border.all(color: C.gold)),
        child: const Text(
          'نسخة تجريبية · الكود دايمًا 123456\n'
          'شماس: 01012345678\n'
          'المسئول: 01000000000\n'
          'أي رقم تاني = تسجيل شماس جديد',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: C.wineDark, height: 1.6),
        ),
      );
}

/// تسجيل شماس جديد (بيستنى موافقة الأدمن)
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final name = TextEditingController();
  final year = TextEditingController();
  final pw = TextEditingController();
  final services = <Service>{};
  String? err;

  void submit() {
    final parts = name.text.trim().split(RegExp(r'\s+'));
    final y = int.tryParse(year.text.trim());
    setState(() {
      err = parts.length < 3
          ? 'اكتب اسمك ثلاثي على الأقل'
          : (y == null || y < 1930 || y > 2022)
              ? 'سنة الميلاد مش مظبوطة'
              : services.isEmpty
                  ? 'اختار الخدمة اللي عايز تخدم فيها'
                  : pw.text.length < 6
                      ? 'كلمة السر ٦ حروف أو أرقام على الأقل'
                      : null;
    });
    if (err == null) Store.i.register(name: name.text, birthYear: y!, services: services, password: pw.text);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Store.i, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    return Scaffold(
      appBar: const WineHeader(title: 'تسجيل شماس جديد', subtitle: 'البيانات دي بتروح للمسئول يوافق عليها'),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        PaperCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('رقم الموبايل: ${Store.i.phone}', style: const TextStyle(color: C.muted)),
            const SizedBox(height: 12),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'الاسم بالكامل (ثلاثي على الأقل)')),
            const SizedBox(height: 12),
            TextField(controller: year, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سنة الميلاد')),
            const SizedBox(height: 14),
            const Text('الخدمة اللي عايز تخدم فيها', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final sv in Service.values)
                ChoiceChipX(
                    label: serviceLabel[sv]!,
                    on: services.contains(sv),
                    onTap: () => setState(() => services.contains(sv) ? services.remove(sv) : services.add(sv))),
            ]),
            const SizedBox(height: 14),
            TextField(controller: pw, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة سر للدخول بعد كده')),
            if ((err ?? Store.i.error) != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text((err ?? Store.i.error)!, style: const TextStyle(color: C.red))),
            const SizedBox(height: 18),
            FilledButton(onPressed: Store.i.busy ? null : submit, child: Text(Store.i.busy ? 'لحظة…' : 'إرسال للموافقة')),
          ]),
        ),
        TextButton(onPressed: Store.i.logout, child: const Text('رجوع', style: TextStyle(color: C.wine))),
      ]),
    );
  }
}

class PendingScreen extends StatelessWidget {
  const PendingScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final d = Store.i.me!;
    final rejected = d.status == Status.rejected;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(26),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Logo(size: 110),
              const SizedBox(height: 22),
              Text(rejected ? 'الطلب ماتقبلش' : 'طلبك وصل ✓', style: const TextStyle(color: C.wine, fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Text(
                rejected
                    ? 'كلّم مسئول الشمامسة لو في حاجة غلط.'
                    : 'أهلًا يا ${d.firstTwo}. المسئول هيراجع بياناتك ويوافق، وهيوصلك إشعار أول ما الحساب يتفعّل.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, height: 1.7),
              ),
              const SizedBox(height: 26),
              OutlinedButton(onPressed: Store.i.logout, child: const Text('خروج')),
            ]),
          ),
        ),
      ),
    );
  }
}
