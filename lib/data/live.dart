import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../firebase_options.dart';
import '../models.dart';
import 'fresh.dart';
import 'store.dart';

/// الربط بـ Firebase: الدخول برسالة SMS أول مرة ثم كلمة السر، والبيانات كلها من Firestore لحظة بلحظة.
///
/// شكل البيانات:
///   users/{id}        الشماس (id = uid لصاحب الموبايل، أو id عشوائي لفرد العيلة)
///   phones/{phone}    {uid, hasPassword} علشان نعرف ندخّله بكلمة سر ولا برسالة
///   months/{YYYY-MM}  {masses: {massId: {date, n, special, seats: {altar1: id أو "n:الاسم"}}}}
///   drafts/{YYYY-MM}  مسودة التوزيع قبل النشر (للمسئول)
///   bookings/{YYYY-MM}_{id}
///   people/{الاسم}    بيانات الشماس اللي بيكتبها المسئول (للمسئول بس)
///   notes/{auto}      الإشعارات جوه التطبيق
///   config/app        {liveMonth, bookingMonth, bookingOpen, bookingCloses}
class Live {
  static final Live i = Live._();
  Live._();

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  Store get s => Store.i;

  final List<StreamSubscription> _subs = [];
  ConfirmationResult? _webConfirm;
  String? _verificationId;
  String? _uid;

  /// البرنامج واقف عند أنهي خطوة وهو بيفتح (بتظهر لو الفتح اتأخر)
  static String stage = '1';

  static Future<void> init() async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    // البيانات بتتحفظ على الموبايل علشان البرنامج يفتح من غير نت، والتعديلات بتتبعت لوحدها لما النت يرجع.
    // بعض الشبكات بتقطع الاتصال المستمر بتاع Firestore، فنستخدم long polling علشان مايعلقش.
    if (kIsWeb) {
      FirebaseFirestore.instance.settings = localDbOff()
          ? const Settings(webExperimentalForceLongPolling: true, persistenceEnabled: false)
          : const Settings(webExperimentalForceLongPolling: true, persistenceEnabled: true, webPersistentTabManager: WebPersistentMultipleTabManager());
    }
  }

  /// رسايل SMS محتاجة خطة Blaze (كارت دفع). لحد ما تتفعّل: التسجيل برقم وكلمة سر، والمسئول بيوافق.
  static const useSms = false;

  static String emailOf(String phone) => '$phone@shamamsa-zaher.app';

  void start() {
    stage = '2';
    // أسامي الكشف للاقتراح في التسجيل (أسامي بس)
    _db.doc('roster/names').get().then((d) {
      s.rosterNames = ((d.data()?['names'] as List?) ?? []).cast<String>();
    }).catchError((_) {});
    _auth.authStateChanges().listen((u) {
      if (u == null) {
        _uid = null;
        _stopData();
        if (s.step == AuthStep.home || s.step == AuthStep.pending) s.step = AuthStep.phone;
        s.loaded = true;
        s.changed();
        return;
      }
      _uid = u.uid;
      _watchMe(u);
    });
  }

  // ---------------- الدخول ----------------

  Future<void> submitPhone(String phone) async {
    s.busy = true;
    s.changed();
    try {
      final d = await _db.doc('phones/$phone').get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 8));
      if (d.exists && d.data()?['hasPassword'] == true) {
        s.step = AuthStep.password;
      } else if (!useSms) {
        s.step = AuthStep.register;
      } else {
        s.busy = false;
        await sendCode(phone);
        return;
      }
    } catch (e) {
      // لو الشبكة بطيئة: نطلب كلمة السر، وفيه زرار «أول مرة؟ سجّل» في نفس الشاشة.
      debugPrint('phones lookup failed: $e');
      s.step = AuthStep.password;
    }
    s.busy = false;
    s.changed();
  }

  Future<void> sendCode(String phone) async {
    final intl = '+2$phone';
    s.busy = true;
    s.changed();
    try {
      if (kIsWeb) {
        _webConfirm = await _auth.signInWithPhoneNumber(intl);
        s.step = AuthStep.code;
      } else {
        final done = Completer<void>();
        await _auth.verifyPhoneNumber(
          phoneNumber: intl,
          verificationCompleted: (cred) async {
            await _auth.signInWithCredential(cred);
            if (!done.isCompleted) done.complete();
          },
          verificationFailed: (e) {
            if (!done.isCompleted) done.completeError(e);
          },
          codeSent: (id, _) {
            _verificationId = id;
            s.step = AuthStep.code;
            if (!done.isCompleted) done.complete();
          },
          codeAutoRetrievalTimeout: (_) {},
        );
        await done.future;
      }
    } catch (e) {
      _err(e);
    }
    s.busy = false;
    s.changed();
  }

  Future<void> submitCode(String code) async {
    s.busy = true;
    s.changed();
    try {
      if (kIsWeb) {
        await _webConfirm!.confirm(code);
      } else {
        await _auth.signInWithCredential(PhoneAuthProvider.credential(verificationId: _verificationId!, smsCode: code));
      }
      s.codeVerified = true;
      // الباقي بيكمل في _watchMe
    } catch (e) {
      _err(e);
    }
    s.busy = false;
    s.changed();
  }

  Future<void> submitPassword(String phone, String pw) async {
    s.busy = true;
    s.changed();
    try {
      await _auth.signInWithEmailAndPassword(email: emailOf(phone), password: pw).timeout(const Duration(seconds: 20));
    } catch (e) {
      if (e is TimeoutException) {
        s.error = 'النت بطيء، جرّب تاني';
      } else {
        _err(e);
      }
    }
    s.busy = false;
    s.changed();
  }

  Future<void> _linkPassword(String phone, String pw) async {
    var u = _auth.currentUser;
    if (u == null) {
      final r = await _auth.createUserWithEmailAndPassword(email: emailOf(phone), password: pw);
      u = r.user!;
      _uid = u.uid;
      await _db.doc('phones/$phone').set({'uid': u.uid, 'hasPassword': true});
      return;
    }
    final cred = EmailAuthProvider.credential(email: emailOf(phone), password: pw);
    if (u.providerData.any((p) => p.providerId == 'password')) {
      await u.updatePassword(pw);
    } else {
      await u.linkWithCredential(cred);
    }
    await _db.doc('phones/$phone').set({'uid': u.uid, 'hasPassword': true});
  }

  Future<void> setPassword(String phone, String pw) async {
    try {
      await _linkPassword(phone, pw);
      s.enterAfterAuth();
    } catch (e) {
      _err(e);
    }
  }

  Future<void> register({required String phone, required String name, required int birthYear, required Set<Service> services, required String password}) async {
    try {
      s.busy = true;
      s.changed();
      await _linkPassword(phone, password);
      await _db.doc('users/$_uid').set({
        'name': name.trim(),
        'phone': phone,
        'birthYear': birthYear,
        'services': services.map((e) => e.name).toList(),
        'role': 'deacon',
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await _addNote(to: 'admin', title: 'طلب تسجيل جديد', body: '${name.trim()} سجّل ومستني موافقتك.', kind: NoteKind.approval);
    } catch (e) {
      _err(e);
    }
  }

  Future<void> logout() => _auth.signOut();

  void _err(Object e) {
    var msg = 'حصلت مشكلة، جرّب تاني';
    if (e is FirebaseAuthException) {
      msg = switch (e.code) {
        'invalid-verification-code' => 'الكود غلط',
        'wrong-password' || 'invalid-credential' || 'invalid-login-credentials' => 'كلمة السر غلط',
        'too-many-requests' => 'محاولات كتير، استنى شوية وجرّب تاني',
        'weak-password' => 'كلمة السر ضعيفة، خليها ٦ حروف أو أرقام على الأقل',
        'invalid-phone-number' => 'رقم الموبايل مش مظبوط',
        'quota-exceeded' => 'رسايل النهارده خلصت، جرّب بكرة أو كلّم المسئول',
        'credential-already-in-use' || 'provider-already-linked' || 'email-already-in-use' => 'الرقم ده عليه حساب قبل كده، ادخل بكلمة السر',
        _ => 'حصلت مشكلة (${e.code})',
      };
    }
    debugPrint('Live error: $e');
    s.error = msg;
    s.busy = false;
    s.changed();
  }

  // ---------------- البيانات ----------------

  StreamSubscription? _meSub;
  Timer? _dbTimer;

  void _watchMe(User u) {
    stage = '3';
    _meSub?.cancel();
    _dbTimer?.cancel();
    // لو مفيش أي رد خالص (لا من المحفوظ ولا من السيرفر) تبقى قاعدة البيانات المحلية معلّقة
    if (kIsWeb && !s.loaded && !localDbOff()) {
      _dbTimer = Timer(const Duration(seconds: 7), () {
        if (!s.loaded && !s.offline) localDbFailed();
      });
    }
    _meSub = _db.doc('users/${u.uid}').snapshots(includeMetadataChanges: true).listen((doc) {
      _dbTimer?.cancel();
      if (!doc.metadata.isFromCache) _setOffline(false);
      if (!doc.exists) {
        if (doc.metadata.isFromCache) {
          // مفيش نت ومفيش نسخة محفوظة: نستنى السيرفر، ومانفتحش شاشة التسجيل بالغلط
          _setOffline(true);
          return;
        }
        // اتأكد بالـ SMS ولسه مالوش بيانات: تسجيل جديد
        s.meId = null;
        s.phone = u.phoneNumber != null ? u.phoneNumber!.replaceFirst('+2', '') : (u.email ?? '').split('@').first;
        s.step = AuthStep.register;
        s.loaded = true;
        s.changed();
        return;
      }
      final me = _deacon(doc.id, doc.data()!);
      s.deacons[me.id] = me;
      s.phone = me.phone;
      // ممكن يكون داخل بصفة حد من العيلة
      if (s.meId == null || s.deacons[s.meId]?.familyOf != me.id) s.meId = me.id;
      final hasPw = u.providerData.any((p) => p.providerId == 'password');
      if (!hasPw) {
        s.step = AuthStep.setPassword;
      } else {
        s.step = me.status == Status.approved ? AuthStep.home : AuthStep.pending;
      }
      if (me.status == Status.approved && _subs.isEmpty) _startData(me);
      s.loaded = true;
      s.changed();
    }, onError: _err);
  }

  Timer? _offTimer;

  /// بنستنى ٣ ثواني قبل ما نقول «مفيش نت»، لأن أول قراءة دايمًا بتيجي من المحفوظ
  void _setOffline(bool v) {
    if (!v) {
      _offTimer?.cancel();
      _offTimer = null;
      if (s.offline) {
        s.offline = false;
        s.changed();
      }
      return;
    }
    if (s.offline || _offTimer != null) return;
    _offTimer = Timer(const Duration(seconds: 3), () {
      _offTimer = null;
      s.offline = true;
      s.changed();
    });
  }

  void _startData(Deacon me) {
    _subs.add(_db.doc('config/app').snapshots(includeMetadataChanges: true).listen((d) {
      _setOffline(d.metadata.isFromCache);
      if (!d.exists && d.metadata.isFromCache) return;
      final c = d.data() ?? {};
      final now = DateTime.now();
      s.liveMonth = c['liveMonth'] as String? ?? monthKeyOf(now);
      s.bookingMonth = c['bookingMonth'] as String? ?? nextMonthKey(monthKeyOf(now));
      s.bookingOpen = c['bookingOpen'] as bool? ?? true;
      s.todayNote = c['todayNote'] as String?;
      s.todayNoteDate = c['todayNoteDate'] as String?;
      final ch = c['church'] as Map<String, dynamic>?;
      s.churchLat = (ch?['lat'] as num?)?.toDouble();
      s.churchLng = (ch?['lng'] as num?)?.toDouble();
      s.churchRadius = (ch?['radius'] as num?)?.toDouble() ?? 150;
      final cl = c['bookingCloses'] as String?;
      s.bookingCloses = cl != null ? DateTime.parse(cl) : DateTime(monthStart(s.bookingMonth).year, monthStart(s.bookingMonth).month - 1, 28);
      _watchBookings();
      s.changed();
    }));
    _subs.add(_db.collection('users').snapshots().listen((q) {
      for (final d in q.docs) {
        s.deacons[d.id] = _deacon(d.id, d.data());
      }
      s.changed();
    }));
    _subs.add(_db.collection('months').snapshots().listen((q) {
      s.months.clear();
      for (final d in q.docs) {
        s.months[d.id] = _masses(d.data());
      }
      s.changed();
    }));
    _subs.add(_db.collection('notes').orderBy('at', descending: true).limit(100).snapshots().listen((q) {
      s.notes
        ..clear()
        ..addAll(q.docs.map(_note));
      s.changed();
    }));
    if (me.isAdmin) {
      _subs.add(_db.collection('people').snapshots().listen((q) {
        s.people
          ..clear()
          ..addAll({for (final d in q.docs) d.id: Person.of(d.data())});
        s.changed();
      }, onError: (Object e) => debugPrint('people: $e')));
      _subs.add(_db.collection('drafts').snapshots().listen((q) {
        s.drafts.clear();
        for (final d in q.docs) {
          s.drafts[d.id] = _masses(d.data());
        }
        s.changed();
      }));
    }
  }

  StreamSubscription? _bkSub;
  String? _bkMonth;
  void _watchBookings() {
    if (_bkMonth == s.bookingMonth) return;
    _bkMonth = s.bookingMonth;
    _bkSub?.cancel();
    _bkSub = _db.collection('bookings').where('month', isEqualTo: s.bookingMonth).snapshots().listen((q) {
      final m = s.bookings.putIfAbsent(s.bookingMonth, () => {})..clear();
      for (final d in q.docs) {
        final x = d.data();
        m[x['deaconId'] as String] = Booking(
          deaconId: x['deaconId'] as String,
          month: x['month'] as String,
          massIds: {...(x['massIds'] as List).cast<String>()},
          services: _services(x['services']),
          prefs: {
            for (final e in ((x['prefs'] as Map?) ?? const {}).entries)
              for (final sv in Service.values.where((v) => v.name == e.value)) e.key as String: sv
          },
          updatedAt: (x['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        );
      }
      s.changed();
    });
  }

  void _stopData() {
    for (final x in _subs) {
      x.cancel();
    }
    _subs.clear();
    _bkSub?.cancel();
    _bkMonth = null;
    _meSub?.cancel();
    _setOffline(false);
    s.deacons.clear();
    s.months.clear();
    s.drafts.clear();
    s.people.clear();
    s.bookings.clear();
    s.notes.clear();
    s.meId = null;
  }

  // ---------------- الكتابة ----------------

  Future<void> saveBooking(String deaconId, Set<String> massIds, Set<Service> services, [Map<String, Service> prefs = const {}]) async {
    final ref = _db.doc('bookings/${s.bookingMonth}_$deaconId');
    if (massIds.isEmpty) {
      await ref.delete();
    } else {
      await ref.set({
        'deaconId': deaconId,
        'by': _uid,
        'month': s.bookingMonth,
        'massIds': massIds.toList()..sort(),
        'services': services.map((e) => e.name).toList(),
        'prefs': {for (final e in prefs.entries) e.key: e.value.name},
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  // ---------------- الحضور بالـ GPS ----------------
  Future<Position?> currentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return null;
      return await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
    } catch (_) {
      return null;
    }
  }

  Future<double?> distanceToChurch() async {
    final p = await currentPosition();
    if (p == null || s.churchLat == null) return null;
    return Geolocator.distanceBetween(p.latitude, p.longitude, s.churchLat!, s.churchLng!);
  }

  Future<void> recordAttendance(Mass m, String uid, String name, double dist) async {
    final ref = _db.doc('attendance/${m.id}_$uid');
    final now = Timestamp.now();
    var known = false;
    try {
      if ((await ref.get().timeout(const Duration(seconds: 8))).exists) return;
      known = true;
    } catch (_) {}
    // من غير نت: بيتسجل بوقت الموبايل ويتبعت لما النت يرجع. ولو كان متسجل قبل كده السيرفر بيرفض التكرار.
    unawaited(ref
        .set({'massId': m.id, 'month': m.monthKey, 'uid': uid, 'name': name, 'dist': dist.round(), 'at': known ? FieldValue.serverTimestamp() : now})
        .catchError((Object e) => debugPrint('attendance: $e')));
  }

  /// المسئول: يحفظ مكان الكنيسة من مكانه دلوقتي
  Future<String?> setChurchHere() async {
    final p = await currentPosition();
    if (p == null) return 'مش قادر أوصل للموقع. افتح الـ GPS واسمح للتطبيق بالموقع.';
    await _db.doc('config/app').set({
      'church': {'lat': p.latitude, 'lng': p.longitude, 'radius': s.churchRadius, 'accuracy': p.accuracy.round()}
    }, SetOptions(merge: true));
    return null;
  }

  Future<void> loadAttendance(String month) async {
    final q = await _db.collection('attendance').where('month', isEqualTo: month).get();
    for (final d in q.docs) {
      final x = d.data();
      final at = (x['at'] as Timestamp?)?.toDate() ?? DateTime.now();
      s.attendance.putIfAbsent(x['massId'] as String, () => {})[x['name'] as String? ?? ''] = at;
    }
    s.changed();
  }

  /// حجز مكان فاضي: بيتأكد من السيرفر إنه لسه فاضي، علشان اتنين ما ياخدوش نفس المكان
  Future<String?> claimSeat(Mass m, Seat seat, String id) async {
    const noNet = 'محتاج نت علشان تاخد المكان، جرّب لما النت يرجع';
    if (s.offline) return noNet;
    final ref = _db.doc('months/${m.monthKey}');
    try {
      final ok = await _db.runTransaction<bool>((t) async {
        final d = await t.get(ref);
        final seats = ((d.data()?['masses'] as Map?)?[m.id] as Map?)?['seats'] as Map?;
        if (seats == null || seats[seat.name] != null) return false;
        t.update(ref, {'masses.${m.id}.seats.${seat.name}': id});
        return true;
      }).timeout(const Duration(seconds: 15));
      return ok ? null : 'حد سبقك للمكان ده';
    } catch (e) {
      debugPrint('claim: $e');
      return noNet;
    }
  }

  Future<void> setSeat(Mass m, Seat seat, String? value) =>
      _db.doc('months/${m.monthKey}').update({'masses.${m.id}.seats.${seat.name}': value});

  Future<void> addFamily(String name, int birthYear, Set<Service> services) async {
    final me = s.deacons[_uid]!;
    final ref = _db.collection('users').doc();
    await ref.set({
      'name': name.trim(),
      'phone': me.phone,
      'birthYear': birthYear,
      'services': services.map((e) => e.name).toList(),
      'role': 'deacon',
      'status': 'pending',
      'familyOf': _uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<List<String>> loadSynax(String key) async {
    try {
      final d = await _db.doc('synaxarium/$key').get().timeout(const Duration(seconds: 4));
      return ((d.data()?['items'] as List?) ?? const []).cast<String>();
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePerson(String key, Map<String, Object?> data) =>
      _db.doc('people/$key').set({...data, 'updatedAt': FieldValue.serverTimestamp()});

  Future<void> deleteUser(String id) => _db.doc('users/$id').delete();

  /// عدد القداسات اللي اتسجل حضوري فيها بالـ GPS في شهر
  Future<int> myAttendanceCount(String month) async {
    try {
      final q = await _db.collection('attendance').where('uid', isEqualTo: _uid).where('month', isEqualTo: month).get();
      return q.docs.length;
    } catch (_) {
      return 0;
    }
  }

  Future<void> setUser(String id, Map<String, Object?> data) => _db.doc('users/$id').update(data);

  Future<void> setConfig(Map<String, Object?> data) => _db.doc('config/app').set(data, SetOptions(merge: true));

  Future<void> saveMonth(String col, String key, List<Mass> masses) => _db.doc('$col/$key').set({'masses': {for (final m in masses) m.id: _massJson(m)}});

  Future<void> deleteDraft(String key) => _db.doc('drafts/$key').delete();

  Future<void> _addNote({String? to, required String title, required String body, required NoteKind kind, String? massId, Seat? seat}) =>
      _db.collection('notes').add({
        'to': to,
        'title': title,
        'body': body,
        'kind': kind.name,
        'at': FieldValue.serverTimestamp(),
        'massId': massId,
        'seat': seat?.name,
      });

  Future<void> addNote(String? to, String title, String body, NoteKind kind, {String? massId, Seat? seat}) =>
      _addNote(to: to, title: title, body: body, kind: kind, massId: massId, seat: seat);

  // ---------------- التحويل ----------------

  static Set<Service> _services(Object? v) =>
      {for (final x in (v as List? ?? const [])) ...Service.values.where((e) => e.name == x)};

  Deacon _deacon(String id, Map<String, dynamic> x) => Deacon(
        id: id,
        name: x['name'] as String? ?? '',
        phone: x['phone'] as String? ?? '',
        birthYear: x['birthYear'] as int?,
        services: _services(x['services']),
        role: Role.values.firstWhere((e) => e.name == x['role'], orElse: () => Role.deacon),
        status: Status.values.firstWhere((e) => e.name == x['status'], orElse: () => Status.pending),
        familyOf: x['familyOf'] as String?,
        address: x['address'] as String?,
        createdAt: (x['createdAt'] as Timestamp?)?.toDate(),
      );

  static Map<String, Object?> _massJson(Mass m) => {
        'date': ymd(m.date),
        'n': m.n,
        'special': m.special,
        'seats': {for (final e in m.seats.entries) e.key.name: e.value},
      };

  static List<Mass> _masses(Map<String, dynamic> data) {
    final out = <Mass>[];
    (data['masses'] as Map<String, dynamic>? ?? {}).forEach((id, v) {
      final x = v as Map<String, dynamic>;
      final seats = (x['seats'] as Map<String, dynamic>? ?? {});
      out.add(Mass(
        id: id,
        date: DateTime.parse(x['date'] as String),
        n: x['n'] as int,
        special: x['special'] as String?,
        seats: {for (final s in Seat.values) s: seats[s.name] as String?},
      ));
    });
    out.sort((a, b) => a.id.compareTo(b.id));
    return out;
  }

  AppNote _note(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final x = d.data();
    return AppNote(
      id: d.id,
      to: x['to'] as String?,
      title: x['title'] as String? ?? '',
      body: x['body'] as String? ?? '',
      kind: NoteKind.values.firstWhere((e) => e.name == x['kind'], orElse: () => NoteKind.info),
      at: (x['at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      massId: x['massId'] as String?,
      seat: Seat.values.where((e) => e.name == x['seat']).firstOrNull,
    );
  }
}
