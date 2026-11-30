import 'package:flutter/material.dart';

import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ScheduleScreen extends StatefulWidget {
  final VoidCallback onBell;
  const ScheduleScreen({super.key, required this.onBell});
  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  int tab = 0; // 0 الأسبوع، 1 الشهر، 2 خدمتي
  late String month = Store.i.liveMonth;
  late DateTime week = weekStart(Store.i.today.add(const Duration(days: 1)));
  DateTime? selected;

  Store get s => Store.i;

  List<String> get monthKeys => s.months.keys.toList()..sort();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: WineHeader(title: 'جدول الخدمة', subtitle: monthTitle(month), onBell: widget.onBell),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: _Segmented(labels: const ['الأسبوع', 'الشهر', 'خدمتي'], value: tab, onChanged: (v) => setState(() => tab = v)),
        ),
        Expanded(child: [_weekView, _monthView, _myView][tab]()),
      ]),
    );
  }

  // ---------------- الأسبوع ----------------
  Widget _weekView() {
    final days = [for (var i = 0; i < 7; i++) DateTime(week.year, week.month, week.day + i)].where((d) => hasMass(d) && s.months.containsKey(monthKeyOf(d))).toList();
    final mine = s.myServices().where((x) => !x.$1.date.isBefore(s.today)).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 24), children: [
      Row(children: [
        _arrow(Icons.chevron_right, () => setState(() => week = week.subtract(const Duration(days: 7)))),
        Expanded(
          child: Column(children: [
            Text(_weekName(week), style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 18)),
            Text('${dayTitle(week)} ← ${dayTitle(week.add(const Duration(days: 6)))}', style: const TextStyle(color: C.muted, fontSize: 12.5)),
          ]),
        ),
        _arrow(Icons.chevron_left, () => setState(() => week = week.add(const Duration(days: 7)))),
      ]),
      const SizedBox(height: 10),
      if (mine.isNotEmpty) _nextService(mine.first),
      if (days.isEmpty) const PaperCard(child: Text('جدول الأسبوع ده لسه مانزلش', style: TextStyle(color: C.muted))),
      for (final d in days) ...[
        SectionTitle('${dayNames[d.weekday]}  ${ar(d.day)} ${monthNames[d.month - 1]}'),
        if (s.massesOn(d).isEmpty)
          const PaperCard(child: Text('الجدول لسه مانزلش', style: TextStyle(color: C.muted)))
        else
          for (final m in s.massesOn(d)) Padding(padding: const EdgeInsets.only(bottom: 10), child: MassCard(mass: m, onChange: () => setState(() {}))),
      ],
    ]);
  }

  String _weekName(DateTime ws) {
    final fri = ws.add(const Duration(days: 6));
    const ord = ['الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس'];
    return 'الأسبوع ${ord[(fri.day - 1) ~/ 7]} من ${monthNames[fri.month - 1]}';
  }

  Widget _nextService((Mass, Seat) x) => Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.gold, width: 1.5)),
        child: Row(children: [
          const Text('⭐', style: TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Text('خدمتك الجاية: ${dayTitle(x.$1.date)} · ${x.$1.title} · ${seatLabel[x.$2]}',
                style: const TextStyle(fontWeight: FontWeight.w700, color: C.wineDark)),
          ),
        ]),
      );

  Widget _arrow(IconData i, VoidCallback f) => Material(
        color: C.card,
        shape: const CircleBorder(side: BorderSide(color: C.line)),
        child: IconButton(onPressed: f, icon: Icon(i, color: C.wine)),
      );

  // ---------------- الشهر ----------------
  Widget _monthView() {
    final start = monthStart(month);
    final gridStart = weekStart(start);
    final myDays = s.myServices().map((x) => ymd(x.$1.date)).toSet();
    final cells = <DateTime>[];
    for (var d = gridStart; d.month == start.month || d.isBefore(start) || cells.length % 7 != 0; d = d.add(const Duration(days: 1))) {
      cells.add(d);
      if (cells.length > 42) break;
    }
    final keys = monthKeys;
    final idx = keys.indexOf(month);
    final sel = selected;
    return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 24), children: [
      Row(children: [
        _arrow(Icons.chevron_right, idx > 0 ? () => setState(() => month = keys[idx - 1]) : () {}),
        Expanded(child: Text(monthTitle(month), textAlign: TextAlign.center, style: const TextStyle(color: C.wine, fontSize: 20, fontWeight: FontWeight.w800))),
        _arrow(Icons.chevron_left, idx < keys.length - 1 ? () => setState(() => month = keys[idx + 1]) : () {}),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        for (final w in [6, 7, 1, 2, 3, 4, 5])
          Expanded(child: Text(dayShort[w]!, textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 12, fontWeight: FontWeight.w700))),
      ]),
      const SizedBox(height: 6),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: .82,
        children: [
          for (final d in cells)
            _dayCell(d, inMonth: d.month == start.month, mine: myDays.contains(ymd(d)), selected: sel != null && ymd(sel) == ymd(d)),
        ],
      ),
      const SizedBox(height: 8),
      const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _Legend(color: C.goldSoft, border: C.gold, text: 'أيام خدمتك'),
        SizedBox(width: 14),
        _Legend(color: Color(0xFFEDE6D8), border: C.line, text: 'مفيش قداس'),
      ]),
      if (sel != null) ...[
        SectionTitle(dayTitle(sel)),
        for (final m in s.massesOn(sel)) Padding(padding: const EdgeInsets.only(bottom: 10), child: MassCard(mass: m, onChange: () => setState(() {}))),
      ],
    ]);
  }

  Widget _dayCell(DateTime d, {required bool inMonth, required bool mine, required bool selected}) {
    final masses = inMonth ? s.massesOn(d) : <Mass>[];
    final noMass = !hasMass(d);
    final special = masses.where((m) => m.special != null).map((m) => m.special!.contains('إعدادي') ? 'إعدادي' : 'ثانوي').firstOrNull;
    final myLabel = mine
        ? s.myServices().where((x) => ymd(x.$1.date) == ymd(d)).map((x) => isAltar(x.$2) ? 'مذبح' : seatLabel[x.$2]!.replaceAll('إنجيل ', '')).first
        : null;
    return Opacity(
      opacity: inMonth ? 1 : .35,
      child: InkWell(
        onTap: inMonth && !noMass ? () => setState(() => selected ? this.selected = null : this.selected = d) : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: noMass ? const Color(0xFFEDE6D8) : (mine ? C.goldSoft : C.card),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? C.wine : (mine ? C.gold : C.line), width: selected || mine ? 2 : 1.2),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(ar(d.day), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: noMass ? C.muted : C.ink)),
            if (myLabel != null)
              Text(myLabel, style: const TextStyle(fontSize: 9.5, color: C.wine, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)
            else if (special != null)
              Text(special, style: const TextStyle(fontSize: 9.5, color: C.muted))
            else if (masses.isNotEmpty)
              Text('•' * masses.length, style: const TextStyle(color: C.gold, fontSize: 12, height: .9)),
          ]),
        ),
      ),
    );
  }

  // ---------------- خدمتي ----------------
  Widget _myView() {
    final all = s.myServices();
    final next = all.where((x) => !x.$1.date.isBefore(s.today)).toList();
    final past = all.where((x) => x.$1.date.isBefore(s.today)).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 24), children: [
      PaperCard(
        child: Row(children: [
          _stat(ar(next.length), 'خدمات جاية'),
          _stat(ar(all.where((x) => isAltar(x.$2)).length), 'مذبح'),
          _stat(ar(all.where((x) => !isAltar(x.$2)).length), 'قراءات'),
        ]),
      ),
      const SectionTitle('خدماتي الجاية', icon: '📅'),
      if (next.isEmpty) const PaperCard(child: Text('مفيش خدمات جاية في الجدول المنشور.', style: TextStyle(color: C.muted))),
      for (final x in next)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PaperCard(
            border: C.gold,
            child: Row(children: [
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(color: C.wine, borderRadius: BorderRadius.circular(10)),
                child: Column(children: [
                  Text(ar(x.$1.date.day), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, height: 1.1)),
                  Text(monthNames[x.$1.date.month - 1], style: const TextStyle(color: C.goldSoft, fontSize: 10.5)),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${dayNames[x.$1.date.weekday]} · ${x.$1.title}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(seatLabel[x.$2]!, style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 16)),
                ]),
              ),
              OutlinedButton(
                onPressed: () => withdrawFlow(context, x.$1, x.$2, () => setState(() {})),
                child: const Text('اعتذار 🙏'),
              ),
            ]),
          ),
        ),
      if (past.isNotEmpty) ...[
        const SectionTitle('خدمت قبل كده', icon: '✓'),
        for (final x in past.reversed)
          ListTile(
            dense: true,
            title: Text('${dayTitle(x.$1.date)} · ${x.$1.title}'),
            trailing: Text(seatLabel[x.$2]!, style: const TextStyle(color: C.muted)),
          ),
      ],
    ]);
  }

  Widget _stat(String n, String l) => Expanded(
        child: Column(children: [
          Text(n, style: const TextStyle(color: C.wine, fontSize: 26, fontWeight: FontWeight.w800)),
          Text(l, style: const TextStyle(color: C.muted, fontSize: 12.5)),
        ]),
      );
}

Future<void> withdrawFlow(BuildContext context, Mass m, Seat seat, VoidCallback done) async {
  final ok = await confirm(context, 'تأكيد الاعتذار',
      'هتعتذر عن ${seatLabel[seat]} يوم ${dayTitle(m.date)} (${m.title}).\n\nالمكان هيفضى وهيروح إشعار لكل الشمامسة علشان حد ياخده، والمسئول هيعرف.',
      yes: 'أيوه، اعتذر', danger: true);
  if (!ok) return;
  Store.i.withdraw(m, seat);
  done();
  if (context.mounted) toast(context, 'تم الاعتذار، وإشعار المكان الفاضي اتبعت للكل');
}

/// كارت القداس: خدام المذبح والقراءات، مع أزرار اعتذار وحجز المكان الفاضي.
class MassCard extends StatelessWidget {
  final Mass mass;
  final VoidCallback onChange;
  const MassCard({super.key, required this.mass, required this.onChange});

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    if (mass.special != null) {
      return PaperCard(
        color: C.cream,
        child: Row(children: [
          Text(mass.title, style: const TextStyle(fontWeight: FontWeight.w800, color: C.wine)),
          const Spacer(),
          Pill(mass.special!),
        ]),
      );
    }
    final seats = mass.openSeats;
    final future = !mass.date.isBefore(s.today);
    return PaperCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(mass.title, style: const TextStyle(fontWeight: FontWeight.w800, color: C.wine, fontSize: 16)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: C.altar.withValues(alpha: .6), borderRadius: BorderRadius.circular(10)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('⛪ خدام المذبح', style: TextStyle(color: C.muted, fontSize: 12)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final seat in seats.where(isAltar)) _NameChip(mass: mass, seat: seat, future: future, onChange: onChange),
            ]),
          ]),
        ),
        const SizedBox(height: 6),
        for (final seat in seats.where((x) => !isAltar(x)))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              SizedBox(width: 92, child: Text(seatLabel[seat]!, style: const TextStyle(color: C.wine, fontWeight: FontWeight.w700, fontSize: 13.5))),
              Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: _NameChip(mass: mass, seat: seat, future: future, onChange: onChange))),
            ]),
          ),
        if (mass.date.weekday == DateTime.friday && mass.n == 1)
          const Text('الكاثوليكون بيتوزع في الكنيسة', style: TextStyle(color: C.muted, fontSize: 11.5)),
      ]),
    );
  }
}

class _NameChip extends StatelessWidget {
  final Mass mass;
  final Seat seat;
  final bool future;
  final VoidCallback onChange;
  const _NameChip({required this.mass, required this.seat, required this.future, required this.onChange});

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final id = mass.seats[seat];
    final mine = s.isMe(id);
    if (id == null) {
      final can = future && s.canClaim(mass, seat);
      return InkWell(
        onTap: can
            ? () async {
                final ok = await confirm(context, 'تاخد المكان ده؟', '${seatLabel[seat]} · ${dayTitle(mass.date)} · ${mass.title}', yes: 'أيوه، احجزه');
                if (!ok) return;
                s.claim(mass, seat);
                onChange();
                if (context.mounted) toast(context, 'ربنا يبارك خدمتك، المكان بقى باسمك');
              }
            : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: can ? C.green : C.line, style: BorderStyle.solid),
            color: can ? const Color(0xFFE8F5E9) : Colors.transparent,
          ),
          child: Text(can ? '＋ فاضي، احجزه' : '— فاضي —', style: TextStyle(color: can ? C.green : C.muted, fontSize: 13, fontWeight: can ? FontWeight.w700 : FontWeight.w400)),
        ),
      );
    }
    return InkWell(
      onTap: mine && future ? () => withdrawFlow(context, mass, seat, onChange) : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: mine ? C.goldSoft : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: mine ? C.gold : C.line, width: mine ? 1.8 : 1),
        ),
        child: Text(mine ? '${s.nameOf(id)} ⭐ أنت' : s.nameOf(id),
            style: TextStyle(fontWeight: mine ? FontWeight.w800 : FontWeight.w600, fontSize: 13.5, color: C.ink)),
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  final List<String> labels;
  final int value;
  final ValueChanged<int> onChanged;
  const _Segmented({required this.labels, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: const Color(0xFFEDE3CF), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => onChanged(i),
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(color: value == i ? C.wine : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                  child: Text(labels[i],
                      textAlign: TextAlign.center,
                      style: TextStyle(color: value == i ? Colors.white : C.muted, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
        ]),
      );
}

class _Legend extends StatelessWidget {
  final Color color, border;
  final String text;
  const _Legend({required this.color, required this.border, required this.text});
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 14, height: 14, decoration: BoxDecoration(color: color, border: Border.all(color: border), borderRadius: BorderRadius.circular(4))),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(fontSize: 12, color: C.muted)),
      ]);
}
