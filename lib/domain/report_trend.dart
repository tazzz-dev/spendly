import '../core/dates.dart';
import 'daily_totals.dart';
import 'report_range.dart';

/// Satu titik grafik tren harian: pemasukan dan pengeluaran pada satu tanggal.
class ReportTrendPoint {
  const ReportTrendPoint({
    required this.date,
    this.income = 0,
    this.expense = 0,
  });

  /// Tanggal lokal `YYYY-MM-DD`.
  final String date;

  /// Seluruh pemasukan hari itu, ≥ 0.
  final int income;

  /// Seluruh pengeluaran hari itu, ≥ 0.
  final int expense;
}

/// Penyusun deret tren harian.
class ReportTrend {
  const ReportTrend._();

  /// Pagar jumlah titik. Rentang custom bisa bertahun-tahun; grafik dengan
  /// ribuan titik berat dan tidak terbaca, jadi yang digambar adalah hari-hari
  /// pertama sepanjang ini.
  static const int maxPoints = 366;

  /// Satu titik untuk **setiap** hari dalam [range], termasuk hari tanpa
  /// catatan (nol). Hari kosong tetap nol, bukan dilewati: grafik garis tidak
  /// boleh menyambung dua hari berjauhan seolah tidak ada hari di antaranya.
  static List<ReportTrendPoint> daily({
    required ReportRange range,
    required Iterable<DailyTotals> days,
  }) {
    final byDate = <String, DailyTotals>{for (final day in days) day.date: day};

    final points = <ReportTrendPoint>[];
    var cursor = range.start;
    while (points.length < maxPoints && cursor.compareTo(range.end) <= 0) {
      final day = byDate[cursor];
      points.add(
        ReportTrendPoint(
          date: cursor,
          income: day?.income ?? 0,
          expense: day?.expense ?? 0,
        ),
      );
      cursor = AppDate.shift(cursor, 1);
    }

    return points;
  }
}
