import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pencatatan_keuangan/domain/daily_totals.dart';
import 'package:pencatatan_keuangan/domain/report_window.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  const income = WeekdayWindow(start: 5, end: 4); // Jumat–Kamis
  const expense = WeekdayWindow(start: 1, end: 7); // Senin–Minggu

  group('WeekdayWindow', () {
    test('panjang dihitung melingkar, 1–7 hari', () {
      expect(income.length, 7);
      expect(const WeekdayWindow(start: 3, end: 5).length, 3);
      expect(const WeekdayWindow(start: 1, end: 1).length, 1);
      // Rabu–Selasa: melewati akhir minggu.
      expect(const WeekdayWindow(start: 3, end: 2).length, 7);
    });

    test('label menyebut hari mulai dan selesai', () {
      expect(income.label, 'Jumat–Kamis');
      expect(const WeekdayWindow(start: 3, end: 3).label, 'Rabu');
    });

    test('rangeFor memulai pada hari mulai terakhir sebelum tanggal', () {
      expect(expense.rangeFor('2026-12-10').start, '2026-12-07');
      expect(expense.rangeFor('2026-12-10').end, '2026-12-13');
    });

    test('rangeFor dengan jendela pendek menyisakan hari di luar hitungan', () {
      const pendek = WeekdayWindow(start: 1, end: 3); // Senin–Rabu
      expect(pendek.rangeFor('2026-12-08').start, '2026-12-07');
      expect(pendek.rangeFor('2026-12-08').end, '2026-12-09');
    });

    test('endingOnOrBefore memilih jendela yang selesai paling akhir', () {
      // Siklus pengeluaran berakhir Minggu 13 Des; dana berakhir Kamis.
      expect(income.endingOnOrBefore('2026-12-13').start, '2026-12-04');
      expect(income.endingOnOrBefore('2026-12-13').end, '2026-12-10');

      // Rabu–Selasa: selesai Selasa 8 Des.
      const incomeRabu = WeekdayWindow(start: 3, end: 2);
      expect(incomeRabu.endingOnOrBefore('2026-12-13').start, '2026-12-02');
      expect(incomeRabu.endingOnOrBefore('2026-12-13').end, '2026-12-08');
    });
  });

  group('windowReportOf', () {
    const days = [
      // Jumat sebelum siklus: membiayai 7–13 Des.
      DailyTotals(date: '2026-12-04', income: 200000, expense: 7000),
      // Senin dan Rabu: masih di dalam jendela dana.
      DailyTotals(date: '2026-12-07', income: 50000),
      DailyTotals(date: '2026-12-09', income: 30000),
      // Jumat dan Sabtu: sudah lewat Kamis, jadi milik siklus berikutnya.
      DailyTotals(date: '2026-12-11', income: 999000),
      DailyTotals(date: '2026-12-12', income: 5000),
      // Pengeluaran siklus 7–13 Des.
      DailyTotals(date: '2026-12-10', expense: 40000),
      DailyTotals(date: '2026-12-13', expense: 10000),
      // Di luar siklus.
      DailyTotals(date: '2026-12-14', expense: 8000),
    ];

    test('bawaan Jumat–Kamis vs Senin–Minggu', () {
      final report = windowReportOf(
        days,
        income: income,
        expense: expense,
        dateKey: '2026-12-10',
      );

      expect(report.expense.start, '2026-12-07');
      expect(report.expense.end, '2026-12-13');
      expect(report.income.start, '2026-12-04');
      expect(report.income.end, '2026-12-10');
      expect(report.incomeTotal, 280000);
      expect(report.expenseTotal, 50000);
      expect(report.difference, 230000);
      expect(report.isEmpty, isFalse);
    });

    test('jendela pemasukan Rabu–Selasa memasangkan Rabu 2 – Selasa 8', () {
      final report = windowReportOf(
        days,
        income: const WeekdayWindow(start: 3, end: 2),
        expense: expense,
        dateKey: '2026-12-10',
      );

      expect(report.income.start, '2026-12-02');
      expect(report.income.end, '2026-12-08');
    });

    test('jendela pendek tidak menghitung hari di luar jendela', () {
      final report = windowReportOf(
        days,
        income: const WeekdayWindow(start: 3, end: 5), // Rabu–Jumat
        expense: expense,
        dateKey: '2026-12-10',
      );

      // Berakhir Jumat 11 Des; hari itu masuk dana, Sabtu tidak.
      expect(report.income.start, '2026-12-09');
      expect(report.income.end, '2026-12-11');
      expect(report.incomeTotal, 999000 + 30000);
    });

    test('selisih bisa negatif', () {
      const boros = [
        DailyTotals(date: '2026-12-07', income: 10000),
        DailyTotals(date: '2026-12-13', expense: 50000),
      ];
      final report = windowReportOf(
        boros,
        income: income,
        expense: expense,
        dateKey: '2026-12-13',
      );

      expect(report.difference, -40000);
    });

    test('siklus tanpa catatan dianggap kosong', () {
      final report = windowReportOf(
        const [],
        income: income,
        expense: expense,
        dateKey: '2026-12-10',
      );

      expect(report.isEmpty, isTrue);
      expect(report.difference, 0);
    });
  });

  group('recentExpenseCycles', () {
    test('satu siklus tiap 7 hari, terbaru dulu', () {
      final cycles = recentExpenseCycles(
        earliest: '2026-11-01',
        latest: '2026-12-10',
        window: expense,
      );

      expect(cycles.first.start, '2026-12-07');
      expect(cycles.last.start, '2026-10-26');
      expect(cycles, hasLength(7));
    });
  });
}
