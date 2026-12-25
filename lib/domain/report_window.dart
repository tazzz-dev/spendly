import '../core/dates.dart';
import 'daily_totals.dart';
import 'report_range.dart';

/// Jendela hari-dalam-minggu: mulai [start] sampai [end], 1 = Senin … 7 = Minggu.
///
/// Panjangnya 1–7 hari, dihitung **melingkar**: [end] yang jatuh sebelum
/// [start] berarti jendela melewati akhir minggu (mis. Jumat–Kamis = 7 hari).
/// Mulai = Selesai berarti satu hari.
class WeekdayWindow {
  const WeekdayWindow({required this.start, required this.end});

  /// 1 = Senin … 7 = Minggu.
  final int start;
  final int end;

  /// Banyak hari dalam jendela, 1–7.
  int get length => ((end - start + 7) % 7) + 1;

  bool get isFullWeek => length == 7;

  /// `Senin–Kamis`, `Rabu–Selasa`, atau `Rabu` untuk satu hari.
  String get label {
    if (start == end) return _names[start];
    return '${_names[start]}–${_names[end]}';
  }

  /// Jendela pada minggu yang memuat [dateKey]: dimulai hari [start] terakhir
  /// pada atau sebelum tanggal itu, sepanjang [length] hari.
  ReportRange rangeFor(String dateKey) {
    final date = AppDate.parseKey(dateKey);
    final back = (date.weekday - start + 7) % 7;
    final from = DateTime(date.year, date.month, date.day - back);
    final to = DateTime(from.year, from.month, from.day + length - 1);
    return ReportRange(start: AppDate.key(from), end: AppDate.key(to));
  }

  /// Jendela yang **berakhir** pada [dateKey] atau sebelumnya.
  ///
  /// Dipakai memasangkan dana ke siklus pengeluaran: jendela dana yang selesai
  /// paling akhir sebelum siklus itu berakhir dianggap uang yang membiayainya.
  ReportRange endingOnOrBefore(String dateKey) {
    final date = AppDate.parseKey(dateKey);
    final back = (date.weekday - end + 7) % 7;
    final to = DateTime(date.year, date.month, date.day - back);
    final from = DateTime(to.year, to.month, to.day - (length - 1));
    return ReportRange(start: AppDate.key(from), end: AppDate.key(to));
  }

  static const List<String> _names = [
    '',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  @override
  bool operator ==(Object other) =>
      other is WeekdayWindow && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => label;
}

/// Perbandingan satu siklus: dana yang masuk vs pengeluaran siklus itu.
class WindowReport {
  const WindowReport({
    required this.income,
    required this.expense,
    required this.incomeTotal,
    required this.expenseTotal,
  });

  /// Jendela dana, mis. Jumat 4 – Kamis 10 Des.
  final ReportRange income;

  /// Jendela pengeluaran, mis. Senin 7 – Minggu 13 Des.
  final ReportRange expense;

  final int incomeTotal;
  final int expenseTotal;

  int get difference => incomeTotal - expenseTotal;

  bool get isEmpty => incomeTotal == 0 && expenseTotal == 0;
}

/// Menghitung satu siklus dari total harian.
///
/// [dateKey] cukup satu tanggal di dalam siklus pengeluaran; jendela
/// pengeluaran diturunkan dari [expense], dan jendela dana adalah jendela
/// [income] yang selesai paling akhir sebelum pengeluaran itu berakhir.
WindowReport windowReportOf(
  Iterable<DailyTotals> days, {
  required WeekdayWindow income,
  required WeekdayWindow expense,
  required String dateKey,
}) {
  final expenseRange = expense.rangeFor(dateKey);
  final incomeRange = income.endingOnOrBefore(expenseRange.end);
  var incomeTotal = 0;
  var expenseTotal = 0;

  for (final day in days) {
    if (incomeRange.contains(day.date)) incomeTotal += day.income;
    if (expenseRange.contains(day.date)) expenseTotal += day.expense;
  }

  return WindowReport(
    income: incomeRange,
    expense: expenseRange,
    incomeTotal: incomeTotal,
    expenseTotal: expenseTotal,
  );
}

/// Daftar siklus pengeluaran dari yang **paling baru** ke paling lama.
///
/// Siklus berulang tiap 7 hari mulai hari [window].start. Jendela yang lebih
/// pendek dari 7 hari menyisakan hari di luar hitungan; itu memang arti
/// "Hari Mulai/Hari Selesai".
List<ReportRange> recentExpenseCycles({
  required String earliest,
  required String latest,
  required WeekdayWindow window,
  int limit = 260,
}) {
  final ranges = <ReportRange>[];
  var cursor = latest;

  while (ranges.length < limit) {
    final range = window.rangeFor(cursor);
    ranges.add(range);

    if (range.start.compareTo(earliest) <= 0) break;

    cursor = AppDate.shift(range.start, -1);
  }

  return ranges;
}
