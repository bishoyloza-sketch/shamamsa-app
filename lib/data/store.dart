import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import 'live.dart';
import 'names.dart';
import 'rules.dart';
import 'scheduler.dart';

enum AuthStep { phone, code, password, setPassword, register, pending, home }

/// حالة التطبيق كلها. دلوقتي بتشتغل على بيانات تجريبية في الذاكرة (جدول ديسمبر الحقيقي)،
/// ونفس الدوال دي هتتوصل بـ Firebase (Auth + Firestore + FCM) لما مشروع Firebase يبقى جاهز.
class Store extends ChangeNotifier {
  static final Store i = Store._();
  Store._();

  /// live = متوصل بـ Firebase. النسخة التجريبية: ?demo في اللينك أو --dart-define=DEMO=true
  final bool live = !const bool.fromEnvironment('DEMO') && !Uri.base.queryParameters.containsKey('demo');
  bool busy = false;
  void changed() => notifyListeners();
  bool codeVerified = false;

  // التاريخ "النهارده" (ثابت في النسخة التجريبية)
  DateTime get today {
    if (!live) return DateTime(2026, 11, 30);
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  final Map<String, Deacon> deacons = {};
  final Map<String, List<Mass>> months = {}; // الجداول المنشورة
  final Map<String, List<Mass>> drafts = {}; // مسودات التوزيع قبل النشر
  final Map<String, Map<String, Booking>> bookings = {}; // month -> deaconId -> booking
  final List<AppNote> notes = [];
  final Map<String, String> _passwords = {};
  final Map<String, Set<String>> _readBy = {};

  String liveMonth = '2026-12';
  String bookingMonth = '2027-01';
  bool bookingOpen = true;
  DateTime bookingCloses = DateTime(2027, 1, 28);

  // الدخول
  AuthStep step = AuthStep.phone;
  String phone = '';
  String? meId;
  Deacon? get me => meId == null ? null : deacons[meId];
  String? pendingName;
  String? error;

  bool loaded = false;

  /// true = مفيش نت، والبيانات من آخر نسخة محفوظة على الموبايل
  bool openFailed = false; // الفتح وقع بخطأ
  bool offline = false;

  // ---------------- الأسامي (للاقتراح وانت بتكتب) ----------------
  List<String> rosterNames = [];
  Iterable<String> get allNames => {
        for (final d in deacons.values) d.name,
        ...rosterNames,
        for (final ms in months.values)
          for (final m in ms)
            for (final v in m.seats.values)
              if (v != null && v.startsWith('n:') && !_fathers(v)) v.substring(2),
        for (final p in people.values) p.name,
      };

  /// «الآباء» أو «أبونا فلان» في إنجيل القداس: مش اسم شماس
  static bool _fathers(String v) => RegExp('^n:(الآباء|الاباء|أبونا|ابونا|القس|القمص)').hasMatch(v);

  // ---------------- بيانات الشمامسة (للمسئول) ----------------
  final Map<String, Person> people = {}; // الاسم بعد التوحيد -> البيانات

  Deacon? accountOf(String name) {
    final n = normName(name);
    return deacons.values.where((d) => normName(d.name) == n).firstOrNull;
  }

  /// بالاسم، ولو الشماس سجّل باسم مكتوب بطريقة تانية بنعرفه من رقم الموبايل
  Person? personOf(String name) {
    final p = people[normName(name)];
    if (p != null) return p;
    final ph = accountOf(name)?.phone ?? '';
    return ph.isEmpty ? null : people.values.where((x) => x.phone == ph).firstOrNull;
  }

  /// بترجع رسالة لو فيه غلط
  String? savePerson(Person p) {
    final ph = p.phone.trim().isEmpty ? '' : _cleanPhone(p.phone);
    if (ph.isNotEmpty && !RegExp(r'^01[0125][0-9]{8}$').hasMatch(ph)) return 'رقم الموبايل لازم يبقى ١١ رقم ويبدأ بـ 01';
    final old = personOf(p.name);
    final v = Person(name: old?.name ?? p.name.trim(), phone: ph, birthDate: p.birthDate, rank: p.rank.trim(), father: p.father.trim(), address: p.address.trim(), notes: p.notes.trim());
    people[normName(v.name)] = v;
    if (live) Live.i.savePerson(normName(v.name), v.json);
    // سنة الميلاد بتتظبط في حسابه كمان، لأن ترتيب المذبح بيعتمد عليها
    final d = accountOf(p.name), by = int.tryParse(v.birthDate.split('-').first);
    if (d != null && by != null && d.birthYear != by) {
      d.birthYear = by;
      if (live) Live.i.setUser(d.id, {'birthYear': by});
    }
    notifyListeners();
    return null;
  }

  // ---------------- الحضور بالـ GPS ----------------
  double? churchLat, churchLng;
  double churchRadius = 150; // متر
  String? todayNote; // رسالة المسئول لليوم (حدث مهم)
  String? todayNoteDate; // yyyy-mm-dd
  final Map<String, List<String>> synax = {}; // "3-25" -> تذكارات اليوم

  bool _synaxLoaded = false;
  /// السنكسار متخزن جوه البرنامج (assets/seed/synaxarium.json)، ولو المسئول عدّل يوم في السيرفر بيكسب
  Future<List<String>> synaxOf(String key) async {
    if (!_synaxLoaded) {
      _synaxLoaded = true;
      try {
        final js = jsonDecode(await rootBundle.loadString('assets/seed/synaxarium.json')) as Map<String, dynamic>;
        js.forEach((k, v) => synax[k] = (v as List).cast<String>());
      } catch (_) {}
    }
    if (live) {
      final v = await Live.i.loadSynax(key);
      if (v.isNotEmpty) synax[key] = v;
    }
    return synax[key] ?? const [];
  }

  void setTodayNote(String text) {
    final t = DateTime.now();
    todayNote = text.trim();
    todayNoteDate = ymd(DateTime(t.year, t.month, t.day));
    if (live) Live.i.setConfig({'todayNote': todayNote, 'todayNoteDate': todayNoteDate});
    notifyListeners();
  }
  /// massId → (اسم الشماس → وقت الحضور)
  final Map<String, Map<String, DateTime>> attendance = {};
  final Set<String> _attendedLocal = {};

  /// وقت كل قداس (تقريبي): القداس الأول بدري والتاني بعده
  (DateTime, DateTime) massWindow(Mass m) {
    final d = m.date;
    DateTime at(int h, int min) => DateTime(d.year, d.month, d.day, h, min);
    final f = m.feast;
    if (f != null) return f.startsWith('برامون') ? (at(5, 30), at(17, 0)) : (at(0, 0).subtract(const Duration(hours: 7)), at(12, 0));
    final two = m.twoMasses;
    if (two && m.n == 1) return (at(5, 30), at(9, 0));
    if (two && m.n == 2) return (at(8, 0), at(11, 30));
    return (at(6, 0), at(10, 0));
  }

  /// لو الشماس جوه الكنيسة وقت قداس، يتسجل حضوره (مرة واحدة لكل قداس).
  Future<void> checkAttendance() async {
    if (!live || me == null || me!.status != Status.approved || churchLat == null) return;
    final now = DateTime.now();
    // قداس العيد بالليل، فبنبص على بكرة كمان. ولو العيد قداسين بنسجل اللي هو فيه بس.
    final today = [...massesOn(now), ...massesOn(DateTime(now.year, now.month, now.day + 1))].where((m) {
      final w = massWindow(m);
      if (m.feast != null && m.twoMasses && m.n == 2 && !m.seats.values.any((v) => isMe(v))) return false;
      if (m.feast != null && m.twoMasses && m.n == 1 && massesOn(m.date).any((x) => x.n == 2 && x.seats.values.any((v) => isMe(v))) && !m.seats.values.any((v) => isMe(v))) return false;
      return now.isAfter(w.$1) && now.isBefore(w.$2) && !_attendedLocal.contains(m.id);
    }).toList();
    if (today.isEmpty) return;
    final dist = await Live.i.distanceToChurch();
    if (dist == null || dist > churchRadius) return;
    for (final m in today) {
      _attendedLocal.add(m.id);
      await Live.i.recordAttendance(m, meId!, me!.name, dist);
    }
  }

  Future<String?> setChurchHere() async => live ? Live.i.setChurchHere() : 'متاح في النسخة الحقيقية بس';
  Future<void> loadAttendance(String month) async {
    if (live) await Live.i.loadAttendance(month);
  }

  /// المسئول: يحط اسم في خانة أو يشيله (غاب من غير اعتذار)
  void adminSetSeat(Mass m, Seat seat, String? name) {
    final old = m.seats[seat];
    String? v;
    if (name != null && name.trim().isNotEmpty) {
      final n = normName(name);
      final d = deacons.values.where((x) => normName(x.name) == n).firstOrNull;
      v = d?.id ?? 'n:${name.trim()}';
    }
    m.seats[seat] = v;
    if (live) Live.i.setSeat(m, seat, v);
    // الإشعار بيروح بس للشماس اللي خدمته اتغيرت، مش للكل ولا للمسئول
    final where = '${dayTitle(m.date)} · ${m.title} · ${seatLabel[seat]}';
    if (old != null && old != v && !old.startsWith('n:')) _note(old, 'خدمتك اتلغت', where, NoteKind.info, DateTime.now());
    if (v != null && v != old && !v.startsWith('n:')) _note(v, 'اتضافلك خدمة ⭐', where, NoteKind.schedule, DateTime.now());
    notifyListeners();
  }


  Future<void> load() async {
    if (loaded) return;
    if (live) {
      try {
        await Live.init();
        Live.i.start();
      } catch (e) {
        debugPrint('open: $e');
        openFailed = true;
        changed();
      }
      return;
    }
    final js = jsonDecode(await rootBundle.loadString('assets/seed/seed.json')) as Map<String, dynamic>;
    final byName = <String, String>{};
    var k = 0;
    for (final p in js['people'] as List) {
      k++;
      final id = 'd$k';
      final name = p['name'] as String;
      deacons[id] = Deacon(id: id, name: name, phone: '0101111${k.toString().padLeft(4, '0')}', birthYear: p['birthYear'] as int?);
      byName[name] = id;
    }
    // حسابات النسخة التجريبية
    final osama = byName['أسامة يوسف سمعان']!;
    deacons[osama]!.phone = '01012345678';
    deacons['admin'] = Deacon(id: 'admin', name: 'مسئول الشمامسة', phone: '01000000000', birthYear: 1985, role: Role.admin);
    deacons['p1'] = Deacon(id: 'p1', name: 'بيتر عماد نصيف', phone: '01222222201', birthYear: 1999, status: Status.pending, createdAt: DateTime(2026, 11, 29));
    deacons['p2'] = Deacon(
        id: 'p2', name: 'كيرلس مينا عاطف', phone: '01111111111', birthYear: 2012, status: Status.pending,
        familyOf: byName['مينا عاطف عدلى'], services: {Service.read}, createdAt: DateTime(2026, 11, 29));

    final dec = <Mass>[];
    for (final m in js['masses'] as List) {
      final d = DateTime.parse(m['date'] as String);
      final mass = Mass(id: m['id'] as String, date: d, n: m['n'] as int, special: m['special'] as String?);
      final altar = (m['altar'] as List).cast<String>();
      for (var j = 0; j < altar.length && j < 3; j++) {
        mass.seats[[Seat.altar1, Seat.altar2, Seat.altar3][j]] = byName[altar[j]];
      }
      mass.seats[Seat.bakr] = byName[m['bakr']];
      mass.seats[Seat.boulos] = byName[m['boulos']];
      mass.seats[Seat.kath] = byName[m['kath']];
      mass.seats[Seat.praxis] = byName[m['praxis']];
      dec.add(mass);
    }
    dec.sort((a, b) => a.id.compareTo(b.id));
    if (Uri.base.queryParameters.containsKey('slow')) {
      // تجربة: الجدول بيوصل متأخر زي ما بيحصل مع السيرفر
      Future.delayed(const Duration(seconds: 3), () {
        months[liveMonth] = dec;
        notifyListeners();
      });
    } else {
      months[liveMonth] = dec;
    }

    // حجوزات يناير التجريبية: كل شماس حاجز من ٢ لـ ٧ قداسات
    final rnd = Random(7);
    final jan = massesOfMonth(bookingMonth).where((m) => m.special == null).toList();
    final bk = bookings.putIfAbsent(bookingMonth, () => {});
    for (final d in deacons.values) {
      if (d.status != Status.approved || d.isAdmin || d.id == osama) continue;
      if (rnd.nextDouble() < 0.15) continue;
      final n = 2 + rnd.nextInt(6);
      final picks = <String>{};
      while (picks.length < n) {
        picks.add(jan[rnd.nextInt(jan.length)].id);
      }
      bk[d.id] = Booking(deaconId: d.id, month: bookingMonth, massIds: picks, services: {...d.services}, updatedAt: DateTime(2026, 11, 28));
    }

    _note(null, 'الحجز اتفتح', 'حجز شهر يناير ٢٠٢٧ مفتوح دلوقتي. احجز القداسات اللي تقدر تخدم فيها.', NoteKind.info, DateTime(2026, 11, 28, 8));
    _note(null, 'جدول ديسمبر نزل', 'جدول خدمة شهر ديسمبر ٢٠٢٦ موجود في التطبيق.', NoteKind.schedule, DateTime(2026, 11, 29, 8));
    _note(osama, 'بكرة عندك خدمة', 'الثلاثاء ١ ديسمبر · القداس · مذبح', NoteKind.reminder, DateTime(2026, 11, 30, 8));
    loaded = true;
    // لقطات الشاشة في النسخة التجريبية: ?as=01012345678
    final as = Uri.base.queryParameters['as'];
    if (as != null) {
      final d = _byPhone(as);
      if (d != null) {
        meId = d.id;
        phone = as;
        step = d.status == Status.approved ? AuthStep.home : AuthStep.pending;
      }
    }
    if (Uri.base.queryParameters['step'] == 'register') {
      phone = '01099998888';
      step = AuthStep.register;
    }
    notifyListeners();
  }

  // ---------------- الدخول ----------------

  Deacon? _byPhone(String p) {
    for (final d in deacons.values) {
      if (d.phone == p) return d;
    }
    return null;
  }

  String _cleanPhone(String p) {
    var s = p.replaceAll(RegExp(r'[^0-9٠-٩]'), '');
    s = s.split('').map((c) => '٠١٢٣٤٥٦٧٨٩'.contains(c) ? '٠١٢٣٤٥٦٧٨٩'.indexOf(c).toString() : c).join();
    if (s.startsWith('20') && s.length == 12) s = '0${s.substring(2)}';
    if (s.length == 10 && s.startsWith('1')) s = '0$s';
    return s;
  }

  void submitPhone(String p) {
    error = null;
    phone = _cleanPhone(p);
    if (!RegExp(r'^01[0125][0-9]{8}$').hasMatch(phone)) {
      error = 'رقم الموبايل لازم يبقى ١١ رقم ويبدأ بـ 01';
      notifyListeners();
      return;
    }
    if (live) {
      Live.i.submitPhone(phone);
      return;
    }
    final d = _byPhone(phone);
    // أول مرة: رسالة SMS. بعد كده: كلمة السر.
    step = (d != null && _passwords.containsKey(d.id)) ? AuthStep.password : AuthStep.code;
    notifyListeners();
  }

  void forgotPassword() {
    if (live && !Live.useSms) {
      error = 'كلّم مسئول الشمامسة وهو يغيّرلك كلمة السر';
      notifyListeners();
      return;
    }
    if (live) {
      Live.i.sendCode(phone);
      return;
    }
    step = AuthStep.code;
    notifyListeners();
  }

  void submitCode(String code) {
    error = null;
    if (live) {
      Live.i.submitCode(code.trim());
      return;
    }
    // في النسخة التجريبية الكود 123456. في الحقيقي Firebase بيبعت SMS ويتأكد منه.
    if (code != '123456') {
      error = 'الكود غلط. (في النسخة التجريبية الكود 123456)';
      notifyListeners();
      return;
    }
    final d = _byPhone(phone);
    if (d == null) {
      step = AuthStep.register;
    } else {
      meId = d.id;
      step = AuthStep.setPassword;
    }
    notifyListeners();
  }

  void submitPassword(String pw) {
    error = null;
    if (live) {
      Live.i.submitPassword(phone, pw);
      return;
    }
    final d = _byPhone(phone)!;
    if (_passwords[d.id] != pw) {
      error = 'كلمة السر غلط';
      notifyListeners();
      return;
    }
    meId = d.id;
    _enter();
  }

  void setPassword(String pw) {
    error = null;
    if (pw.length < 6) {
      error = 'كلمة السر ٦ حروف أو أرقام على الأقل';
      notifyListeners();
      return;
    }
    if (live) {
      Live.i.setPassword(phone, pw);
      return;
    }
    _passwords[meId!] = pw;
    _enter();
  }

  void enterAfterAuth() {
    if (me == null) return;
    _enter();
  }

  void _enter() {
    final d = me!;
    step = d.status == Status.approved ? AuthStep.home : AuthStep.pending;
    notifyListeners();
  }

  void register({required String name, required int birthYear, required Set<Service> services, required String password, String? familyOf}) {
    if (live) {
      Live.i.register(phone: phone, name: name, birthYear: birthYear, services: services, password: password);
      return;
    }
    final id = 'u${DateTime.now().microsecondsSinceEpoch}';
    deacons[id] = Deacon(
        id: id, name: name.trim(), phone: phone, birthYear: birthYear, services: services,
        status: Status.pending, familyOf: familyOf, createdAt: today);
    _passwords[id] = password;
    meId = id;
    _note('admin', 'طلب تسجيل جديد', '${name.trim()} سجّل ومستني موافقتك.', NoteKind.approval, DateTime.now());
    step = AuthStep.pending;
    notifyListeners();
  }

  /// حساب عائلي: الأب يضيف ابنه أو أخوه على نفس الموبايل.
  Deacon addFamily({required String name, required int birthYear, required Set<Service> services}) {
    if (live) {
      Live.i.addFamily(name, birthYear, services);
      _note('admin', 'طلب تسجيل جديد', '${name.trim()} (حساب عائلي مع ${me!.name}) مستني موافقتك.', NoteKind.approval, DateTime.now());
      return Deacon(id: '', name: name, phone: me!.phone);
    }
    final id = 'u${DateTime.now().microsecondsSinceEpoch}';
    final d = Deacon(id: id, name: name.trim(), phone: me!.phone, birthYear: birthYear, services: services, status: Status.pending, familyOf: meId, createdAt: today);
    deacons[id] = d;
    _note('admin', 'طلب تسجيل جديد', '${d.name} (حساب عائلي مع ${me!.name}) مستني موافقتك.', NoteKind.approval, DateTime.now());
    notifyListeners();
    return d;
  }

  List<Deacon> get family => deacons.values.where((d) => d.familyOf == (me?.familyOf ?? meId) || d.id == (me?.familyOf ?? meId)).toList();

  /// الشماس يعدّل بياناته
  void updateMe({String? name, int? birthYear, String? address, Set<Service>? services}) {
    final d = me!;
    final data = <String, Object?>{};
    if (name != null && name.trim().isNotEmpty) data['name'] = d.name = name.trim();
    if (birthYear != null) data['birthYear'] = d.birthYear = birthYear;
    if (address != null) data['address'] = d.address = address.trim();
    if (services != null && services.isNotEmpty) {
      d.services = services;
      data['services'] = services.map((e) => e.name).toList();
    }
    if (live && data.isNotEmpty) Live.i.setUser(d.id, data);
    notifyListeners();
  }

  /// تغيير رقم الموبايل بيروح طلب للمسئول (لأن الرقم هو اللي بيدخل بيه)
  void requestPhoneChange(String phone) =>
      _note('admin', 'طلب تغيير رقم موبايل', '${me!.name}: الرقم الجديد $phone (القديم ${me!.phone})', NoteKind.approval, DateTime.now());

  void removeFamily(String id) {
    deacons.remove(id);
    if (live) Live.i.deleteUser(id);
    notifyListeners();
  }

  /// إحصائية شهر: (مذبح، قرايات، إنجيل باكر) من الجدول
  (int, int, int) statsOf(String month, [String? id]) {
    var a = 0, r = 0, b = 0;
    for (final m in months[month] ?? const <Mass>[]) {
      for (final e in m.seats.entries) {
        if (e.value == null || e.value != (id ?? meId)) continue;
        if (isAltar(e.key)) {
          a++;
        } else if (e.key == Seat.bakr) {
          b++;
        } else {
          r++;
        }
      }
    }
    return (a, r, b);
  }

  Future<int> myAttendance(String month) async => live ? Live.i.myAttendanceCount(month) : 0;

  void switchTo(String id) {
    meId = id;
    step = deacons[id]!.status == Status.approved ? AuthStep.home : AuthStep.pending;
    notifyListeners();
  }

  void logout() {
    if (live) {
      Live.i.logout();
      return;
    }
    meId = null;
    phone = '';
    step = AuthStep.phone;
    notifyListeners();
  }

  // ---------------- الجدول ----------------

  List<Mass> massesOn(DateTime d) => (months[monthKeyOf(d)] ?? []).where((m) => ymd(m.date) == ymd(d)).toList();

  Mass? massById(String id) {
    for (final l in months.values) {
      for (final m in l) {
        if (m.id == id) return m;
      }
    }
    return null;
  }

  /// الخانة فيها id الشماس، أو "n:الاسم" لشماس لسه ماعملش حساب (زي جدول ديسمبر المستورد)
  String nameOf(String? id) => id == null ? '' : (id.startsWith('n:') ? id.substring(2) : (deacons[id]?.name ?? ''));

  bool isMe(String? v, [String? who]) {
    final id = who ?? meId;
    if (v == null || id == null) return false;
    return v == id || v == 'n:${deacons[id]?.name}';
  }

  /// خدماتي في الجدول المنشور
  List<(Mass, Seat)> myServices([String? id]) {
    final who = id ?? meId;
    final out = <(Mass, Seat)>[];
    for (final l in months.values) {
      for (final m in l) {
        m.seats.forEach((s, v) {
          if (isMe(v, who)) out.add((m, s));
        });
      }
    }
    out.sort((a, b) => a.$1.id.compareTo(b.$1.id));
    return out;
  }

  int? _birthOf(String? v) {
    if (v == null) return null;
    if (!v.startsWith('n:')) return deacons[v]?.birthYear;
    final n = normName(v.substring(2));
    return deacons.values.where((d) => normName(d.name) == n).firstOrNull?.birthYear;
  }

  /// خانات المذبح بالترتيب اللي بتظهر بيه: الأكبر سنًا الأول. لو سن حد مش معروف بنسيب الترتيب زي ما هو.
  List<Seat> altarOrder(Mass m, List<Seat> altars) {
    final filled = altars.where((x) => m.seats[x] != null).toList();
    if (filled.length < 2 || filled.any((x) => _birthOf(m.seats[x]) == null)) return altars;
    filled.sort((a, b) => _birthOf(m.seats[a])!.compareTo(_birthOf(m.seats[b])!));
    return [...filled, ...altars.where((x) => m.seats[x] == null)];
  }

  /// للمسئول قبل ما يحط اسم: خدم إيه قريب، وفيه قاعدة هتتكسر ولا لأ. (نص، تحذير؟)
  List<(String, bool)> historyOf(String name, Mass m, Seat seat) {
    final n = normName(name);
    if (n.split(' ').length < 2 || _fathers('n:$name')) return const [];
    final d = deacons.values.where((x) => normName(x.name) == n).firstOrNull;
    final all = <(Mass, Seat)>[
      for (final l in months.values)
        for (final x in l)
          for (final e in x.seats.entries)
            if (e.value != null && !(x.id == m.id && e.key == seat) && sameName(nameOf(e.value), n)) (x, e.key),
    ]..sort((a, b) => a.$1.id.compareTo(b.$1.id));
    String at((Mass, Seat) x) => '${seatLabel[x.$2]} ${dayTitle(x.$1.date)}';
    bool sameWeek(Mass x, int off) {
      final w = weekStart(m.date);
      return ymd(weekStart(x.date)) == ymd(DateTime(w.year, w.month, w.day + off * 7));
    }

    final out = <(String, bool)>[];
    for (final x in all.where((x) => x.$1.id == m.id)) {
      out.add(('موجود في نفس القداس: ${seatLabel[x.$2]}', true));
    }
    final week = all.where((x) => x.$1.id != m.id && sameWeek(x.$1, 0)).toList();
    for (final x in week) {
      out.add(('خلّي بالك: عليه خدمة نفس الأسبوع: ${at(x)}', true));
    }
    if (isAltar(seat)) {
      for (final x in all.where((x) => isAltar(x.$2) && (sameWeek(x.$1, -1) || sameWeek(x.$1, 1)))) {
        out.add(('مذبح أسبوعين ورا بعض: ${at(x)}', true));
      }
    }
    if (m.date.weekday >= DateTime.friday) {
      final same = all.where((x) => x.$1.monthKey == m.monthKey && x.$1.id != m.id && x.$1.date.weekday >= DateTime.friday && isAltar(x.$2) == isAltar(seat));
      if (same.isNotEmpty) out.add(('خد ${isAltar(seat) ? 'مذبح' : 'قراءة'} قبل كده في جمعة/سبت/أحد الشهر ده: ${same.map(at).join('، ')}', true));
    }
    if (d != null && !Rules.allowed(d, serviceOf(seat))) out.add(('القواعد: مابيخدمش ${serviceLabel[serviceOf(seat)]}', true));
    final before = all.where((x) => x.$1.date.isBefore(m.date)).toList();
    final altar = before.where((x) => isAltar(x.$2)).lastOrNull;
    final read = before.where((x) => !isAltar(x.$2)).lastOrNull;
    out.add((altar == null ? 'آخر مذبح: مفيش في الجداول الموجودة' : 'آخر مذبح: ${dayTitle(altar.$1.date)}', false));
    out.add((read == null ? 'آخر قراية: مفيش في الجداول الموجودة' : 'آخر قراية: ${at(read)}', false));
    out.add(('خدماته في ${monthNames[m.date.month - 1]}: ${ar(all.where((x) => x.$1.monthKey == m.monthKey).length)}', false));
    if (d == null) out.add(('مالوش حساب في البرنامج، فمش هيوصله إشعار', false));
    return out;
  }

  /// اعتذار: المكان بيفضى وبيروح إشعار للكل
  void withdraw(Mass m, Seat seat) {
    m.seats[seat] = null;
    if (live) Live.i.setSeat(m, seat, null);
    if (isExtra(seat)) {
      // مكان زيادة: بيختفي، والمسئول بس اللي يعرف
      _note('admin', 'اعتذار عن ${seatLabel[seat]}', '${me?.name ?? ''} · ${dayTitle(m.date)} · ${m.title}', NoteKind.info, DateTime.now());
    } else {
      _note(null, 'في مكان فاضي ✋', '${dayTitle(m.date)} · ${m.title} · ${seatLabel[seat]} فاضي بعد اعتذار. حد يقدر يخدم؟',
          NoteKind.openSlot, DateTime.now(), massId: m.id, seat: seat);
    }
    notifyListeners();
  }

  bool canClaim(Mass m, Seat seat) {
    final d = me;
    if (d == null || m.seats[seat] != null || !m.openSeats.contains(seat)) return false;
    if (m.seats.values.any((v) => isMe(v))) return false;
    if (m.date.isBefore(today)) return false;
    return Rules.canTake(d, m, seat);
  }

  /// بيرجع رسالة لو ماينفعش (مفيش نت، أو حد سبقه للمكان)
  Future<String?> claim(Mass m, Seat seat) async {
    if (live) {
      final err = await Live.i.claimSeat(m, seat, meId!);
      if (err != null) return err;
    }
    m.seats[seat] = meId;
    for (final n in notes) {
      if (n.massId == m.id && n.seat == seat) n.read = true;
    }
    notifyListeners();
    return null;
  }

  // ---------------- الحجز ----------------

  /// رسالة الواتساب الثابتة، والشهر وآخر ميعاد بيتغيروا لوحدهم
  String bookingMessage(String link) => 'سلام ونعمة 🙏\n'
      'تم فتح حجز خدمة المذبح والقراءات لشهر ${monthTitle(bookingMonth)}.\n'
      'برجاء اختيار القداسات التي يمكنكم الخدمة فيها من خلال الرابط:\n$link\n'
      'آخر موعد للحجز: ${dayTitle(bookingCloses)}.\n'
      'كنيسة الشهيد العظيم مارجرجس بالظاهر';

  Booking? myBooking([String? month]) => bookings[month ?? bookingMonth]?[meId];

  int bookersOf(String massId) => (bookings[bookingMonth] ?? {}).values.where((b) => b.massIds.contains(massId)).length;

  void saveBooking(Set<String> massIds, Set<Service> services, [Map<String, Service> prefs = const {}]) {
    final pf = {for (final e in prefs.entries) if (massIds.contains(e.key)) e.key: e.value};
    if (live) Live.i.saveBooking(meId!, massIds, services, pf);
    final bk = bookings.putIfAbsent(bookingMonth, () => {});
    if (massIds.isEmpty) {
      bk.remove(meId);
    } else {
      bk[meId!] = Booking(deaconId: meId!, month: bookingMonth, massIds: massIds, services: services, prefs: pf, updatedAt: DateTime.now());
    }
    notifyListeners();
  }

  // ---------------- الإشعارات ----------------

  int _seq = 0;
  void _note(String? to, String title, String body, NoteKind kind, DateTime at, {String? massId, Seat? seat}) {
    if (live) {
      Live.i.addNote(to, title, body, kind, massId: massId, seat: seat);
      return;
    }
    notes.insert(0, AppNote(id: 'n${_seq++}', to: to, title: title, body: body, kind: kind, at: at, massId: massId, seat: seat));
  }

  List<AppNote> get myNotes => notes.where((n) => n.to == null || n.to == meId || (n.to == 'admin' && (me?.isAdmin ?? false))).toList();
  int get unread => myNotes.where((n) => !(_readBy[n.id]?.contains(meId) ?? false)).length;
  bool isRead(AppNote n) => _readBy[n.id]?.contains(meId) ?? false;
  void markAllRead() {
    for (final n in myNotes) {
      _readBy.putIfAbsent(n.id, () => {}).add(meId!);
    }
    notifyListeners();
  }

  // ---------------- الأدمن ----------------

  List<Deacon> get pending => deacons.values.where((d) => d.status == Status.pending).toList();

  void approve(Deacon d, {Role role = Role.deacon}) {
    d.status = Status.approved;
    d.role = role;
    if (live) Live.i.setUser(d.id, {'status': 'approved', 'role': role.name});
    _note(d.id, 'تمت الموافقة ✓', 'أهلًا بيك يا ${d.firstTwo}، حسابك اتفعّل وتقدر تحجز دلوقتي.', NoteKind.approval, DateTime.now());
    notifyListeners();
  }

  void reject(Deacon d) {
    d.status = Status.rejected;
    if (live) Live.i.setUser(d.id, {'status': 'rejected'});
    notifyListeners();
  }

  void setBookingOpen(bool v) {
    bookingOpen = v;
    if (live) Live.i.setConfig({'bookingOpen': v});
    _note(null, v ? 'الحجز اتفتح' : 'الحجز اتقفل', v ? 'حجز ${monthTitle(bookingMonth)} مفتوح.' : 'حجز ${monthTitle(bookingMonth)} اتقفل، والجدول هينزل قريب.',
        NoteKind.info, DateTime.now());
    notifyListeners();
  }

  /// يشغّل التوزيع ويعمل مسودة الأدمن يراجعها قبل النشر
  List<Mass> makeDraft() {
    final prev = <String, int>{};
    for (final m in months[liveMonth] ?? <Mass>[]) {
      for (final v in m.seats.values) {
        if (v != null) prev[v] = (prev[v] ?? 0) + 1;
      }
    }
    final res = Scheduler(
      month: bookingMonth,
      masses: massesOfMonth(bookingMonth),
      bookings: bookings[bookingMonth] ?? {},
      deacons: deacons,
      prevAppearances: prev,
    ).run();
    drafts[bookingMonth] = res;
    if (live) Live.i.saveMonth('drafts', bookingMonth, res);
    notifyListeners();
    return res;
  }

  void publishDraft() {
    final d = drafts.remove(bookingMonth);
    if (d == null) return;
    months[bookingMonth] = d;
    if (live) {
      Live.i.saveMonth('months', bookingMonth, d);
      Live.i.deleteDraft(bookingMonth);
    }
    _note(null, 'جدول ${monthTitle(bookingMonth)} نزل', 'شوف خدمتك في جدول ${monthTitle(bookingMonth)}.', NoteKind.schedule, DateTime.now());
    notifyListeners();
  }

  void announce(String title, String body) {
    _note(null, title, body, NoteKind.message, DateTime.now());
    notifyListeners();
  }
}
