import 'package:flutter/material.dart';

import '../data/names.dart';
import '../data/coptic.dart';
import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'person.dart';

class ScheduleScreen extends StatefulWidget {
  final VoidCallback onBell;
  const ScheduleScreen({super.key, required this.onBell});
  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

/// ألوان الجدول الهادية (زي البوستر بس أنضف)
class _T {
  static const sheet = Color(0xFFFFFDF8);
  static const head = Color(0xFFFBF3E2);
  static const altar = Color(0xFFF8F0DE);
  static const rule = Color(0xFFF1E7D4);
  static const ruleStrong = Color(0xFFEADCBC);
  static const label = Color(0xFF9A6A52);
  static const special = Color(0xFF3A4A6B);
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  int zoom = 0; // 0 اليوم، 1 الأسبوع، 2 الشهر
  late String month = Store.i.liveMonth;
  late DateTime week = weekStart(_firstDay());
  late DateTime day = _firstDay();
  DateTime? selected;
  PageController? _dayPager;

  Store get s => Store.i;
  List<String> get monthKeys => s.months.keys.toList()..sort();

  DateTime _firstDay() {
    final t = DateTime.now();
    var d = DateTime(t.year, t.month, t.day);
    if (t.hour >= 17) d = d.add(const Duration(days: 1)); // من ٥ بالليل نعرض قداس بكرة
    final days = _allDays();
    if (days.isEmpty) return d;
    return days.firstWhere((x) => !x.isBefore(d), orElse: () => days.last);
  }

  /// كل الأيام اللي فيها قداسات في الجداول المنشورة
  List<DateTime> _allDays() {
    final set = <String, DateTime>{};
    for (final ms in Store.i.months.values) {
      for (final m in ms) {
        set[ymd(m.date)] = DateTime(m.date.year, m.date.month, m.date.day);
      }
    }
    return set.values.toList()..sort();
  }

  @override
  void dispose() {
    _dayPager?.dispose();
    _weekPager?.dispose();
    super.dispose();
  }

  void _openDay(DateTime d) => setState(() {
        day = d;
        zoom = 0;
        _dayPager?.dispose();
        _dayPager = null;
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: WineHeader(title: 'جدول الخدمة', subtitle: monthTitle(month), onBell: widget.onBell),
      body: Stack(children: [
        Positioned.fill(child: [_dayView, _weekView, _monthView][zoom]()),
        Positioned(left: 0, right: 0, bottom: 8, child: Center(child: _zoomBar())),
      ]),
    );
  }

  // ---------------- الزرار الرفيع تحت ----------------
  Widget _zoomBar() {
    const labels = ['اليوم', 'الأسبوع', 'الشهر'];
    return Container(
      width: 232,
      height: 32,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFAF0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.line),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Row(children: [
        for (var i = 0; i < 3; i++)
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                if (i == 1) {
                  week = weekStart(day);
                  _weekPager?.dispose();
                  _weekPager = null;
                }
                zoom = i;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: zoom == i ? C.wine : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                child: Text(labels[i], style: TextStyle(color: zoom == i ? Colors.white : C.muted, fontWeight: FontWeight.w700, fontSize: 12.5)),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _navRow({required String title, String? sub, required VoidCallback? prev, required VoidCallback? next, Widget? trailing}) {
    Widget arrow(IconData i, VoidCallback? f) => IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: f,
          icon: Icon(i, color: f == null ? C.line : C.gold, size: 28),
        );
    return Row(children: [
      arrow(Icons.chevron_right, prev),
      Expanded(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(title, textAlign: TextAlign.center, style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 16)),
          if (sub != null) Text(sub, style: const TextStyle(color: C.muted, fontSize: 11.5)),
        ]),
      ),
      arrow(Icons.chevron_left, next),
      if (trailing != null) trailing,
    ]);
  }

  Widget _myButton() => TextButton(
        style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 8)),
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => Scaffold(appBar: const WineHeader(title: 'خدمتي'), body: StatefulBuilder(builder: (c, set) => _myView())))),
        child: const Text('⭐ خدمتي', style: TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 12.5)),
      );

  // ---------------- اليوم ----------------
  Widget _dayView() {
    final days = _allDays();
    if (days.isEmpty) return const Center(child: Text('الجدول لسه مانزلش', style: TextStyle(color: C.muted)));
    var idx = days.indexWhere((d) => ymd(d) == ymd(day));
    if (idx < 0) idx = 0;
    _dayPager ??= PageController(initialPage: idx, keepPage: false);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
        child: _navRow(
          title: dayTitle(days[idx]),
          prev: idx > 0 ? () => _dayPager!.previousPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut) : null,
          next: idx < days.length - 1 ? () => _dayPager!.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut) : null,
          trailing: _myButton(),
        ),
      ),
      _dayBanner(days[idx]),
      Expanded(
        child: PageView.builder(
          key: const ValueKey('dayPager'),
          controller: _dayPager,
          itemCount: days.length,
          onPageChanged: (i) => setState(() {
            day = days[i];
            month = monthKeyOf(days[i]);
          }),
          itemBuilder: (c, i) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 60),
            child: _Grid(masses: s.massesOn(days[i]), rowH: 40, font: 14.5, labelW: 92, showDay: false, onChange: () => setState(() {})),
          ),
        ),
      ),
    ]);
  }

  /// سطر صغير فوق قداس النهاردة أو بكرة
  Widget _dayBanner(DateTime d) {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final diff = DateTime(d.year, d.month, d.day).difference(today).inDays;
    if (diff != 0 && diff != 1) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 2, 14, 2),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
      decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFE2C98C))),
      child: Text(diff == 0 ? '⛪ ده توزيع قداس النهاردة' : '🌙 ده توزيع وقرايات قداس بكرة',
          textAlign: TextAlign.center, style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 13)),
    );
  }

  static bool _greeted = false;

  @override
  void initState() {
    super.initState();
    if (!_greeted) {
      _greeted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _greet());
    }
  }

  /// رسالة الصبح: بتظهر أول ما البرنامج يفتح وتختفي لوحدها
  Future<void> _greet() async {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final (cy, cm, cd) = coptic(today);
    final first = (s.me?.name ?? '').split(RegExp(r'\s+')).first;
    final hi = n.hour < 12 ? '☀️ صباح الخير' : '🌙 مساء الخير';
    final note = s.todayNoteDate == ymd(today) && (s.todayNote ?? '').isNotEmpty ? s.todayNote : null;
    final syn = await s.synaxOf(synaxKey(today));
    if (!mounted) return;
    var open = true;
    Future.delayed(const Duration(seconds: 8), () {
      if (open && mounted) Navigator.of(context, rootNavigator: true).pop();
    });
    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'close',
      barrierColor: const Color(0x55000000),
      transitionDuration: const Duration(milliseconds: 250),
      transitionBuilder: (c, a, _, child) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(a), child: child)),
      pageBuilder: (c, _, __) => SafeArea(
        child: Align(
          alignment: const Alignment(0, -.35),
          child: GestureDetector(
            onTap: () => Navigator.of(c).pop(),
            child: Material(
              color: Colors.transparent,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 22),
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFFBF1), Color(0xFFF6E6C0)]),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: C.gold, width: 1.5),
                  boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 18, offset: Offset(0, 6))],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Logo(size: 54),
                  const SizedBox(height: 6),
                  Text('$hi${first.isEmpty ? '' : ' يا $first'}', style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 19)),
                  const SizedBox(height: 4),
                  Text('${dayNames[today.weekday]} ${ar(today.day)} ${monthNames[today.month - 1]} ${ar(today.year)}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  Text('${ar(cd)} ${copticMonths[cm - 1]} ${ar(cy)} للشهداء', style: const TextStyle(color: C.muted, fontSize: 13.5)),
                  if (syn.isNotEmpty) ...[
                    const Divider(height: 18, color: Color(0xFFE2C98C)),
                    const Text('✠ تذكار النهاردة', style: TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 13.5)),
                    for (final t in syn.take(3)) Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, height: 1.5)),
                  ],
                  if (note != null) ...[
                    const Divider(height: 18, color: Color(0xFFE2C98C)),
                    Text('📢 $note', textAlign: TextAlign.center, style: const TextStyle(color: C.wineDark, fontWeight: FontWeight.w700, fontSize: 14)),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
    open = false;
  }

  // ---------------- الأسبوع (صفحة واحدة) ----------------
  List<DateTime> _allWeeks() {
    final days = _allDays();
    if (days.isEmpty) return [weekStart(day)];
    final out = <DateTime>[];
    for (var w = weekStart(days.first); !w.isAfter(days.last); w = DateTime(w.year, w.month, w.day + 7)) {
      out.add(w);
    }
    return out;
  }

  PageController? _weekPager;

  Widget _weekView() {
    final weeks = _allWeeks();
    var idx = weeks.indexWhere((w) => ymd(w) == ymd(week));
    if (idx < 0) idx = weeks.indexWhere((w) => w.isAfter(week));
    if (idx < 0) idx = weeks.length - 1;
    week = weeks[idx];
    if (_weekPager == null || !_weekPager!.hasClients && _weekPager!.initialPage != idx) {
      _weekPager?.dispose();
      _weekPager = PageController(initialPage: idx, keepPage: false);
    }
    final fri = week.add(const Duration(days: 6));
    void go(int d) => _weekPager!.animateToPage(idx + d, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
        child: _navRow(
          title: _weekName(week),
          sub: '${ar(week.day)} ${monthNames[week.month - 1]} – ${ar(fri.day)} ${monthNames[fri.month - 1]}',
          prev: idx > 0 ? () => go(-1) : null,
          next: idx < weeks.length - 1 ? () => go(1) : null,
          trailing: _myButton(),
        ),
      ),
      Expanded(
        child: PageView.builder(
          key: const ValueKey('weekPager'),
          controller: _weekPager,
          itemCount: weeks.length,
          onPageChanged: (i) => setState(() {
            week = weeks[i];
            month = monthKeyOf(weeks[i].add(const Duration(days: 6)));
          }),
          itemBuilder: (c, i) => _weekPage(weeks[i]),
        ),
      ),
    ]);
  }

  Widget _weekPage(DateTime ws) {
    final ms = <Mass>[for (var i = 0; i < 7; i++) ...s.massesOn(DateTime(ws.year, ws.month, ws.day + i))];
    final groups = <List<Mass>>[for (var i = 0; i < ms.length; i += 3) ms.sublist(i, i + 3 > ms.length ? ms.length : i + 3)];
    if (groups.isEmpty) return const Center(child: Text('جدول الأسبوع ده لسه مانزلش', style: TextStyle(color: C.muted)));
    return LayoutBuilder(builder: (c, box) {
      // كل الأسبوع لازم يدخل في الشاشة: نحسب ارتفاع السطر من المساحة المتاحة
      const headH = 34.0, gap = 8.0, bottom = 48.0;
      final avail = box.maxHeight - bottom - groups.length * (headH + gap + 2);
      final rows = groups.fold<int>(0, (a, g) => a + _Grid.readingSeats(g, false).length + _Grid.altarSeats(g, false).length);
      final rowH = (avail / rows).clamp(17.0, 30.0);
      final font = (rowH * .55).clamp(10.0, 13.0);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, bottom),
        child: Column(children: [
          for (final g in groups)
            Padding(
              padding: const EdgeInsets.only(bottom: gap),
              child: _Grid(masses: g, slots: 3, rowH: rowH, font: font, labelW: 66, showDay: true, headH: headH, short: true, onOpenDay: _openDay, onChange: () => setState(() {})),
            ),
        ]),
      );
    });
  }

  String _weekName(DateTime ws) {
    final fri = ws.add(const Duration(days: 6));
    const ord = ['الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس'];
    return 'الأسبوع ${ord[(fri.day - 1) ~/ 7]} من ${monthNames[fri.month - 1]}';
  }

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
    return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 60), children: [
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
        onTap: inMonth && !noMass ? () => _openDay(d) : null,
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
  if (Store.i.offline) {
    toast(context, 'محتاج نت علشان الاعتذار يوصل للمسئول والشمامسة');
    return;
  }
  final ok = await confirm(context, 'تأكيد الاعتذار',
      'هتعتذر عن ${seatLabel[seat]} يوم ${dayTitle(m.date)} (${m.title}).\n\nالمكان هيفضى وهيروح إشعار لكل الشمامسة علشان حد ياخده، والمسئول هيعرف.',
      yes: 'أيوه، اعتذر', danger: true);
  if (!ok) return;
  Store.i.withdraw(m, seat);
  done();
  if (context.mounted) toast(context, isExtra(seat) ? 'تم الاعتذار، والمسئول هيعرف' : 'تم الاعتذار، وإشعار المكان الفاضي اتبعت للكل');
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
                final err = await s.claim(mass, seat);
                onChange();
                if (context.mounted) toast(context, err ?? 'ربنا يبارك خدمتك، المكان بقى باسمك');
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


/// جدول على شكل البوستر: عمود العناوين على اليمين وعمود لكل قداس.
class _Grid extends StatelessWidget {
  final List<Mass> masses;
  final int? slots; // عدد الأعمدة الثابت (في الأسبوع ٣)
  final double rowH, font, labelW, headH;
  final bool showDay, short;
  final void Function(DateTime)? onOpenDay;
  final VoidCallback onChange;
  const _Grid({required this.masses, this.slots, required this.rowH, required this.font, required this.labelW, required this.showDay, this.headH = 40, this.short = false, this.onOpenDay, required this.onChange});

  /// إنجيل القداس بيظهر لو مكتوب فيه حد، أو للمسئول في صفحة اليوم علشان يكتبه
  static List<Seat> readingSeats(List<Mass> ms, bool canAdd) =>
      [Seat.bakr, Seat.boulos, Seat.kath, Seat.praxis, if (canAdd || ms.any((m) => m.seats[Seat.injil] != null)) Seat.injil];

  /// أول خانة زيادة فاضية: اللي بيظهر فيها «إضافة خادم»
  static Seat? nextExtra(Mass m) => extraAltars.where((x) => m.seats[x] == null).firstOrNull;

  /// ٣ خدام مذبح، والزيادة بتظهر لو متحط فيها حد، وللمسئول سطر زيادة في صفحة اليوم علشان يضيف براحته
  static List<Seat> altarSeats(List<Mass> ms, bool canAdd) => [
        Seat.altar1,
        Seat.altar2,
        Seat.altar3,
        for (final x in extraAltars)
          if (ms.any((m) => m.seats[x] != null || (canAdd && m.special == null && nextExtra(m) == x))) x,
      ];

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final n = slots ?? masses.length;
    final canAdd = onOpenDay == null && s.me?.isAdmin == true && masses.any((m) => m.special == null);
    final altars = altarSeats(masses, canAdd);
    final readings = readingSeats(masses, canAdd);
    final rows = altars.length + readings.length;
    final cols = [for (var i = 0; i < n; i++) i < masses.length ? masses[i] : null];
    final labelStyle = TextStyle(color: _T.label, fontWeight: FontWeight.w700, fontSize: font * .9);
    Widget label(String t, {Color? color, double? h, Color? bg}) => Container(
          width: labelW,
          height: h ?? rowH,
          color: bg,
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsetsDirectional.only(start: 8, end: 2),
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: labelStyle.copyWith(color: color))),
        );
    Widget column(Mass? m) {
      final cells = <Widget>[];
      // رأس العمود
      cells.add(GestureDetector(
        onTap: m != null && onOpenDay != null ? () => onOpenDay!(m.date) : null,
        child: Container(
          height: headH,
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_T.head, _T.sheet])),
          alignment: Alignment.center,
          child: m == null
              ? null
              : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: showDay ? (m.feast ?? dayNames[m.date.weekday]) : (m.special ?? m.title)),
                      if (showDay && m.twoMasses) TextSpan(text: m.n == 1 ? ' الأول' : ' الثاني', style: TextStyle(color: C.gold, fontSize: font * .8)),
                    ]),
                    maxLines: 1,
                    style: TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: font * 1.1, height: 1.2),
                  )),
                  if (showDay) Text('${ar(m.date.day)} ${monthNames[m.date.month - 1]}', style: TextStyle(color: C.muted, fontSize: font * .82, height: 1.15)),
                ]),
        ),
      ));
      if (m == null) {
        cells.add(Container(height: rowH * rows, color: const Color(0xFFFBF8F1)));
      } else if (m.special != null) {
        cells.add(Container(
          height: rowH * rows,
          color: const Color(0xFFFBF8F1),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(color: _T.special, borderRadius: BorderRadius.circular(8)),
            child: Text(m.special!, textAlign: TextAlign.center, style: TextStyle(color: const Color(0xFFF1DFAE), fontWeight: FontWeight.w800, fontSize: font)),
          ),
        ));
      } else {
        final open = m.openSeats;
        cells.add(Container(
          decoration: const BoxDecoration(color: _T.altar, border: Border(top: BorderSide(color: _T.ruleStrong))),
          child: Column(children: [for (final seat in s.altarOrder(m, altars)) _cell(context, m, seat, open.contains(seat) || m.seats[seat] != null)]),
        ));
        for (var i = 0; i < readings.length; i++) {
          cells.add(Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: i == 0 ? _T.ruleStrong : _T.rule))),
            child: _cell(context, m, readings[i], open.contains(readings[i]) || m.seats[readings[i]] != null),
          ));
        }
      }
      Widget col = Column(children: cells);
      if (m != null && onOpenDay != null) {
        col = GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onOpenDay!(m.date), child: AbsorbPointer(child: col));
      }
      return Expanded(
        child: Container(
          decoration: const BoxDecoration(border: BorderDirectional(start: BorderSide(color: _T.rule))),
          child: col,
        ),
      );
    }

    final labels = Column(children: [
      SizedBox(height: headH, width: labelW),
      Container(
        decoration: const BoxDecoration(color: _T.altar, border: Border(top: BorderSide(color: _T.ruleStrong))),
        child: label('خدام المذبح', color: C.wine, h: rowH * altars.length),
      ),
      for (var i = 0; i < readings.length; i++)
        Container(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: i == 0 ? _T.ruleStrong : _T.rule))),
          child: label(seatLabel[readings[i]]!),
        ),
    ]);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: _T.sheet, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFECDFC3))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [labels, for (final m in cols) column(m)]),
    );
  }

  Widget _cell(BuildContext context, Mass m, Seat seat, bool exists) {
    final s = Store.i;
    if (!exists) {
      if (s.me?.isAdmin == true && onOpenDay == null && m.special == null && (seat == Seat.injil || seat == nextExtra(m))) {
        return InkWell(
          onTap: () => adminSeatSheet(context, m, seat, onChange),
          child: SizedBox(
            height: rowH,
            child: Center(child: Text(seat == Seat.injil ? '＋ اكتب القارئ' : '＋ إضافة خادم', style: TextStyle(color: const Color(0xFFB08A3A), fontSize: font * .82, fontWeight: FontWeight.w700))),
          ),
        );
      }
      // مفيش المكان ده في القداس (زي إنجيل باكر في القداس التاني)
      final hatch = !isAltar(seat);
      final adminEdit = s.me?.isAdmin == true && onOpenDay == null && seat == Seat.kath && m.special == null;
      if (adminEdit) {
        return InkWell(
          onTap: () => adminSeatSheet(context, m, seat, onChange),
          child: Container(
            height: rowH,
            color: const Color(0xFFF7F0E2),
            alignment: Alignment.center,
            child: Text('✎ اكتب القارئ', style: TextStyle(color: const Color(0xFFB08A3A), fontSize: font * .8, fontWeight: FontWeight.w600)),
          ),
        );
      }
      return Container(
        height: rowH,
        decoration: hatch ? const BoxDecoration(color: Color(0xFFF7F0E2)) : null,
        alignment: Alignment.center,
        child: hatch ? Text('—', style: TextStyle(color: const Color(0xFFD6C8AE), fontSize: font)) : null,
      );
    }
    final id = m.seats[seat];
    final future = !m.date.isBefore(s.today);
    final admin = s.me?.isAdmin == true;
    if (id == null) {
      final can = future && s.canClaim(m, seat);
      return InkWell(
        onTap: admin
            ? () => adminSeatSheet(context, m, seat, onChange)
            : can
            ? () async {
                final ok = await confirm(context, 'تاخد المكان ده؟', '${seatLabel[seat]} · ${dayTitle(m.date)} · ${m.title}', yes: 'أيوه، احجزه');
                if (!ok) return;
                final err = await s.claim(m, seat);
                onChange();
                if (context.mounted) toast(context, err ?? 'ربنا يبارك خدمتك، المكان بقى باسمك');
              }
            : null,
        child: SizedBox(
          height: rowH,
          child: Center(
            child: Text(can ? '＋ احجز' : '—',
                style: TextStyle(color: can ? const Color(0xFFB08A3A) : const Color(0xFFD6C8AE), fontSize: font * (can ? .82 : 1), fontWeight: can ? FontWeight.w600 : FontWeight.w400)),
          ),
        ),
      );
    }
    final mine = s.isMe(id);
    final full = s.nameOf(id);
    final shown = short ? full.split(RegExp(r'\s+')).take(2).join(' ') : full;
    return InkWell(
      // ضغطة طويلة: بيانات الشماس (للمسئول)
      onLongPress: admin && seat != Seat.injil ? () => openPerson(context, full) : null,
      onTap: () {
        if (admin) {
          adminSeatSheet(context, m, seat, onChange);
        } else if (mine && future) {
          withdrawFlow(context, m, seat, onChange);
        } else {
          toast(context, '$full · ${seatLabel[seat]}');
        }
      },
      child: Container(
        height: rowH,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Container(
          padding: mine ? const EdgeInsets.symmetric(horizontal: 6) : null,
          decoration: mine ? BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(6)) : null,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(shown,
                maxLines: 1,
                style: TextStyle(fontSize: font, fontWeight: mine ? FontWeight.w800 : FontWeight.w600, color: mine ? C.wine : C.ink, height: 1.2)),
          ),
        ),
      ),
    );
  }
}


/// المسئول: يشيل اسم (غاب من غير اعتذار) أو يحط حد بداله.
Future<void> adminSeatSheet(BuildContext context, Mass m, Seat seat, VoidCallback done) async {
  final s = Store.i;
  final cur = m.seats[seat];
  final ctl = TextEditingController();
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.paper,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(18, 16, 18, 18 + MediaQuery.of(c).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${seatLabel[seat]} · ${dayTitle(m.date)}', style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 17)),
        Text(m.title, style: const TextStyle(color: C.muted)),
        const SizedBox(height: 10),
        Text(cur == null ? 'الخانة فاضية' : 'دلوقتي: ${s.nameOf(cur)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 12),
        NameField(controller: ctl, pool: () => s.allNames, label: seat == Seat.injil ? 'اسم الشماس، أو أبونا، أو الآباء' : 'حط حد بداله (اكتب الاسم)', autofocus: true),
        if (seat == Seat.injil)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(spacing: 8, children: [
              for (final t in ['الآباء', 'أبونا '])
                ActionChip(
                  label: Text(t.trim()),
                  onPressed: () => ctl.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length)),
                ),
            ]),
          ),
        // قبل الحفظ: خدم إيه قريب، علشان محدش يتظلم
        ValueListenableBuilder(
          valueListenable: ctl,
          builder: (_, v, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (text, warn) in s.historyOf(v.text, m, seat))
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text('${warn ? '⚠️' : '•'} $text',
                    style: TextStyle(color: warn ? C.red : C.muted, fontSize: 13, fontWeight: warn ? FontWeight.w700 : FontWeight.w500)),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () {
            // في الخانات الزيادة ينفع اسم واحد («الآباء» أو طفل)
            if (ctl.text.trim().split(RegExp(r'\s+')).length < 2 && !(isExtra(seat) && ctl.text.trim().length > 1)) return;
            s.adminSetSeat(m, seat, ctl.text);
            Navigator.pop(c);
            done();
            toast(context, 'اتحط ${ctl.text.trim()}');
          },
          child: const Text('حفظ البديل'),
        ),
        if (cur != null && seat != Seat.injil)
          TextButton.icon(
            onPressed: () {
              Navigator.pop(c);
              openPerson(context, s.nameOf(cur));
            },
            icon: const Icon(Icons.badge_outlined, size: 18, color: C.wine),
            label: Text('بيانات ${s.nameOf(cur).split(' ').take(2).join(' ')}', style: const TextStyle(color: C.wine, fontWeight: FontWeight.w700)),
          ),
        if (cur != null)
          TextButton(
            onPressed: () {
              s.adminSetSeat(m, seat, null);
              Navigator.pop(c);
              done();
              toast(context, 'الخانة بقت فاضية');
            },
            child: const Text('شيل الاسم (غاب)', style: TextStyle(color: C.red, fontWeight: FontWeight.w700)),
          ),
      ]),
    ),
  );
}
