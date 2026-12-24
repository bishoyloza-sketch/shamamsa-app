import 'package:flutter/material.dart';

import '../theme.dart';

/// توحيد الحروف علشان «أمير» = «امير» و«مجدى» = «مجدي».
String normName(String s) => s
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'[ً-ْـ]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// نفس الشخص حتى لو اسمه مكتوب ثلاثي مرة ورباعي مرة: «عاطف فريد جبران» و«عاطف فريد جبران عطالله».
bool sameName(String a, String b) {
  final x = normName(a), y = normName(b);
  if (x == y) return true;
  final (s, l) = x.length < y.length ? (x, y) : (y, x);
  return s.split(' ').length >= 3 && l.startsWith('$s ');
}

/// اقتراح أسامي: اللي بيبدأ بالكلام المكتوب كلمة كلمة (آخر كلمة ممكن تكون ناقصة).
List<String> suggestNames(String typed, Iterable<String> pool, {int max = 8}) {
  final t = normName(typed);
  if (t.isEmpty) return const [];
  final words = t.split(' ');
  final seen = <String>{};
  final starts = <String>[], contains = <String>[];
  for (final n in pool) {
    final nn = normName(n);
    if (nn.isEmpty || !seen.add(nn)) continue;
    final nw = nn.split(' ');
    bool matchAt(int i) {
      if (i + words.length > nw.length) return false;
      for (var k = 0; k < words.length; k++) {
        final last = k == words.length - 1;
        if (last ? !nw[i + k].startsWith(words[k]) : nw[i + k] != words[k]) return false;
      }
      return true;
    }

    if (matchAt(0)) {
      starts.add(n);
    } else {
      for (var i = 1; i < nw.length; i++) {
        if (matchAt(i)) {
          contains.add(n);
          break;
        }
      }
    }
  }
  starts.sort((a, b) => a.length.compareTo(b.length));
  return [...starts, ...contains].take(max).toList();
}

/// خانة اسم بتقترح الأسامي وانت بتكتب.
class NameField extends StatefulWidget {
  final TextEditingController controller;
  final Iterable<String> Function() pool;
  final String label;
  final ValueChanged<String>? onPicked;
  final bool autofocus;
  const NameField({super.key, required this.controller, required this.pool, required this.label, this.onPicked, this.autofocus = false});
  @override
  State<NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<NameField> {
  final focus = FocusNode();
  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return RawAutocomplete<String>(
      textEditingController: w.controller,
      focusNode: focus,
      optionsBuilder: (v) => suggestNames(v.text, w.pool()),
      onSelected: (v) {
        w.controller.text = v;
        w.onPicked?.call(v);
      },
      fieldViewBuilder: (c, ctl, focus, submit) => TextField(
        controller: ctl,
        focusNode: focus,
        autofocus: w.autofocus,
        decoration: InputDecoration(labelText: w.label),
        onSubmitted: (_) => submit(),
      ),
      optionsViewBuilder: (c, select, options) => Align(
        alignment: AlignmentDirectional.topStart,
        child: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(12),
          color: C.card,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260, maxWidth: 340),
            child: ListView(padding: EdgeInsets.zero, shrinkWrap: true, children: [
              for (final o in options)
                InkWell(
                  onTap: () => select(o),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Text(o, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
