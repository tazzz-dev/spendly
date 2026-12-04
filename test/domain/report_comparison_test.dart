import 'package:flutter_test/flutter_test.dart';
import 'package:pencatatan_keuangan/domain/daily_totals.dart';
import 'package:pencatatan_keuangan/domain/report_comparison.dart';
import 'package:pencatatan_keuangan/domain/report_range.dart';

void main() {
  group('rentang pembanding', () {
    test('siklus memakai siklus penuh sebelumnya', () {
      final range = ReportRange.cycleOf('2026-10-20', 25);
      expect(range.start, '2026-09-25');
      expect(range.end, '2026-10-24');

      final previous = ReportComparison.previousRangeFor(
        range,
        startDay: 25,
        cycle: true,
      );

      expect(previous.start, '2026-08-25');
      expect(previous.end, '2026-09-24');
    });

    test('siklus awal bulan menyeberang tahun', () {
      final range = ReportRange.cycleOf('2026-01-15', 1);
      final previous = ReportComparison.previousRangeFor(
        range,
        startDay: 1,
        cycle: true,
      );

      expect(previous.start, '2025-12-01');
      expect(previous.end, '2025-12-31');
    });

    test('custom satu bulan memakai bulan kalender sebelumnya', () {
      final previous = ReportComparison.previousRangeFor(
        ReportRange.custom(start: '2026-10-05', end: '2026-10-20'),
        startDay: 1,
        cycle: false,
      );

      expect(previous.start, '2026-09-01');
      expect(previous.end, '2026-09-30');
    });

    test('custom dua bulan memakai dua bulan kalender sebelumnya', () {
      final previous = ReportComparison.previousRangeFor(
        ReportRange.custom(start: '2026-09-10', end: '2026-10-05'),
        startDay: 1,
        cycle: false,
      );

      expect(previous.start, '2026-07-01');
      expect(previous.end, '2026-08-31');
    });

    test('custom menyeberang tahun tetap benar', () {
      final previous = ReportComparison.previousRangeFor(
        ReportRange.custom(start: '2026-01-10', end: '2026-02-10'),
        startDay: 1,
        cycle: false,
      );

      expect(previous.start, '2025-11-01');
      expect(previous.end, '2025-12-31');
    });
  });

  group('MetricChange', () {
    test('selisih dan persen dihitung dari pembanding', () {
      const change = MetricChange(current: 110, previous: 100);

      expect(change.delta, 10);
      expect(change.percent, closeTo(10, 0.001));
      expect(change.percentLabel, '+10%');
      expect(change.isNew, isFalse);
    });

    test('pembanding nol dan sekarang bergerak dianggap baru', () {
      const change = MetricChange(current: 50000, previous: 0);

      expect(change.percent, isNull);
      expect(change.percentLabel, 'baru');
      expect(change.isNew, isTrue);
    });

    test('keduanya nol tidak punya persen', () {
      const change = MetricChange(current: 0, previous: 0);

      expect(change.percentLabel, '—');
      expect(change.isNew, isFalse);
    });

    test('sekarang nol dan pembanding positif berarti -100%', () {
      const change = MetricChange(current: 0, previous: 100);

      expect(change.percentLabel, '-100%');
    });

    test('pembanding negatif tidak dihitung persen', () {
      const change = MetricChange(current: -50, previous: -100);

      expect(change.delta, 50);
      expect(change.percent, isNull);
      expect(change.percentLabel, '—');
    });

    test('persen dibulatkan ke bilangan bulat terdekat', () {
      expect(
        const MetricChange(current: 101, previous: 100).percentLabel,
        '+1%',
      );
      expect(
        const MetricChange(current: 100, previous: 150).percentLabel,
        '-33%',
      );
      expect(
        const MetricChange(current: 100, previous: 100).percentLabel,
        '0%',
      );
    });
  });

  group('ReportComparison.of', () {
    test('memisahkan mutasi periode berjalan dan pembanding', () {
      final comparison = ReportComparison.of(
        days: const [
          DailyTotals(date: '2026-09-05', income: 200000, expense: 80000),
          DailyTotals(date: '2026-10-05', income: 300000, expense: 100000),
        ],
        range: ReportRange.custom(start: '2026-10-01', end: '2026-10-31'),
        walletOpeningBalance: 0,
        accumulateBalance: false,
        startDay: 1,
        cycle: false,
      );

      expect(comparison.current.income, 300000);
      expect(comparison.current.expense, 100000);
      expect(comparison.previous.income, 200000);
      expect(comparison.previous.expense, 80000);
      expect(comparison.previousRange.start, '2026-09-01');
      expect(comparison.previousRange.end, '2026-09-30');

      expect(comparison.expense.delta, 20000);
      expect(comparison.expense.percentLabel, '+25%');
      expect(comparison.income.percentLabel, '+50%');
      expect(comparison.difference.delta, 80000);
      expect(comparison.difference.percentLabel, '+67%');
    });

    test('siklus memakai siklus sebelumnya sebagai pembanding', () {
      final comparison = ReportComparison.of(
        days: const [
          DailyTotals(date: '2026-08-30', expense: 10000),
          DailyTotals(date: '2026-09-30', expense: 20000),
          DailyTotals(date: '2026-10-01', expense: 30000),
        ],
        range: ReportRange.cycleOf('2026-10-20', 25),
        walletOpeningBalance: 0,
        accumulateBalance: false,
        startDay: 25,
        cycle: true,
      );

      expect(comparison.current.expense, 50000);
      expect(comparison.previous.expense, 10000);
      expect(comparison.previousRange.start, '2026-08-25');
      expect(comparison.previousRange.end, '2026-09-24');
    });
  });
}
