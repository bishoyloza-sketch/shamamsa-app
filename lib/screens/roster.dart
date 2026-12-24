import 'package:flutter/material.dart';

import '../data/names.dart';
import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'person.dart';

/// للمسئول: كشف الشمامسة + حصر الحضور والخدمة بالشهر أو بالسنة
class RosterScreen extends StatefulWidget {
  const RosterScreen({super.key});
  @override
  State<RosterScreen> createState() => _RosterScreenState();
}

class _Stat {
  int scheduled = 0, attendedScheduled = 0, attended = 0, altar = 0, read = 0, bakr = 0;
  final List<(Mass, Seat?, bool)> log = []; // القداس، المكان (لو في الجدول)، حضر؟
  int get pct => scheduled == 0 ? 0 : (attendedScheduled * 100 / scheduled).round();
}

class _RosterScreenState extends State<RosterScreen> {
  Store get s => Store.i;
  late String period = s.liveMonth; // "2026-12" أو "2026" للسنة كلها
  final q = TextEditingController();
  bool loading = false;
  final Set<String> _loaded = {};

  List<String> get monthKeys => (s.months.keys.toList()..sort()).reversed.toList();
  List<String> get years => {for (final k in monthKeys) k.substring(0, 4)}.toList();
  List<String> get periodMonths => period.length == 4 ? monthKeys.where((k) => k.startsWith(period)).toList() : [period];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final need = periodMonths.where((m) => !_loaded.contains(m)).toList();
    if (need.isEmpty) return;
    setState(() => loading = true);
    for (final m in need) {
      try {
        await s.loadAttendance(m);
      } catch (_) {}
      _loaded.add(m);
    }
    if (mounted) setState(() => loading = false);
  }

  Map<String, _Stat> _stats() {
    final out = <String, _Stat>{};
    final today = s.today;
    final byName = {for (final d in s.deacons.values) normName(d.name): d.id};
    for (final mk in periodMonths) {
      for (final m in s.months[mk] ?? const <Mass>[]) {
        if (!m.date.isBefore(today)) continue; // القداسات اللي فاتت بس
        final present = {for (final n in (s.attendance[m.id] ?? const {}).keys) byName[normName(n)]}..remove(null);
        final inMass = <String>{};
        for (final e in m.seats.entries) {
          final id = e.value;
          if (id == null || !s.deacons.containsKey(id)) continue;
          inMass.add(id);
          final st = out.putIfAbsent(id, _Stat.new);
          st.scheduled++;
          if (isAltar(e.key)) {
            st.altar++;
          } else if (e.key == Seat.bakr) {
            st.bakr++;
          } else {
            st.read++;
          }
          final p = present.contains(id);
          if (p) st.attendedScheduled++;
          st.log.add((m, e.key, p));
        }
        for (final id in present) {
          final st = out.putIfAbsent(id!, _Stat.new);
          st.attended++;
          if (!inMass.contains(id)) st.log.add((m, null, true));
        }
      }
    }
    return out;
  }

  String _periodLabel(String p) => p.length == 4 ? 'سنة ${ar(int.parse(p))}' : monthTitle(p);

  @override
  Widget build(BuildContext context) {
    final stats = _stats();
    final text = normName(q.text);
    final list = s.deacons.values.where((d) => d.status == Status.approved && (text.isEmpty || normName(d.name).contains(text))).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final registered = {for (final d in s.deacons.values) normName(d.name)};
    final seen = <String>{};
    final notReg = s.allNames.where((n) => !registered.contains(normName(n)) && seen.add(normName(n)) && (text.isEmpty || normName(n).contains(text))).toList()..sort();
    final periods = [...monthKeys, ...years];
    return Scaffold(
      appBar: const WineHeader(title: 'كشف الشمامسة والحضور'),
      body: Column(children: [
        SizedBox(
          height: 54,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 8, 12, 4), children: [
            for (final p in periods)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChipX(
                  label: _periodLabel(p),
                  on: p == period,
                  onTap: () {
                    setState(() => period = p);
                    _load();
                  },
                ),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
          child: TextField(
            controller: q,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'دوّر على اسم', prefixIcon: Icon(Icons.search), isDense: true),
          ),
        ),
        if (loading) const LinearProgressIndicator(minHeight: 2, color: C.gold),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
          child: Row(children: [
            Expanded(child: Text('${ar(list.length)} شماس مسجل · ${_periodLabel(period)}', style: const TextStyle(color: C.muted, fontSize: 12.5))),
            for (final h in ['حضور', 'مذبح', 'قرايات']) SizedBox(width: 44, child: Text(h, textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 11))),
            const SizedBox(width: 24),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(12, 2, 12, 20), children: [
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
              child: Column(children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: Color(0xFFF0E6D2)),
                  _row(list[i], stats[list[i].id]),
                ],
              ]),
            ),
            if (notReg.isNotEmpty) ...[
              const SizedBox(height: 14),
              ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text('لسه ماسجلوش في البرنامج: دوس على الاسم تكتب بياناته (${ar(notReg.length)})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                children: [
                  for (final n in notReg)
                    ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      title: Text(n, style: const TextStyle(fontSize: 13.5)),
                      trailing: s.personOf(n)?.phone.isNotEmpty == true ? Text(s.personOf(n)!.phone, style: const TextStyle(color: C.muted)) : const Icon(Icons.edit_outlined, size: 18, color: C.gold),
                      onTap: () => openPerson(context, n, () => setState(() {})),
                    ),
                ],
              ),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _row(Deacon d, _Stat? st) {
    final pct = st?.pct ?? 0;
    final c = st == null || st.scheduled == 0 ? C.muted : pct >= 75 ? C.green : pct >= 50 ? const Color(0xFFC98A1A) : C.red;
    return InkWell(
      onTap: () => _open(d, st),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              Text(st == null || st.scheduled == 0 ? 'ماكانش في الجدول' : 'التزام ${ar(pct)}٪ (${ar(st.attendedScheduled)} من ${ar(st.scheduled)})',
                  style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w600)),
            ]),
          ),
          for (final v in [st?.attended ?? 0, st?.altar ?? 0, (st?.read ?? 0) + (st?.bakr ?? 0)])
            SizedBox(
              width: 44,
              child: Text(v == 0 ? '–' : ar(v), textAlign: TextAlign.center, style: TextStyle(color: v == 0 ? C.line : C.wine, fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          const Icon(Icons.chevron_left, color: C.line),
        ]),
      ),
    );
  }

  void _open(Deacon d, _Stat? st) {
    final fam = s.deacons.values.where((x) => x.familyOf == d.id || (d.familyOf != null && x.id == d.familyOf)).toList();
    final log = [...?st?.log]..sort((a, b) => b.$1.date.compareTo(a.$1.date));
    Widget box(String n, String l, Color c) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(10), border: Border.all(color: C.line)),
            child: Column(children: [
              Text(n, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 20)),
              Text(l, style: const TextStyle(color: C.muted, fontSize: 11.5)),
            ]),
          ),
        );
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .75,
        maxChildSize: .95,
        builder: (c, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
          Text(d.name, style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 18)),
          Text('📞 ${d.phone} · مواليد ${ar(d.birthYear ?? '—')}', style: const TextStyle(color: C.muted)),
          if ((d.address ?? '').isNotEmpty) Text('📍 ${d.address}', style: const TextStyle(color: C.muted)),
          Text('بيخدم في: ${d.services.map((x) => serviceLabel[x]).join('، ')}', style: const TextStyle(color: C.muted)),
          if (fam.isNotEmpty) Text('العيلة: ${fam.map((x) => x.name).join('، ')}', style: const TextStyle(color: C.muted)),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () {
                Navigator.pop(c);
                openPerson(context, d.name, () => setState(() {}));
              },
              icon: const Icon(Icons.badge_outlined, size: 18),
              label: const Text('بيانات الشماس'),
            ),
          ),
          Text(_periodLabel(period), style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Row(children: [
            box('${ar(st?.pct ?? 0)}٪', 'التزام', C.green),
            box(ar(st?.attended ?? 0), 'حضر', C.green),
            box(ar(st?.altar ?? 0), 'مذبح', C.wine),
            box(ar((st?.read ?? 0) + (st?.bakr ?? 0)), 'قرايات', C.gold),
          ]),
          const SizedBox(height: 12),
          if (log.isEmpty) const Text('مفيش حاجة في الفترة دي', style: TextStyle(color: C.muted)),
          for (final (m, seat, p) in log)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Text(p ? '✓' : '✗', style: TextStyle(color: p ? C.green : C.red, fontWeight: FontWeight.w800)),
                const SizedBox(width: 8),
                Expanded(child: Text('${dayTitle(m.date)} · ${m.title}', style: const TextStyle(fontSize: 13))),
                Text(seat == null ? 'حضور بس' : seatLabel[seat]!, style: const TextStyle(color: C.muted, fontSize: 12)),
              ]),
            ),
        ]),
      ),
    );
  }
}
