/// التاريخ القبطي (حساب ثابت من غير نت)
const copticMonths = ['توت', 'بابه', 'هاتور', 'كيهك', 'طوبه', 'أمشير', 'برمهات', 'برموده', 'بشنس', 'بؤونه', 'أبيب', 'مسرى', 'النسيء'];

const _epoch = 1825030;
int _g2j(int y, int m, int d) {
  final a = (14 - m) ~/ 12, y2 = y + 4800 - a, m2 = m + 12 * a - 3;
  return d + (153 * m2 + 2) ~/ 5 + 365 * y2 + y2 ~/ 4 - y2 ~/ 100 + y2 ~/ 400 - 32045;
}

int _c2j(int y, int m, int d) => _epoch - 1 + 365 * (y - 1) + y ~/ 4 + 30 * (m - 1) + d;

/// (السنة، الشهر 1..13، اليوم)
(int, int, int) coptic(DateTime g) {
  final j = _g2j(g.year, g.month, g.day);
  final y = (4 * (j - _epoch) + 1463) ~/ 1461;
  final m = (j - _c2j(y, 1, 1)) ~/ 30 + 1;
  final d = j - _c2j(y, m, 1) + 1;
  return (y, m, d);
}

/// مفتاح السنكسار: "3-25" = ٢٥ هاتور
String synaxKey(DateTime g) {
  final (_, m, d) = coptic(g);
  return '$m-$d';
}
