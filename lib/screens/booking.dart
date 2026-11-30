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

  @override
  Widget build(BuildContext context) {
    final month = s.bookingMonth;
    final masses = massesOfMonth(month).where((m) => m.special == null).toList();
    final cap = fridaysIn(month);
    final saved = s.myBooking();
    final changed = saved == null ? picked.isNotEmpty : (!_same(saved.massIds, picked) || !_same(saved.services, services));
    final published = s.months.containsKey(month);

    return Scaffold(
      appBar: WineHeader(
        title: 'حجز الخدمة',
        subtitle: s.bookingOpen ? 'حجز شهر ${monthTitle(month)} مفتوح لحد ${ar(s.bookingCloses.day)} ${monthNames[s.bookingCloses.month - 1]}' : 'الحجز مقفول دلوقتي',
        onBell: widget.onBell,
      ),
      body: !s.bookingOpen && !published
          ? _closed()
          : Stack(children: [
              ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 110), children: [
                PaperCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text('اختار القداسات اللي تقدر تخدم فيها', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                    Text('اخترت ${ar(picked.length)} · هتتوزع بالكتير ${ar(cap)} مرات في الشهر حسب القواعد',
                        style: const TextStyle(color: C.muted, fontSize: 12.5)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (picked.length / cap).clamp(0, 1).toDouble(),
                        minHeight: 7,
                        backgroundColor: C.line,
                        color: C.gold,
                      ),
                    ),
                    if (saved != null && !changed) ...[
                      const SizedBox(height: 10),
                      const Text('✓ حجزك متسجل. تقدر تعدّل أو تشيل أي قداس طول الشهر.', style: TextStyle(color: C.green, fontWeight: FontWeight.w700)),
                    ],
                  ]),
                ),
                const SectionTitle('عايز تخدم في:'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final sv in Service.values)
                    if (Rules.allowed(s.me!, sv))
                      ChoiceChipX(
                        label: '${sv == Service.altar ? '⛪ ' : sv == Service.read ? '📖 ' : '✝ '}${serviceLabel[sv]}',
                        on: services.contains(sv),
                        onTap: () => setState(() => services.contains(sv) ? (services.length > 1 ? services.remove(sv) : null) : services.add(sv)),
                      ),
                ]),
                const SizedBox(height: 6),
                for (final w in _weeks(masses)) ...[
                  SectionTitle(w.$1),
                  for (final m in w.$2) _massTile(m),
                ],
              ]),
              Positioned(
                left: 14,
                right: 14,
                bottom: 14,
                child: FilledButton(
                  onPressed: changed ? _save : null,
                  style: FilledButton.styleFrom(disabledBackgroundColor: C.line, elevation: 4),
                  child: Text(changed ? 'تأكيد الحجز (${ar(picked.length)})' : 'مفيش تغيير'),
                ),
              ),
            ]),
    );
  }

  bool _same<T>(Set<T> a, Set<T> b) => a.length == b.length && a.containsAll(b);

  List<(String, List<Mass>)> _weeks(List<Mass> masses) {
    final out = <(String, List<Mass>)>[];
    for (final m in masses) {
      final ws = weekStart(m.date);
      final label = 'من ${dayTitle(ws.isBefore(monthStart(s.bookingMonth)) ? monthStart(s.bookingMonth) : ws)}';
      if (out.isEmpty || out.last.$1 != label) out.add((label, []));
      out.last.$2.add(m);
    }
    return out;
  }

  Widget _massTile(Mass m) {
    final on = picked.contains(m.id);
    final n = s.bookersOf(m.id) - (s.myBooking()?.massIds.contains(m.id) ?? false ? 1 : 0) + (on ? 1 : 0);
    final seats = m.openSeats.length;
    final left = seats - n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PaperCard(
        border: on ? C.wine : C.line,
        color: on ? const Color(0xFFFFF7EC) : C.card,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: () => setState(() => on ? picked.remove(m.id) : picked.add(m.id)),
        child: Row(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: on ? C.wine : Colors.white,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: on ? C.wine : C.line, width: 2),
            ),
            child: on ? const Icon(Icons.check, color: Colors.white, size: 18) : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${dayNames[m.date.weekday]} ${ar(m.date.day)} ${monthNames[m.date.month - 1]}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
              Text(m.title, style: const TextStyle(color: C.muted, fontSize: 12.5)),
            ]),
          ),
          Text(left >= 3 ? 'أماكن كتير فاضية' : left == 2 ? 'مكانين فاضيين' : left == 1 ? 'مكان واحد فاضي' : 'محجوز كتير',
              style: TextStyle(color: left > 0 ? C.green : C.muted, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  Widget _closed() => const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: Text('الحجز مقفول دلوقتي. هيوصلك إشعار أول ما حجز الشهر الجاي يتفتح.', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, height: 1.7)),
        ),
      );

  void _save() {
    s.saveBooking(picked, services);
    setState(() {});
    toast(context, picked.isEmpty ? 'اتشال حجزك' : 'تم الحجز ✓ هيوصلك إشعار لما الجدول ينزل');
  }
}
