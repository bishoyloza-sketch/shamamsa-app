import 'package:flutter/material.dart';

import '../data/names.dart';
import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// بيانات شماس، للمسئول بس: بتتفتح بضغطة طويلة على الاسم في الجدول أو من الكشف.
void openPerson(BuildContext context, String name, [VoidCallback? done]) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => PersonScreen(name: name)))
    .then((_) => done?.call());

class PersonScreen extends StatefulWidget {
  final String name;
  const PersonScreen({super.key, required this.name});
  @override
  State<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends State<PersonScreen> {
  Store get s => Store.i;
  static const ranks = ['إبصالتس', 'أغنسطس', 'إيبودياكون', 'دياكون'];
  late final Deacon? acc = s.accountOf(widget.name);
  late final Person? old = s.personOf(widget.name);
  late final phone = TextEditingController(text: (old?.phone ?? '').isNotEmpty ? old!.phone : acc?.phone ?? '');
  late final List<String> _b = (old?.birthDate ?? '').split('-');
  late final year = TextEditingController(text: _b.first.isNotEmpty ? _b.first : '${acc?.birthYear ?? ''}');
  late final month = TextEditingController(text: _b.length == 3 ? '${int.parse(_b[1])}' : '');
  late final day = TextEditingController(text: _b.length == 3 ? '${int.parse(_b[2])}' : '');
  late final rank = TextEditingController(text: old?.rank ?? '');
  late final father = TextEditingController(text: old?.father ?? '');
  late final address = TextEditingController(text: (old?.address ?? '').isNotEmpty ? old!.address : acc?.address ?? '');
  late final notes = TextEditingController(text: old?.notes ?? '');

  @override
  void dispose() {
    for (final c in [phone, year, month, day, rank, father, address, notes]) {
      c.dispose();
    }
    super.dispose();
  }

  /// السنة لوحدها تنفع، ولو اليوم والشهر مكتوبين لازم يبقى تاريخ صحيح. null = غلط
  String? _birth() {
    final y = int.tryParse(year.text), m = int.tryParse(month.text), d = int.tryParse(day.text);
    if (year.text.isEmpty && month.text.isEmpty && day.text.isEmpty) return '';
    if (y == null || y < 1920 || y > DateTime.now().year) return null;
    if (month.text.isEmpty && day.text.isEmpty) return '$y';
    if (m == null || d == null) return null;
    final x = DateTime(y, m, d);
    return x.month == m && x.day == d ? ymd(x) : null;
  }

  void _save() {
    final b = _birth();
    if (b == null) {
      toast(context, 'تاريخ الميلاد مش مظبوط');
      return;
    }
    final err = s.savePerson(Person(name: widget.name, phone: phone.text, birthDate: b, rank: rank.text, father: father.text, address: address.text, notes: notes.text));
    toast(context, err ?? 'اتحفظت بيانات ${widget.name}');
    if (err == null) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final n = normName(widget.name);
    final served = <(Mass, Seat)>[
      for (final l in s.months.values)
        for (final m in l)
          for (final e in m.seats.entries)
            if (e.value != null && normName(s.nameOf(e.value)) == n) (m, e.key),
    ]..sort((a, b) => b.$1.id.compareTo(a.$1.id));
    Widget field(TextEditingController c, String label, {TextInputType? type, int lines = 1}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: c,
            keyboardType: type,
            maxLines: lines,
            inputFormatters: type == null ? null : [WesternDigits()],
            decoration: InputDecoration(labelText: label),
          ),
        );
    return Scaffold(
      appBar: const WineHeader(title: 'بيانات الشماس', back: true),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 30), children: [
        Text(widget.name, style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 19)),
        Text(
          acc != null ? '✓ مسجل في البرنامج برقم ${acc!.phone}' : 'مالوش حساب. لما يسجّل بنفس الاسم أو الموبايل البيانات دي هتتربط بيه لوحدها.',
          style: TextStyle(color: acc != null ? C.green : C.muted, fontSize: 13),
        ),
        const SizedBox(height: 14),
        field(phone, 'الموبايل', type: TextInputType.phone),
        Row(children: [
          Expanded(child: field(day, 'يوم الميلاد', type: TextInputType.number)),
          const SizedBox(width: 8),
          Expanded(child: field(month, 'الشهر', type: TextInputType.number)),
          const SizedBox(width: 8),
          Expanded(child: field(year, 'السنة', type: TextInputType.number)),
        ]),
        Wrap(spacing: 8, children: [
          for (final r in ranks) ChoiceChipX(label: r, on: rank.text == r, onTap: () => setState(() => rank.text = r)),
        ]),
        const SizedBox(height: 8),
        field(rank, 'الرتبة'),
        field(father, 'أب الاعتراف'),
        field(address, 'العنوان', lines: 2),
        field(notes, 'ملاحظات', lines: 2),
        FilledButton(onPressed: _save, child: const Text('حفظ')),
        const SizedBox(height: 6),
        const Text('المسئول بس اللي بيشوف الصفحة دي.', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 12)),
        SectionTitle('خدماته في الجداول (${ar(served.length)})'),
        if (served.isEmpty) const Text('مفيش خدمات في الجداول الموجودة', style: TextStyle(color: C.muted)),
        for (final (m, seat) in served)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(child: Text('${dayTitle(m.date)} · ${m.title}', style: const TextStyle(fontSize: 13))),
              Text(seatLabel[seat]!, style: const TextStyle(color: C.wine, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ]),
          ),
      ]),
    );
  }
}
