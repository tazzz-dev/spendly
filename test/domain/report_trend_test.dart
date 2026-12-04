import 'package:flutter_test/flutter_test.dart';
import 'package:pencatatan_keuangan/domain/daily_totals.dart';
import 'package:pencatatan_keuangan/domain/report_range.dart';
import 'package:pencatatan_keuangan/domain/report_trend.dart';

void main() {
  test('setiap hari dalam rentang mendapat titik, termasuk hari kosong', () {
    final points = ReportTrend.daily(
      range: ReportRange.custom(start: '2026-10-01', end: '2026-10-05'),
      days: const [
        DailyTotals(date: '2026-09-30', income: 999),
        DailyTotals(date: '2026-10-01', income: 100000),
        DailyTotals(date: '2026-10-03', expense: 25000),
        DailyTotals(date: '2026-10-06', expense: 999),
      ],
    );

    expect(points.map((point) => point.date).toList(), [
      '2026-10-01',
      '2026-10-02',
      '2026-10-03',
      '2026-10-04',
      '2026-10-05',
    ]);
    expect(points[0].income, 100000);
    expect(points[0].expense, 0);
    expect(points[1].income, 0);
    expect(points[1].expense, 0);
    expect(points[2].expense, 25000);
    expect(points[4].income, 0);
  });

  test('rentang panjang dibatasi maxPoints', () {
    final points = ReportTrend.daily(
      range: ReportRange.custom(start: '2025-01-01', end: '2026-12-31'),
      days: const [],
    );

    expect(points, hasLength(ReportTrend.maxPoints));
    expect(points.first.date, '2025-01-01');
    expect(points.last.date, '2026-01-01');
  });
}
