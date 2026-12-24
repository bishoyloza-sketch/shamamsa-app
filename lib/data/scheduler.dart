import 'dart:math';

import '../models.dart';
import 'rules.dart';

/// توزيع الشمامسة على قداسات الشهر من الحجوزات.
/// دي نسخة مختصرة من make_schedule.py علشان التطبيق يقدر يعمل مسودة فورًا،
/// والسيرفر بيشغل السكريبت الكامل بنفس القواعد قبل النشر.
class Scheduler {
  final String month;
  final List<Mass> masses;
  final Map<String, Booking> bookings; // deaconId -> booking
  final Map<String, Deacon> deacons;
  final Map<String, int> prevAppearances; // ظهور الشهر اللي فات (اللي ظهر أقل بيتقدم)

  Scheduler({required this.month, required this.masses, required this.bookings, required this.deacons, this.prevAppearances = const {}});

  int get cap => fridaysIn(month);

  List<Mass> run({int tries = 60}) {
    List<Mass>? best;
    var bestScore = -1e9;
    for (var t = 0; t < tries; t++) {
      final res = _once(Random(t));
      final sc = _score(res);
      if (sc > bestScore) {
        bestScore = sc;
        best = res;
      }
    }
    return best!;
  }

  double _score(List<Mass> res) {
    var filled = 0, altarFilled = 0;
    final count = <String, int>{};
    for (final m in res) {
      for (final s in m.openSeats) {
        final id = m.seats[s];
        if (id == null) continue;
        filled++;
        if (isAltar(s)) altarFilled++;
        count[id] = (count[id] ?? 0) + 1;
      }
    }
    // عدالة: نقلل الفرق بين اللي اتحط كتير واللي اتحط قليل
    final placed = count.length;
    final spread = count.isEmpty ? 0 : count.values.reduce(max) - count.values.reduce(min);
    return filled * 10.0 + altarFilled * 2 + placed * 5 - spread * 3;
  }

  List<Mass> _once(Random rnd) {
    final out = masses.map((m) => Mass(id: m.id, date: m.date, n: m.n, special: m.special)).toList();
    final total = <String, int>{};
    final altarWeeks = <String, Set<int>>{};
    final perWeek = <String, Map<int, int>>{};
    final weekendAltar = <String, int>{}, weekendRead = <String, int>{};
    final midAltar = <String, int>{}, midRead = <String, int>{};

    int weekNo(DateTime d) => weekStart(d).difference(DateTime(2020, 1, 4)).inDays ~/ 7;
    bool weekend(DateTime d) => d.weekday >= DateTime.friday;

    final bookersOf = <String, List<String>>{};
    bookings.forEach((id, b) {
      final d = deacons[id];
      if (d == null || d.status != Status.approved) return;
      for (final mid in b.massIds) {
        bookersOf.putIfAbsent(mid, () => []).add(id);
      }
    });

    // القداسات اللي عليها حجز أقل بتتملي الأول
    final order = [...out]..sort((a, b) {
        final c = (bookersOf[a.id]?.length ?? 0).compareTo(bookersOf[b.id]?.length ?? 0);
        return c != 0 ? c : rnd.nextInt(3) - 1;
      });

    bool canServe(String id, Mass m, Service s) {
      final d = deacons[id]!;
      final b = bookings[id]!;
      final wants = b.services.isEmpty ? d.services : b.services;
      if (!wants.contains(s)) return false;
      final p = b.prefs[m.id];
      if (p != null && p != s) return false; // اختار خدمة معينة في القداس ده
      if (!Rules.allowed(d, s)) return false;
      if ((total[id] ?? 0) >= cap) return false;
      final w = weekNo(m.date);
      if ((perWeek[id]?[w] ?? 0) >= 2) return false;
      if (s == Service.altar) {
        final ws = altarWeeks[id] ?? {};
        if (ws.contains(w) || ws.contains(w - 1) || ws.contains(w + 1)) return false; // مذبح مرة في الأسبوع ومش أسبوعين ورا بعض
        if (weekend(m.date) ? (weekendAltar[id] ?? 0) >= 2 : (midAltar[id] ?? 0) >= 3) return false;
      } else {
        if (weekend(m.date) ? (weekendRead[id] ?? 0) >= 2 : (midRead[id] ?? 0) >= 3) return false;
      }
      return true;
    }

    void put(String id, Mass m, Seat seat) {
      m.seats[seat] = id;
      total[id] = (total[id] ?? 0) + 1;
      final w = weekNo(m.date);
      perWeek.putIfAbsent(id, () => {})[w] = (perWeek[id]![w] ?? 0) + 1;
      if (isAltar(seat)) {
        altarWeeks.putIfAbsent(id, () => {}).add(w);
        final mp = weekend(m.date) ? weekendAltar : midAltar;
        mp[id] = (mp[id] ?? 0) + 1;
      } else {
        final mp = weekend(m.date) ? weekendRead : midRead;
        mp[id] = (mp[id] ?? 0) + 1;
      }
    }

    int prio(String id) => (total[id] ?? 0) * 10 + (prevAppearances[id] ?? 0) * 3 + (bookings[id]!.massIds.length > 6 ? 1 : 0);

    for (final m in order) {
      if (m.special != null) continue;
      final seats = m.openSeats;
      final pool = [...(bookersOf[m.id] ?? <String>[])]..shuffle(rnd);
      pool.sort((a, b) => prio(a).compareTo(prio(b)));
      final used = <String>{};

      // المذبح
      for (final seat in seats.where(isAltar)) {
        final c = pool.where((id) => !used.contains(id) && canServe(id, m, Service.altar)).toList();
        if (c.isEmpty) break;
        used.add(c.first);
        put(c.first, m, seat);
      }
      // إنجيل باكر
      if (seats.contains(Seat.bakr)) {
        final c = pool.where((id) => !used.contains(id) && canServe(id, m, Service.bakr)).toList();
        if (c.isNotEmpty) {
          used.add(c.first);
          put(c.first, m, Seat.bakr);
        }
      }
      // القراءات: نختار القراء وبعدين نرتبهم بالسن
      final readSeats = seats.where((s) => s == Seat.boulos || s == Seat.praxis || s == Seat.kath).toList();
      final readers = <String>[];
      for (final id in pool) {
        if (readers.length >= readSeats.length) break;
        if (used.contains(id) || !canServe(id, m, Service.read)) continue;
        readers.add(id);
        used.add(id);
      }
      _placeReaders(m, readSeats, readers, put);
    }
    return out;
  }

  /// الأكبر سنًا البولس، وبعده الإبركسيس، والأصغر الكاثوليكون. الطلبات الخاصة ليها الأولوية.
  void _placeReaders(Mass m, List<Seat> readSeats, List<String> readers, void Function(String, Mass, Seat) put) {
    final free = [...readSeats];
    final rest = <String>[];
    for (final id in readers) {
      final only = Rules.onlySeat(deacons[id]!);
      if (only != null && free.contains(only)) {
        put(id, m, only);
        free.remove(only);
      } else if (only == null) {
        rest.add(id);
      }
    }
    for (final id in [...rest]) {
      if (!Rules.takesBoulos(deacons[id]!) || !free.contains(Seat.boulos)) continue;
      put(id, m, Seat.boulos);
      free.remove(Seat.boulos);
      rest.remove(id);
    }
    rest.sort((a, b) => (deacons[a]!.birthYear ?? 3000).compareTo(deacons[b]!.birthYear ?? 3000));
    const ageOrder = [Seat.boulos, Seat.praxis, Seat.kath];
    // الصغير (١٧ سنة أو أقل) بياخد الكاثوليكون
    for (final id in [...rest]) {
      final by = deacons[id]!.birthYear;
      if (by != null && m.date.year - by <= 17 && free.contains(Seat.kath)) {
        put(id, m, Seat.kath);
        free.remove(Seat.kath);
        rest.remove(id);
      }
    }
    for (final id in rest) {
      final seat = ageOrder.firstWhere(free.contains, orElse: () => Seat.altar1);
      if (seat == Seat.altar1) break;
      put(id, m, seat);
      free.remove(seat);
    }
  }
}
