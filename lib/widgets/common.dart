import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import '../models.dart';
import '../theme.dart';

class Logo extends StatelessWidget {
  final double size;
  const Logo({super.key, this.size = 46});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: C.gold, width: size > 60 ? 4 : 2),
          image: const DecorationImage(image: AssetImage('assets/img/logo.png'), fit: BoxFit.cover),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
        ),
      );
}

/// الهيدر النبيتي اللي فوق كل شاشة
class WineHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final Widget? badge;
  final VoidCallback? onBell;
  final bool back;
  const WineHeader({super.key, required this.title, this.subtitle, this.badge, this.onBell, this.back = false});

  @override
  Size get preferredSize => const Size.fromHeight(78);

  @override
  Widget build(BuildContext context) {
    final unread = Store.i.unread;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [C.wine, C.wineDark], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        border: Border(bottom: BorderSide(color: C.gold, width: 3)),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 75,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              if (back)
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_forward, color: Colors.white))
              else
                const Logo(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(
                        child: Text(title,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, height: 1.2))),
                    if (badge != null) ...[const SizedBox(width: 8), badge!],
                  ]),
                  if (subtitle != null)
                    Text(subtitle!, style: const TextStyle(color: C.goldSoft, fontSize: 12.5, height: 1.3), overflow: TextOverflow.ellipsis),
                ]),
              ),
              if (onBell != null)
                InkWell(
                  onTap: onBell,
                  child: Stack(clipBehavior: Clip.none, children: [
                    const Padding(padding: EdgeInsets.all(6), child: Text('🔔', style: TextStyle(fontSize: 24))),
                    if (unread > 0)
                      PositionedDirectional(
                        end: -2,
                        top: -2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(10)),
                          child: Text(ar(unread), style: const TextStyle(color: C.wineDark, fontSize: 11, fontWeight: FontWeight.w800)),
                        ),
                      ),
                  ]),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  const Pill(this.text, {super.key, this.bg = C.goldSoft, this.fg = C.wineDark});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}

class PaperCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? border;
  final VoidCallback? onTap;
  const PaperCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.color, this.border, this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: color ?? C.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: padding,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: border ?? C.line, width: 1.4)),
            child: child,
          ),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final String? icon;
  const SectionTitle(this.text, {super.key, this.icon});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text('${icon != null ? '$icon ' : ''}$text', style: const TextStyle(color: C.wine, fontSize: 16, fontWeight: FontWeight.w800)),
      );
}

/// شريحة اختيار (مذبح / القراءات / إنجيل باكر)
class ChoiceChipX extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const ChoiceChipX({super.key, required this.label, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: on ? C.wine : C.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: on ? C.wine : C.line, width: 1.4),
          ),
          child: Text(label, style: TextStyle(color: on ? Colors.white : C.wine, fontWeight: FontWeight.w700)),
        ),
      );
}

Future<bool> confirm(BuildContext context, String title, String body, {String yes = 'تأكيد', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: C.card,
      title: Text(title, style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800)),
      content: Text(body, style: const TextStyle(fontSize: 15, height: 1.6)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('رجوع', style: TextStyle(color: C.muted))),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(110, 44), backgroundColor: danger ? C.red : C.wine),
          onPressed: () => Navigator.pop(c, true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return r ?? false;
}

void toast(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));

/// بيحوّل الأرقام العربي (٠١٢…) والفارسي لأرقام إنجليزي، ويسيب الأرقام بس.
class WesternDigits extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final t = toWesternDigits(newValue.text).replaceAll(RegExp(r'[^0-9]'), '');
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

String toWesternDigits(String s) => s.split('').map((c) {
      const a = '٠١٢٣٤٥٦٧٨٩', p = '۰۱۲۳۴۵۶۷۸۹';
      if (a.contains(c)) return a.indexOf(c).toString();
      if (p.contains(c)) return p.indexOf(c).toString();
      return c;
    }).join();

/// خانة كلمة السر: أرقام بس، وكيبورد الأرقام دايمًا (علشان الكبار).
class PinField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;
  const PinField({super.key, required this.controller, required this.label, this.autofocus = false, this.onSubmitted});
  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: TextField(
          controller: controller,
          obscureText: true,
          autofocus: autofocus,
          keyboardType: TextInputType.number,
          inputFormatters: [WesternDigits()],
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, letterSpacing: 6, fontWeight: FontWeight.w700),
          decoration: InputDecoration(labelText: label, hintText: 'أرقام بس', hintTextDirection: TextDirection.rtl),
          onSubmitted: onSubmitted,
        ),
      );
}
