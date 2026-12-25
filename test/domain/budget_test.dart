import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pencatatan_keuangan/domain/budget.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  group('BudgetRange.weekOf', () {
    test('minggu dimulai Senin dan berakhir Minggu', () {
      final range = BudgetRange.weekOf('2026-12-04');

      expect(range.start, '2026-11-30');
      expect(range.end, '2026-12-06');
      expect(range.contains('2026-11-30'), isTrue);
      expect(range.contains('2026-12-06'), isTrue);
      expect(range.contains('2026-12-07'), isFalse);
      expect(range.label, '30 Nov – 6 Des 2026');
    });

    test('minggu melintasi pergantian tahun', () {
      final range = BudgetRange.weekOf('2026-12-31');

      expect(range.start, '2026-12-28');
      expect(range.end, '2027-01-03');
      expect(range.label, '28 Des 2026 – 3 Jan 2027');
    });
  });

  group('BudgetRange.monthOf', () {
    test('mencakup awal sampai akhir bulan', () {
      final range = BudgetRange.monthOf('2026-12-18');

      expect(range.start, '2026-12-01');
      expect(range.end, '2026-12-31');
      expect(range.label, '1–31 Des 2026');
    });

    test('Februari tahun kabisat berakhir tanggal 29', () {
      final range = BudgetRange.monthOf('2028-02-10');

      expect(range.start, '2028-02-01');
      expect(range.end, '2028-02-29');
    });
  });

  group('BudgetProgress', () {
    const budget = CategoryBudget(
      id: 'b1',
      title: 'Anggaran Transportasi',
      categories: ['Transportasi'],
      period: BudgetPeriod.weekly,
      amount: 500000,
      warnPercent: 80,
    );
    final range = BudgetRange.weekOf('2026-12-04');

    test('sisa adalah batas dikurangi pemakaian', () {
      final progress = BudgetProgress(
        budget: budget,
        spent: 50000,
        range: range,
      );

      expect(progress.remaining, 450000);
      expect(progress.isOver, isFalse);
      expect(progress.progress, closeTo(0.1, 0.0001));
      expect(progress.isWarning, isFalse);
    });

    test('peringatan muncul saat ambang persen tercapai', () {
      final progress = BudgetProgress(
        budget: budget,
        spent: 400000,
        range: range,
      );

      expect(progress.isWarning, isTrue);
      expect(progress.isOver, isFalse);
    });

    test('melewati batas membuat sisa negatif dan progres penuh', () {
      final progress = BudgetProgress(
        budget: budget,
        spent: 550000,
        range: range,
      );

      expect(progress.remaining, -50000);
      expect(progress.isOver, isTrue);
      expect(progress.progress, 1.0);
    });
  });

  group('groupBudgetLinesByPeriod', () {
    const lines = [
      BudgetLine(id: 'a', amount: 10000, date: '2026-12-04'),
      BudgetLine(id: 'b', amount: 25000, date: '2026-12-01'),
      BudgetLine(id: 'c', amount: 5000, date: '2026-11-25'),
    ];

    test('mingguan memisah minggu dan menaruh terbaru di atas', () {
      final groups = groupBudgetLinesByPeriod(lines, BudgetPeriod.weekly);

      expect(groups, hasLength(2));
      expect(groups.first.range.label, '30 Nov – 6 Des 2026');
      expect(groups.first.lines.map((line) => line.id), ['a', 'b']);
      expect(groups.first.total, 35000);
      expect(groups.last.range.label, '23–29 Nov 2026');
      expect(groups.last.lines.single.id, 'c');
      expect(groups.last.total, 5000);
    });

    test('bulanan menggabungkan tanggal dalam bulan yang sama', () {
      final groups = groupBudgetLinesByPeriod(
        const [
          BudgetLine(id: 'a', amount: 10000, date: '2026-12-04'),
          BudgetLine(id: 'b', amount: 25000, date: '2026-12-01'),
        ],
        BudgetPeriod.monthly,
      );

      expect(groups, hasLength(1));
      expect(groups.single.range.label, '1–31 Des 2026');
      expect(groups.single.total, 35000);
    });

    test('tanpa transaksi tidak menghasilkan grup', () {
      expect(
        groupBudgetLinesByPeriod(const [], BudgetPeriod.weekly),
        isEmpty,
      );
    });
  });

  group('CategoryBudget.displayTitle', () {
    const base = CategoryBudget(
      id: 'b1',
      title: 'Belanja Mingguan',
      categories: ['Makan', 'Transportasi'],
      period: BudgetPeriod.weekly,
      amount: 500000,
      warnPercent: 80,
    );

    test('memakai judul bila terisi', () {
      expect(base.displayTitle, 'Belanja Mingguan');
      expect(base.label, 'Makan + Transportasi');
    });

    test('jatuh ke label kategori bila judul kosong', () {
      const legacy = CategoryBudget(
        id: 'b2',
        title: '   ',
        categories: ['Makan', 'Transportasi'],
        period: BudgetPeriod.weekly,
        amount: 500000,
        warnPercent: 80,
      );
      expect(legacy.displayTitle, 'Makan + Transportasi');
    });
  });

  group('BudgetPeriod', () {
    test('membaca nilai penyimpanan', () {
      expect(BudgetPeriod.fromStorage('weekly'), BudgetPeriod.weekly);
      expect(BudgetPeriod.fromStorage('monthly'), BudgetPeriod.monthly);
      expect(
        () => BudgetPeriod.fromStorage('yearly'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('memilih rentang sesuai periode', () {
      expect(BudgetPeriod.weekly.rangeFor('2026-12-04').start, '2026-11-30');
      expect(BudgetPeriod.monthly.rangeFor('2026-12-04').start, '2026-12-01');
    });
  });
}
