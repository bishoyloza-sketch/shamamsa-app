import 'package:flutter/material.dart';

import '../data/rules.dart';
import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';

class BookingScreen extends StatefulWidget {
  final VoidCallback onBell;
  const BookingScreen({super.key, required this.onBell});
  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  Store get s => Store.i;
  late Set<String> picked = {...?s.myBooking()?.massIds};
  late Set<Service> services = {...(s.myBooking()?.services ?? s.me!.services)}..removeWhere((x) => !Rules.allowed(s.me!, x));
  late Map<String, Service> prefs = {...?s.myBooking()?.prefs};
  bool _touched = false; // لحد ما الشماس يغيّر حاجة، الشاشة بتتبع الحجز المتسجل على السيرفر

  void _syncFromSaved() {
    if (_touched) return;
    final b = s.myBooking();
    picked = {...?b?.massIds};
    prefs = {...?b?.prefs};
    services = {...(b?.services ?? s.me!.services)}..removeWhere((x) => !Rules.allowed(s.me!, x));
  }

  @override
  void setState(VoidCallback fn) {
    _touched = true;
    super.setState(fn);
  }

  @override
  Widget build(BuildContext context) {
    _syncFromSaved();
    final month = s.bookingMonth;
    final masses = massesOfMonth(month).where((m) => m.special == null).toList();
    final cap = fridaysIn(month);
    final saved = s.myBooking();
    final changed = saved == null
        ? picked.isNotEmpty
        : (!_same(saved.massIds, picked) || !_same(saved.services, services) || !_samePrefs(saved.prefs, prefs));

    return Scaffold(
      appBar: WineHeader(
        title: 'حجز الخدمة',
        subtitle: s.bookingOpen ? 'حجز شهر ${monthTitle(month)} مفتوح لحد ${ar(s.bookingCloses.day)} ${monthNames[s.bookingCloses.month - 1]}' : 'الحجز مقفول دلوقتي',
        onBell: widget.onBell,
      ),
      body: !s.bookingOpen
          ? _closed()
          : Stack(children: [
              ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 90), children: [
                PaperCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      const Expanded(child: Text('اختار القداسات اللي تقدر تخدم فيها', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                      Text('${ar(picked.length)} قداس', style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 13)),
                    ]),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(value: (picked.length / cap).clamp(0, 1).toDouble(), minHeight: 5, backgroundColor: C.line, color: C.gold),
                    ),
                    const SizedBox(height: 4),
                    Text('هتتوزع بالكتير ${ar(cap)} مرات في الشهر حسب القواعد', style: const TextStyle(color: C.muted, fontSize: 11.5)),
                    const SizedBox(height: 10),
                    const Text('بخدم عمومًا في:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 6),
                    Row(children: [
                      for (final sv in Service.values)
                        if (Rules.allowed(s.me!, sv))
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 6),
                            child: _chip(serviceLabel[sv]!, services.contains(sv), () => setState(() {
                                  if (services.contains(sv)) {
                                    if (services.length > 1) services.remove(sv);
                                  } else {
                                    services.add(sv);
                                  }
                                }), big: true),
                          ),
                    ]),
                  ]),
                ),
                if (saved != null && !changed) ...[const SizedBox(height: 10), _mine(saved)],
                for (final w in _weeks(masses)) ...[const SizedBox(height: 10), _weekCard(w.$1, w.$2)],
              ]),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: FilledButton(
                  onPressed: changed ? _save : null,
                  style: FilledButton.styleFrom(disabledBackgroundColor: const Color(0xFFE9DFC9), elevation: 3, minimumSize: const Size.fromHeight(46)),
                  child: Text(changed
                      ? (saved == null ? 'تأكيد الحجز (${ar(picked.length)})' : 'حفظ التعديل (${ar(picked.length)})')
                      : saved == null
                          ? 'اختار القداسات الأول'
                          : '✓ حجزك متسجل'),
                ),
              ),
            ]),
    );
  }

  bool _same<T>(Set<T> a, Set<T> b) => a.length == b.length && a.containsAll(b);
  bool _samePrefs(Map<String, Service> a, Map<String, Service> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  String _short(Mass m) => '${dayNames[m.date.weekday]} ${ar(m.date.day)}${m.twoMasses ? (m.n == 1 ? ' · الأول' : ' · الثاني') : ''}';

  Widget _chip(String t, bool on, VoidCallback f, {bool big = false}) => GestureDetector(
        onTap: f,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: EdgeInsets.symmetric(horizontal: big ? 14 : 10, vertical: big ? 6 : 3),
          decoration: BoxDecoration(
            color: on ? C.wine : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? C.wine : C.line),
          ),
          child: Text(t, style: TextStyle(color: on ? Colors.white : C.ink, fontWeight: FontWeight.w700, fontSize: big ? 13 : 11.5)),
        ),
      );

  /// حجوزاتي: بعد ما الحجز يتسجل، أشوفه وأشيل منه بسهولة
  Widget _mine(Booking b) {
    final ms = massesOfMonth(b.month).where((m) => b.massIds.contains(m.id)).toList();
    return PaperCard(
      color: const Color(0xFFFFF7EC),
      border: C.gold,
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('⭐ حجوزاتي في ${monthTitle(b.month)} (${ar(ms.length)})', style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 14.5)),
        const SizedBox(height: 4),
        for (final m in ms)
          SizedBox(
            height: 32,
            child: Row(children: [
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: _short(m), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  if (b.prefs[m.id] != null) TextSpan(text: '  · ${serviceLabel[b.prefs[m.id]]}', style: const TextStyle(color: C.gold, fontSize: 12, fontWeight: FontWeight.w700)),
                ])),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'شيل',
                icon: const Icon(Icons.close, size: 18, color: C.muted),
                onPressed: () async {
                  final ok = await confirm(context, 'تشيل الحجز ده؟', _short(m), yes: 'أيوه، شيله');
                  if (!ok) return;
                  setState(() {
                    picked.remove(m.id);
                    prefs.remove(m.id);
                  });
                  _save();
                },
              ),
            ]),
          ),
        const Text('تقدر تزوّد أو تشيل أو تعدّل من الجدول تحت لحد ما الحجز يتقفل.', style: TextStyle(color: C.muted, fontSize: 11.5)),
      ]),
    );
  }

  List<(String, List<Mass>)> _weeks(List<Mass> masses) {
    final out = <(String, List<Mass>)>[];
    for (final m in masses) {
      final ws = weekStart(m.date);
      final from = ws.isBefore(monthStart(s.bookingMonth)) ? monthStart(s.bookingMonth) : ws;
      final to = ws.add(const Duration(days: 6));
      final label = '${ar(from.day)} – ${ar(to.day)} ${monthNames[to.month - 1]}';
      if (out.isEmpty || out.last.$1 != label) out.add((label, []));
      out.last.$2.add(m);
    }
    return out;
  }

  Widget _weekCard(String title, List<Mass> ms) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          color: const Color(0xFFF3E7CF),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          child: Text('أسبوع $title', style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 13)),
        ),
        for (var i = 0; i < ms.length; i++) ...[
          if (i > 0) const Divider(height: 1, thickness: 1, color: Color(0xFFF0E6D2)),
          _row(ms[i]),
        ],
      ]),
    );
  }

  Widget _row(Mass m) {
    final on = picked.contains(m.id);
    final n = s.bookersOf(m.id) - (s.myBooking()?.massIds.contains(m.id) ?? false ? 1 : 0) + (on ? 1 : 0);
    final left = m.openSeats.length - n;
    final dot = left >= 3 ? C.green : left > 0 ? const Color(0xFFC98A1A) : C.muted;
    final opts = [for (final sv in Service.values) if (Rules.allowed(s.me!, sv) && m.openSeats.any((x) => serviceOf(x) == sv)) sv];
    return InkWell(
      onTap: () => setState(() {
        if (on) {
          picked.remove(m.id);
          prefs.remove(m.id);
        } else {
          picked.add(m.id);
        }
      }),
      child: Container(
        color: on ? const Color(0xFFFFF7EC) : null,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: on ? C.wine : Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: on ? C.wine : C.line, width: 2),
              ),
              child: on ? const Icon(Icons.check, color: Colors.white, size: 15) : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${dayNames[m.date.weekday]} ${ar(m.date.day)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                if (m.twoMasses) TextSpan(text: m.n == 1 ? '  القداس الأول' : '  القداس الثاني', style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12)),
              ])),
            ),
            if (on && opts.length > 1)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: GestureDetector(
                  onTap: () => _pickPref(m, opts),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: prefs[m.id] == null ? Colors.white : C.wine,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: prefs[m.id] == null ? C.line : C.wine),
                    ),
                    child: Text(prefs[m.id] == null ? 'أي خدمة ▾' : '${serviceLabel[prefs[m.id]]} ▾',
                        style: TextStyle(color: prefs[m.id] == null ? C.muted : Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            Container(width: 7, height: 7, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
            const SizedBox(width: 5),
            Text(left >= 3 ? 'متاح' : left > 0 ? 'قرب يتملي' : 'محجوز كتير', style: TextStyle(color: dot, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ]),
        ]),
      ),
    );
  }

  Future<void> _pickPref(Mass m, List<Service> opts) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: C.paper,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
            child: Text('عايز تخدم إيه في ${_short(m)}؟', style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 16)),
          ),
          ListTile(title: const Text('أي خدمة (زي ما يتوزع)'), trailing: prefs[m.id] == null ? const Icon(Icons.check, color: C.wine) : null, onTap: () => Navigator.pop(c, 'any')),
          for (final sv in opts)
            ListTile(title: Text(serviceLabel[sv]!), trailing: prefs[m.id] == sv ? const Icon(Icons.check, color: C.wine) : null, onTap: () => Navigator.pop(c, sv.name)),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (v == null) return;
    setState(() => v == 'any' ? prefs.remove(m.id) : prefs[m.id] = Service.values.firstWhere((x) => x.name == v));
  }

  Widget _closed() {
    final t = DateTime.now();
    final open = t.day < 25 ? DateTime(t.year, t.month, 25) : DateTime(t.year, t.month + 1, 25);
    final next = DateTime(open.year, open.month + 1, 1);
    final live = s.liveMonth;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 20), children: [
      PaperCard(
        padding: const EdgeInsets.all(18),
        child: Column(children: [
          const Text('🔒', style: TextStyle(fontSize: 34)),
          const SizedBox(height: 6),
          const Text('الحجز مقفول دلوقتي', style: TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 18)),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFF3E7CF), borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Text('✓ جدول ${monthTitle(live)} نازل', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const Text('شوفه وشوف خدمتك من صفحة «الجدول».', style: TextStyle(color: C.muted, fontSize: 12.5)),
            ]),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(border: Border.all(color: C.line), borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Text('📅 حجز ${monthNames[next.month - 1]} ${ar(next.year)} هيفتح', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              Text('${dayNames[open.weekday]} ${ar(open.day)} ${monthNames[open.month - 1]} إن شاء الله', style: const TextStyle(color: C.wine, fontWeight: FontWeight.w700, fontSize: 14)),
              const Text('وهيوصلك إشعار أول ما يفتح.', style: TextStyle(color: C.muted, fontSize: 12.5)),
            ]),
          ),
        ]),
      ),
    ]);
  }

  void _save() {
    s.saveBooking(picked, services, prefs);
    setState(() {});
    toast(context, picked.isEmpty ? 'اتشال حجزك' : 'تم الحفظ ✓');
  }
}
