import '../models.dart';
import 'readings.dart';

/// القواعد الثابتة لكل شماس، منقولة من make_schedule.py و rules.md.
/// بتتطابق بالاسم (أول اسمين بيكفوا).
class Rules {
  static const noAltar = ['عادل شفيق', 'ياسر سمير'];
  static const noBakr = [
    'ثروت رمزي', 'ياسر سمير', 'رأفت عطية', 'رافت عطية', 'ميخائيل يواقيم', 'مايكل يوقيم', 'عادل خيري',
    'بافلي هاني', 'دانيال هاني', 'رأفت ميخائيل', 'رافت ميخائيل', 'وجيه فوزي', 'ناجح لبيب', 'ناجي عبدالله',
    'ناجي عبد', 'يوسف وليم', 'عاطف زكريا', 'عاطف فريد', 'ممدوح هنري', 'رشدي راغب', 'جون باسم',
  ];
  static const shortest = ['ثروت رمزي']; // أقصر قراية في اليوم، مهما كانت
  static const longest = ['عاطف فريد']; // أطول قراية في اليوم، مهما كانت

  static bool _match(Deacon d, List<String> list) => list.any((p) => d.name.startsWith(p));

  static bool allowed(Deacon d, Service s) {
    if (s == Service.altar && _match(d, noAltar)) return false;
    if (s == Service.bakr && _match(d, noBakr)) return false;
    return true;
  }

  static bool takesShortest(Deacon d) => _match(d, shortest);
  static bool takesLongest(Deacon d) => _match(d, longest);

  static bool canTake(Deacon d, Mass m, Seat seat) {
    if (!d.services.contains(serviceOf(seat))) return false;
    if (!allowed(d, serviceOf(seat))) return false;
    if (takesShortest(d) && Readings.isReading(seat) && Readings.longestFirst(m).lastOrNull != seat) return false;
    final by = d.birthYear;
    if (by != null && m.date.year - by <= 17 && (seat == Seat.boulos || seat == Seat.praxis || seat == Seat.bakr)) return false;
    return true;
  }
}
