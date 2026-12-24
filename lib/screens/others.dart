import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import '../data/rules.dart';

import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'roster.dart';
import 'schedule.dart';

// ---------------- الإشعارات ----------------
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});
  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  Store get s => Store.i;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => s.markAllRead());
  }

  String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (t.isAfter(DateTime(2026, 12, 1))) return 'دلوقتي';
    if (d.inMinutes.abs() < 60 && t.year == DateTime.now().year) return 'دلوقتي';
    return '${dayNames[t.weekday]} ${ar(t.day)} ${monthNames[t.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final list = s.myNotes;
    return Scaffold(
      appBar: const WineHeader(title: 'الإشعارات', subtitle: 'كل جديد في الخدمة'),
      body: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (c, i) {
          final n = list[i];
          final m = n.massId == null ? null : s.massById(n.massId!);
          final open = m != null && n.seat != null && m.seats[n.seat] == null && s.canClaim(m, n.seat!);
          final icon = const {
            NoteKind.openSlot: '✋',
            NoteKind.reminder: '🕯️',
            NoteKind.schedule: '📅',
            NoteKind.approval: '✅',
            NoteKind.message: '📢',
            NoteKind.info: '🔔',
          }[n.kind]!;
          return PaperCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Text(icon, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Expanded(child: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                Text(_ago(n.at), style: const TextStyle(color: C.muted, fontSize: 11.5)),
              ]),
              const SizedBox(height: 4),
              Text(n.body, style: const TextStyle(height: 1.6)),
              if (open) ...[
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(42), backgroundColor: C.green),
                  onPressed: () {
                    s.claim(m, n.seat!);
                    setState(() {});
                    toast(context, 'المكان بقى باسمك، ربنا يبارك خدمتك');
                  },
                  child: const Text('احجزه دلوقتي'),
                ),
              ] else if (n.kind == NoteKind.openSlot && m != null && m.seats[n.seat] != null)
                const Padding(padding: EdgeInsets.only(top: 6), child: Text('✓ المكان اتملى', style: TextStyle(color: C.green, fontWeight: FontWeight.w700))),
            ]),
          );
        },
      ),
    );
  }
}

const formLink = 'https://docs.google.com/forms/d/e/1FAIpQLSeCx-RMzcGXv-aoshja6W5cInKEJ2CpZkjGorRoAepPVNxjPg/viewform';

// ---------------- حسابي ----------------
class AccountScreen extends StatefulWidget {
  final VoidCallback onBell;
  const AccountScreen({super.key, required this.onBell});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  Store get s => Store.i;
  int? attended;
  bool? gpsOn;
  late final String prev = () {
    final t = DateTime.now();
    final p = DateTime(t.year, t.month - 1, 1);
    return '${p.year}-${p.month.toString().padLeft(2, '0')}';
  }();

  @override
  void initState() {
    super.initState();
    s.myAttendance(prev).then((n) => mounted ? setState(() => attended = n) : null);
    _checkGps();
  }

  Future<void> _checkGps() async {
    try {
      final p = await Geolocator.checkPermission();
      if (mounted) setState(() => gpsOn = p == LocationPermission.always || p == LocationPermission.whileInUse);
    } catch (_) {
      if (mounted) setState(() => gpsOn = false);
    }
  }

  Widget _stat(String n, String label, Color c) => Expanded(
        child: Column(children: [
          Text(n, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 24, height: 1.1)),
          Text(label, style: const TextStyle(color: C.muted, fontSize: 12)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final d = s.me!;
    final fam = s.family.where((x) => x.id != d.id).toList();
    final (altar, read, bakr) = s.statsOf(prev);
    final pm = DateTime.parse('$prev-01');
    return Scaffold(
      appBar: WineHeader(title: 'حسابي', onBell: widget.onBell),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
        PaperCard(
          child: Column(children: [
            const Logo(size: 64),
            const SizedBox(height: 6),
            Text(d.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: C.wine)),
            Text('${d.phone} · مواليد ${ar(d.birthYear ?? '—')}', style: const TextStyle(color: C.muted)),
            if ((d.address ?? '').isNotEmpty) Text('📍 ${d.address}', textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
              if (d.isAdmin) const Pill('مسئول', bg: C.wine, fg: Colors.white) else if (d.isSupervisor) const Pill('مشرف'),
              for (final sv in d.services) Pill(serviceLabel[sv]!, bg: C.cream),
            ]),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(40)),
              onPressed: () => _edit(context),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('عدّل بياناتي'),
            ),
          ]),
        ),
        SectionTitle('خدمتي في شهر ${monthNames[pm.month - 1]}', icon: '📊'),
        PaperCard(
          child: Column(children: [
            Row(children: [
              _stat(attended == null ? '…' : ar(attended!), 'حضرت قداس', C.green),
              _stat(ar(altar), 'مذبح', C.wine),
              _stat(ar(read), 'قرايات', C.gold),
              if (bakr > 0) _stat(ar(bakr), 'إنجيل باكر', C.wineDark),
            ]),
            if (gpsOn == false) ...[
              const SizedBox(height: 10),
              const Text('الحضور بيتسجل لوحده بالـ GPS لما تكون في الكنيسة وقت القداس. الـ GPS مقفول عندك.',
                  textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 12.5)),
              const SizedBox(height: 6),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(40)),
                onPressed: () async {
                  try {
                    await Geolocator.requestPermission();
                  } catch (_) {}
                  _checkGps();
                },
                icon: const Icon(Icons.my_location, size: 18),
                label: const Text('فعّل الـ GPS لتسجيل حضورك'),
              ),
            ] else if (gpsOn == true) ...[
              const SizedBox(height: 8),
              const Text('✓ الـ GPS شغال، وحضورك بيتسجل لوحده', style: TextStyle(color: C.green, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ],
          ]),
        ),
        const SectionTitle('العائلة على نفس الموبايل', icon: '👨‍👦'),
        for (final f in fam)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PaperCard(
              padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
              onTap: f.status == Status.approved ? () => s.switchTo(f.id) : null,
              child: Row(children: [
                Expanded(child: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                f.status == Status.approved ? const Text('ادخل بصفته ←', style: TextStyle(color: C.wine, fontSize: 13)) : const Pill('مستني الموافقة'),
                if (f.familyOf == d.id)
                  IconButton(
                    tooltip: 'شيله',
                    icon: const Icon(Icons.close, size: 18, color: C.muted),
                    onPressed: () async {
                      final ok = await confirm(context, 'تشيل ${f.firstTwo} من العيلة؟', 'حسابه هيتمسح من البرنامج.', yes: 'أيوه، شيله');
                      if (!ok) return;
                      s.removeFamily(f.id);
                      setState(() {});
                    },
                  ),
              ]),
            ),
          ),
        OutlinedButton.icon(onPressed: () => _addFamily(context), icon: const Icon(Icons.person_add_alt), label: const Text('ضيف ابن أو أخ شماس')),
        const SizedBox(height: 20),
        OutlinedButton(onPressed: s.logout, child: const Text('تسجيل الخروج')),
      ]),
    );
  }

  void _edit(BuildContext context) {
    final d = s.me!;
    final name = TextEditingController(text: d.name);
    final year = TextEditingController(text: d.birthYear?.toString() ?? '');
    final addr = TextEditingController(text: d.address ?? '');
    final phone = TextEditingController(text: d.phone);
    final sv = {...d.services};
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(c).viewInsets.bottom + 18),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('عدّل بياناتك', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.wine)),
              const SizedBox(height: 12),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'الاسم بالكامل')),
              const SizedBox(height: 10),
              TextField(controller: phone, keyboardType: TextInputType.phone, inputFormatters: [WesternDigits()], decoration: const InputDecoration(labelText: 'رقم الموبايل')),
              const SizedBox(height: 10),
              TextField(controller: year, keyboardType: TextInputType.number, inputFormatters: [WesternDigits()], decoration: const InputDecoration(labelText: 'سنة الميلاد')),
              const SizedBox(height: 10),
              TextField(controller: addr, decoration: const InputDecoration(labelText: 'العنوان')),
              const SizedBox(height: 12),
              const Text('بخدم في:', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, children: [
                for (final x in Service.values)
                  if (Rules.allowed(d, x))
                    ChoiceChipX(label: serviceLabel[x]!, on: sv.contains(x), onTap: () => set(() => sv.contains(x) ? (sv.length > 1 ? sv.remove(x) : null) : sv.add(x))),
              ]),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  s.updateMe(name: name.text, birthYear: int.tryParse(year.text), address: addr.text, services: sv);
                  final p = phone.text.trim();
                  final phoneChanged = p.isNotEmpty && p != d.phone;
                  if (phoneChanged) s.requestPhoneChange(p);
                  Navigator.pop(c);
                  setState(() {});
                  toast(context, phoneChanged ? 'اتحفظ ✓ وتغيير الرقم راح للمسئول' : 'اتحفظ ✓');
                },
                child: const Text('حفظ'),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  void _addFamily(BuildContext context) {
    final name = TextEditingController(), year = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(c).viewInsets.bottom + 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('إضافة فرد من العيلة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.wine)),
          const Text('هيدخل من نفس الموبايل، وتختار "داخل بصفتك مين".', style: TextStyle(color: C.muted)),
          const SizedBox(height: 12),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'الاسم بالكامل')),
          const SizedBox(height: 10),
          TextField(controller: year, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سنة الميلاد')),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () {
              final y = int.tryParse(year.text);
              if (name.text.trim().split(' ').length < 3 || y == null) return;
              Store.i.addFamily(name: name.text, birthYear: y, services: {Service.altar, Service.read});
              Navigator.pop(c);
              toast(context, 'الطلب راح للمسئول يوافق عليه');
            },
            child: const Text('إرسال للموافقة'),
          ),
        ]),
      ),
    );
  }
}

// ---------------- الإدارة ----------------
class AdminScreen extends StatefulWidget {
  final VoidCallback onBell;
  const AdminScreen({super.key, required this.onBell});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  Store get s => Store.i;
  late final _note = TextEditingController(
      text: s.todayNoteDate == ymd(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day)) ? (s.todayNote ?? '') : '');

  @override
  Widget build(BuildContext context) {
    final month = s.bookingMonth;
    final bk = s.bookings[month] ?? {};
    final draft = s.drafts[month];
    final published = s.months.containsKey(month);
    return Scaffold(
      appBar: WineHeader(title: 'الإدارة', badge: const Pill('مسئول'), subtitle: 'الموافقات والحجز والجدول', onBell: widget.onBell),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: C.wineDark),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RosterScreen())),
          icon: const Icon(Icons.groups_outlined),
          label: const Text('📋 كشف الشمامسة والحضور'),
        ),
        const SizedBox(height: 6),
        PaperCard(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(children: [
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('🔗 لينك الحجز من غير البرنامج', style: TextStyle(fontWeight: FontWeight.w800)),
                Text('للي مش بيستخدم البرنامج. الحجزين بيتجمعوا في نفس الجدول.', style: TextStyle(color: C.muted, fontSize: 12)),
              ]),
            ),
            Column(children: [
              TextButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: s.bookingMessage(formLink)));
                  toast(context, 'اتنسخت الرسالة ✓ الصقها في الواتساب');
                },
                child: const Text('انسخ الرسالة'),
              ),
              TextButton(
                onPressed: () {
                  Clipboard.setData(const ClipboardData(text: formLink));
                  toast(context, 'اتنسخ اللينك ✓ ابعته في الواتساب');
                },
                child: const Text('اللينك بس'),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 6),
        // طلبات التسجيل
        SectionTitle('طلبات التسجيل (${ar(s.pending.length)})', icon: '🙋'),
        if (s.pending.isEmpty) const PaperCard(child: Text('مفيش طلبات جديدة', style: TextStyle(color: C.muted))),
        for (final d in s.pending)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PaperCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(d.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5)),
                Text('${d.phone} · مواليد ${ar(d.birthYear ?? '—')} · ${d.services.map((x) => serviceLabel[x]).join('، ')}',
                    style: const TextStyle(color: C.muted, fontSize: 13)),
                if (d.familyOf != null)
                  Text('حساب عائلي مع ${s.nameOf(d.familyOf)}', style: const TextStyle(color: C.wine, fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(42), backgroundColor: C.green),
                      onPressed: () => setState(() => s.approve(d)),
                      child: const Text('✓ موافقة'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(42)),
                      onPressed: () => setState(() => s.approve(d, role: Role.supervisor)),
                      child: const Text('موافقة كمشرف'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(onPressed: () => setState(() => s.reject(d)), child: const Text('رفض', style: TextStyle(color: C.red))),
                ]),
              ]),
            ),
          ),

        // الحجز
        SectionTitle('حجز ${monthTitle(month)}', icon: '✍️'),
        PaperCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              _stat(ar(bk.length), 'شماس حجز'),
              _stat(ar(bk.values.fold<int>(0, (a, b) => a + b.massIds.length)), 'حجز'),
              _stat(ar(massesOfMonth(month).where((m) => m.special == null).length), 'قداس'),
            ]),
            const Divider(color: C.line),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: C.wine,
              activeTrackColor: C.goldSoft,
              title: const Text('الحجز مفتوح', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('بيتفتح لوحده يوم ٢٠ وبيتقفل يوم ٢٨', style: TextStyle(fontSize: 12)),
              value: s.bookingOpen,
              onChanged: (v) => setState(() => s.setBookingOpen(v)),
            ),
          ]),
        ),

        // رسالة النهاردة في كارت الصبح
        const SectionTitle('حدث النهاردة (بيظهر في كارت الصبح)', icon: '📢'),
        PaperCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: const InputDecoration(hintText: 'مثلًا: عشية النهاردة الساعة ٦ مساءً'),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    s.setTodayNote(_note.text);
                    toast(context, _note.text.trim().isEmpty ? 'اتشالت الرسالة' : 'الرسالة ظهرت للكل ✓');
                  },
                  child: const Text('انشر للنهاردة'),
                ),
              ),
            ]),
          ]),
        ),
        // الحضور بالـ GPS
        const SectionTitle('الحضور بالـ GPS', icon: '📍'),
        PaperCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
                s.churchLat == null
                    ? 'لسه مكان الكنيسة مش متحدد. وانت جوه الكنيسة دوس الزرار ده مرة واحدة.'
                    : 'مكان الكنيسة متحدد ✓ أي شماس فاتح التطبيق جوه الكنيسة وقت القداس بيتسجل حضوره لوحده. التقرير ده ليك إنت بس.',
                style: const TextStyle(height: 1.6)),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () async {
                final err = await s.setChurchHere();
                if (context.mounted) toast(context, err ?? 'اتحفظ مكان الكنيسة ✓');
                setState(() {});
              },
              child: Text(s.churchLat == null ? '📍 أنا في الكنيسة دلوقتي، احفظ المكان' : '📍 حدّث مكان الكنيسة من مكاني'),
            ),
            const SizedBox(height: 6),
            FilledButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AttendanceScreen())),
              child: const Text('تقرير الحضور'),
            ),
          ]),
        ),

        // التوزيع
        const SectionTitle('توزيع الجدول', icon: '📅'),
        if (published)
          PaperCard(
              color: const Color(0xFFE8F5E9),
              border: C.green,
              child: Text('✓ جدول ${monthTitle(month)} منشور وكل الشمامسة شايفينه', style: const TextStyle(color: C.green, fontWeight: FontWeight.w800)))
        else ...[
          FilledButton.icon(
            onPressed: () => setState(() => s.makeDraft()),
            icon: const Icon(Icons.auto_awesome),
            label: Text(draft == null ? 'وزّع الجدول بالقواعد' : 'وزّع تاني'),
          ),
          if (draft != null) ...[
            const SizedBox(height: 10),
            _draftSummary(draft),
            const SizedBox(height: 10),
            for (final m in draft.take(6)) Padding(padding: const EdgeInsets.only(bottom: 8), child: _draftMass(m)),
            Text('… و${ar(draft.length - 6)} قداس كمان', style: const TextStyle(color: C.muted)),
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.green),
              onPressed: () async {
                final ok = await confirm(context, 'نشر الجدول', 'الجدول هيظهر لكل الشمامسة وهيوصلهم إشعار. تقدر تعدّل بعد النشر.', yes: 'انشر');
                if (!ok) return;
                setState(s.publishDraft);
                if (context.mounted) toast(context, 'الجدول اتنشر وإشعار راح للكل');
              },
              child: const Text('انشر الجدول للكل'),
            ),
          ],
        ],

        // رسالة للكل
        const SectionTitle('رسالة لكل الشمامسة', icon: '📢'),
        OutlinedButton.icon(onPressed: () => _announce(context), icon: const Icon(Icons.campaign_outlined), label: const Text('اكتب إعلان')),
        const SizedBox(height: 30),
      ]),
    );
  }

  Widget _stat(String n, String l) => Expanded(
        child: Column(children: [
          Text(n, style: const TextStyle(color: C.wine, fontSize: 24, fontWeight: FontWeight.w800)),
          Text(l, style: const TextStyle(color: C.muted, fontSize: 12)),
        ]),
      );

  Widget _draftSummary(List<Mass> draft) {
    var filled = 0, total = 0;
    final people = <String>{};
    for (final m in draft) {
      for (final seat in m.openSeats) {
        total++;
        final v = m.seats[seat];
        if (v != null) {
          filled++;
          people.add(v);
        }
      }
    }
    return PaperCard(
      color: C.cream,
      child: Row(children: [
        _stat('${ar(filled)}/${ar(total)}', 'مكان اتملى'),
        _stat(ar(people.length), 'شماس اتحط'),
        _stat(ar(total - filled), 'فاضي'),
      ]),
    );
  }

  Widget _draftMass(Mass m) => PaperCard(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${dayTitle(m.date)} · ${m.title}', style: const TextStyle(fontWeight: FontWeight.w800, color: C.wine)),
          if (m.special != null) Text(m.special!, style: const TextStyle(color: C.muted)),
          for (final seat in m.openSeats)
            Text('${seatLabel[seat]}: ${m.seats[seat] == null ? '—' : s.nameOf(m.seats[seat])}', style: const TextStyle(fontSize: 13)),
        ]),
      );

  void _announce(BuildContext context) {
    final t = TextEditingController(), b = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(c).viewInsets.bottom + 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('إعلان لكل الشمامسة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.wine)),
          const SizedBox(height: 12),
          TextField(controller: t, decoration: const InputDecoration(labelText: 'العنوان')),
          const SizedBox(height: 10),
          TextField(controller: b, maxLines: 4, decoration: const InputDecoration(labelText: 'الرسالة')),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () {
              if (t.text.trim().isEmpty) return;
              s.announce(t.text.trim(), b.text.trim());
              Navigator.pop(c);
              toast(context, 'الإعلان اتبعت إشعار لكل الشمامسة');
            },
            child: const Text('ابعت'),
          ),
        ]),
      ),
    );
  }
}

// يستخدم في main
Widget scheduleTab(VoidCallback bell) => ScheduleScreen(onBell: bell);


/// تقرير الحضور بالـ GPS (للمسئول بس)
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});
  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  Store get s => Store.i;
  late String month = s.liveMonth;

  @override
  void initState() {
    super.initState();
    s.loadAttendance(month);
  }

  @override
  Widget build(BuildContext context) {
    final masses = (s.months[month] ?? []).where((m) => !m.date.isAfter(DateTime.now())).toList()..sort((a, b) => b.id.compareTo(a.id));
    return Scaffold(
      appBar: WineHeader(title: 'تقرير الحضور', subtitle: monthTitle(month)),
      body: ListenableBuilder(
        listenable: s,
        builder: (c, _) => ListView(padding: const EdgeInsets.all(14), children: [
          if (masses.isEmpty) const PaperCard(child: Text('لسه مفيش قداسات عدّت في الشهر ده', style: TextStyle(color: C.muted))),
          for (final m in masses) _massCard(m),
        ]),
      ),
    );
  }

  Widget _massCard(Mass m) {
    final present = s.attendance[m.id] ?? {};
    final scheduled = m.seats.values.whereType<String>().map(s.nameOf).toList();
    final presentNorm = present.keys.map((e) => e.trim()).toSet();
    final absent = scheduled.where((n) => !presentNorm.contains(n.trim())).toList();
    String t(DateTime d) => '${ar(d.hour)}:${ar(d.minute.toString().padLeft(2, '0'))}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PaperCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${dayTitle(m.date)} · ${m.title}', style: const TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 15.5)),
          const SizedBox(height: 6),
          Text('حضروا (${ar(present.length)})', style: const TextStyle(color: C.green, fontWeight: FontWeight.w800)),
          if (present.isEmpty) const Text('—', style: TextStyle(color: C.muted)),
          for (final e in present.entries) Text('✓ ${e.key}  ·  ${t(e.value)}', style: const TextStyle(height: 1.6)),
          if (absent.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('في الجدول وماتسجلش حضورهم (${ar(absent.length)})', style: const TextStyle(color: C.red, fontWeight: FontWeight.w800)),
            for (final n in absent) Text('✗ $n', style: const TextStyle(height: 1.6)),
          ],
        ]),
      ),
    );
  }
}
