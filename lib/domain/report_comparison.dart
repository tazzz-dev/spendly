import '../core/dates.dart';
import 'daily_totals.dart';
import 'report_range.dart';
import 'report_summary.dart';

/// Perubahan satu angka rekap dibanding periode pembanding.
///
/// Persen hanya bermakna bila pembandingnya positif. Pembanding nol berarti
/// tidak ada dasar untuk membagi (ditampilkan "baru" bila sekarang bergerak,
/// atau "—" bila keduanya nol), dan pembanding negatif — mungkin pada Selisih —
/// akan membuat tanda persen menyesatkan, jadi persennya juga tidak dihitung.
class MetricChange {
  const MetricChange({required this.current, required this.previous});

  /// Nilai periode yang sedang dibuka.
  final int current;

  /// Nilai periode pembanding.
  final int previous;

  /// Selisih bertanda: positif berarti naik.
  int get delta => current - previous;

  /// Persen perubahan, atau null bila tidak ada dasar pembanding.
  double? get percent => previous <= 0 ? null : delta / previous * 100;

  /// Apakah nilai muncul dari periode pembanding yang kosong.
  bool get isNew => previous == 0 && current != 0;

  /// `+12%`, `-8%`, `0%`, `baru`, atau `—`.
  String get percentLabel {
    final value = percent;
    if (value == null) return isNew ? 'baru' : '—';
    final rounded = value.round();
    if (rounded == 0) return '0%';
    return '${rounded > 0 ? '+' : ''}$rounded%';
  }
}

/// Perbandingan rekap dengan periode sebelumnya.
///
/// Aturan pembanding (keputusan produk):
/// - Rekap siklus (Realtime/Bulanan) dibanding **siklus penuh sebelumnya**, bukan
///   bulan kalender. Siklus 25 Sep–24 Okt dibanding 25 Agu–24 Sep, sehingga tidak
///   ada hari yang terhitung di kedua sisi.
/// - Rekap custom dibanding bulan kalender sebelumnya. Bila rentangnya mencakup
///   N bulan, pembandingnya juga N bulan kalender sebelumnya.
class ReportComparison {
  const ReportComparison({
    required this.previousRange,
    required this.current,
    required this.previous,
  });

  factory ReportComparison.of({
    required Iterable<DailyTotals> days,
    required ReportRange range,
    required int walletOpeningBalance,
    required bool accumulateBalance,
    required int startDay,
    required bool cycle,
  }) {
    final previousRange = previousRangeFor(
      range,
      startDay: startDay,
      cycle: cycle,
    );

    ReportSummary summaryOf(ReportRange target) => ReportSummary.of(
      days: days,
      range: target,
      walletOpeningBalance: walletOpeningBalance,
      accumulateBalance: accumulateBalance,
    );

    return ReportComparison(
      previousRange: previousRange,
      current: summaryOf(range),
      previous: summaryOf(previousRange),
    );
  }

  /// Rentang pembanding untuk [range].
  static ReportRange previousRangeFor(
    ReportRange range, {
    required int startDay,
    required bool cycle,
  }) {
    if (cycle) {
      // Mundur satu hari dari awal siklus menghasilkan siklus sebelumnya.
      return ReportRange.cycleOf(AppDate.shift(range.start, -1), startDay);
    }

    final start = AppDate.parseKey(range.start);
    final end = AppDate.parseKey(range.end);
    final months =
        (end.year * 12 + end.month) - (start.year * 12 + start.month) + 1;

    // Hari ke-0 bulan berjalan adalah hari terakhir bulan sebelumnya.
    final previousEnd = DateTime(start.year, start.month, 0);
    final previousStart = DateTime(start.year, start.month - months, 1);

    return ReportRange.custom(
      start: AppDate.key(previousStart),
      end: AppDate.key(previousEnd),
    );
  }

  /// Rentang pembanding yang dipakai.
  final ReportRange previousRange;

  /// Ringkasan periode yang sedang dibuka.
  final ReportSummary current;

  /// Ringkasan periode pembanding.
  final ReportSummary previous;

  MetricChange get expense =>
      MetricChange(current: current.expense, previous: previous.expense);

  MetricChange get income =>
      MetricChange(current: current.income, previous: previous.income);

  MetricChange get difference =>
      MetricChange(current: current.difference, previous: previous.difference);
}
