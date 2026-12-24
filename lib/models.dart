// نماذج البيانات الأساسية للتطبيق.

enum Service { altar, bakr, read }

const serviceLabel = {
  Service.altar: 'مذبح',
  Service.bakr: 'إنجيل باكر',
  Service.read: 'القراءات',
};

enum Role { deacon, supervisor, admin }

enum Status { pending, approved, rejected }

/// خانات القداس بالترتيب اللي بتظهر بيه في الجدول.
/// altar4 = خادم مذبح رابع اختياري، المسئول بس اللي بيضيفه.
enum Seat { altar1, altar2, altar3, altar4, bakr, boulos, kath, praxis }

const seatLabel = {
  Seat.altar1: 'مذبح',
  Seat.altar2: 'مذبح',
  Seat.altar3: 'مذبح',
  Seat.altar4: 'مذبح',
  Seat.bakr: 'إنجيل باكر',
  Seat.boulos: 'البولس',
  Seat.kath: 'الكاثوليكون',
  Seat.praxis: 'الإبركسيس',
};

bool isAltar(Seat s) => s == Seat.altar1 || s == Seat.altar2 || s == Seat.altar3 || s == Seat.altar4;

Service serviceOf(Seat s) =>
    isAltar(s) ? Service.altar : (s == Seat.bakr ? Service.bakr : Service.read);

class Deacon {
  final String id;
  String name;
  String phone;
  int? birthYear;
  Set<Service> services;
  Role role;
  Status status;
  String? familyOf; // حساب الأب أو ولي الأمر لو ده حساب عائلي
  String? address;
  DateTime createdAt;

  Deacon({
    required this.id,
    required this.name,
    required this.phone,
    this.birthYear,
    Set<Service>? services,
    this.role = Role.deacon,
    this.status = Status.approved,
    this.familyOf,
    this.address,
    DateTime? createdAt,
  })  : services = services ?? {Service.altar, Service.bakr, Service.read},
        createdAt = createdAt ?? DateTime(2026, 10, 1);

  bool get isAdmin => role == Role.admin;
  bool get isSupervisor => role != Role.deacon;
  String get firstTwo => name.split(' ').take(2).join(' ');
}

class Mass {
  final String id; // 2026-12-06_1
  final DateTime date;
  final int n; // 1 أو 2
  String? special; // "خدمة إعدادي بنين"
  final Map<Seat, String?> seats; // deaconId أو null

  Mass({required this.id, required this.date, required this.n, this.special, Map<Seat, String?>? seats})
      : seats = seats ?? {for (final s in Seat.values) s: null};

  String get monthKey => monthKeyOf(date);

  /// القداس التاني مافيهوش إنجيل باكر، والقداس الأول يوم الجمعة الكاثوليكون بيتساب للكنيسة.
  List<Seat> get openSeats => Seat.values.where((s) {
        if (special != null) return false;
        if (s == Seat.altar4) return seats[s] != null; // بيظهر بس لو المسئول حط حد فيه
        if (s == Seat.bakr && n == 2) return false;
        if (s == Seat.kath && date.weekday == DateTime.friday && n == 1) return false;
        return true;
      }).toList();

  bool get twoMasses => hasTwoMasses(date);
  String get title => twoMasses ? (n == 1 ? 'القداس الأول' : 'القداس الثاني') : 'القداس';
}

class Booking {
  final String deaconId;
  final String month;
  Set<String> massIds;
  Set<Service> services;
  Map<String, Service> prefs; // تفضيل لقداس معين: massId -> الخدمة
  DateTime updatedAt;
  Booking({required this.deaconId, required this.month, required this.massIds, required this.services, required this.updatedAt, Map<String, Service>? prefs})
      : prefs = prefs ?? {};
}

enum NoteKind { info, reminder, openSlot, schedule, approval, message }

class AppNote {
  final String id;
  final String? to; // null = الكل
  final String title;
  final String body;
  final NoteKind kind;
  final DateTime at;
  final String? massId;
  final Seat? seat;
  bool read = false;
  AppNote({required this.id, this.to, required this.title, required this.body, required this.kind, required this.at, this.massId, this.seat});
}

// ---------- تواريخ ----------

String monthKeyOf(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

DateTime monthStart(String key) {
  final p = key.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), 1);
}

String nextMonthKey(String key) {
  final s = monthStart(key);
  return monthKeyOf(DateTime(s.year, s.month + 1, 1));
}

bool hasTwoMasses(DateTime d) => d.weekday == DateTime.friday || d.weekday == DateTime.sunday;
bool hasMass(DateTime d) => d.weekday != DateTime.monday;

/// كل قداسات الشهر بالترتيب، مع خدمة إعدادي (الجمعة التانية) وثانوي (الجمعة التالتة) في القداس التاني.
List<Mass> massesOfMonth(String key) {
  final s = monthStart(key);
  final out = <Mass>[];
  var fridays = 0;
  for (var d = s; d.month == s.month; d = DateTime(d.year, d.month, d.day + 1)) {
    if (!hasMass(d)) continue;
    if (d.weekday == DateTime.friday) fridays++;
    final count = hasTwoMasses(d) ? 2 : 1;
    for (var n = 1; n <= count; n++) {
      String? special;
      if (d.weekday == DateTime.friday && n == 2) {
        if (fridays == 2) special = 'خدمة إعدادي بنين';
        if (fridays == 3) special = 'خدمة ثانوي بنين';
      }
      out.add(Mass(id: '${ymd(d)}_$n', date: d, n: n, special: special));
    }
  }
  return out;
}

int fridaysIn(String key) {
  final s = monthStart(key);
  var c = 0;
  for (var d = s; d.month == s.month; d = DateTime(d.year, d.month, d.day + 1)) {
    if (d.weekday == DateTime.friday) c++;
  }
  return c;
}

String ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// ---------- عربي ----------

const _digits = '٠١٢٣٤٥٦٧٨٩';
String ar(Object n) => n.toString().split('').map((c) {
      final i = int.tryParse(c);
      return i == null ? c : _digits[i];
    }).join();

const monthNames = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const dayNames = {1: 'الاثنين', 2: 'الثلاثاء', 3: 'الأربعاء', 4: 'الخميس', 5: 'الجمعة', 6: 'السبت', 7: 'الأحد'};
const dayShort = {1: 'اتنين', 2: 'تلات', 3: 'أربع', 4: 'خميس', 5: 'جمعة', 6: 'سبت', 7: 'أحد'};

String monthTitle(String key) {
  final s = monthStart(key);
  return '${monthNames[s.month - 1]} ${ar(s.year)}';
}

String dayTitle(DateTime d) => '${dayNames[d.weekday]} ${ar(d.day)} ${monthNames[d.month - 1]}';

/// الأسبوع بيبدأ السبت وبيخلص الجمعة زي الجدول الورق.
DateTime weekStart(DateTime d) {
  final back = (d.weekday - DateTime.saturday) % 7;
  return DateTime(d.year, d.month, d.day - back);
}
