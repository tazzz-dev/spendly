import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pencatatan_keuangan/core/dates.dart';
import 'package:pencatatan_keuangan/core/money.dart';
import 'package:pencatatan_keuangan/data/providers.dart';
import 'package:pencatatan_keuangan/domain/budget.dart';
import 'package:pencatatan_keuangan/domain/report_rules.dart';
import 'package:pencatatan_keuangan/features/budgets/budget_detail_screen.dart';
import 'package:pencatatan_keuangan/features/budgets/budget_period_screen.dart';

void main() {
  const budget = CategoryBudget(
    id: 'b1',
    title: 'Belanja Mingguan',
    categories: ['Makan', 'Transportasi'],
    period: BudgetPeriod.weekly,
    amount: 500000,
    warnPercent: 80,
  );

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  Future<void> pumpDetail(
    WidgetTester tester, {
    List<BudgetLine> lines = const [],
    List<BudgetProgress>? progress,
    ReportConfig config = const ReportConfig(),
  }) async {
    final item = BudgetProgress(
      budget: budget,
      spent: 50000,
      range: BudgetRange.weekOf('2026-12-04'),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          budgetProgressProvider.overrideWith(
            (ref) => Stream.value(progress ?? [item]),
          ),
          budgetExpenseHistoryProvider.overrideWith(
            (ref, _) => Stream.value(lines),
          ),
          budgetCategoryOptionsProvider.overrideWith(
            (ref) => Stream.value(const ['Makan', 'Transportasi']),
          ),
          reportConfigProvider.overrideWith(
            (ref) => Stream.value(config),
          ),
          moneyFormatProvider.overrideWithValue(
            MoneyFormat(showDecimals: false),
          ),
        ],
        child: const MaterialApp(home: BudgetDetailScreen(budgetId: 'b1')),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('menampilkan ringkasan dan kartu periode, bukan baris transaksi', (
    tester,
  ) async {
    await pumpDetail(
      tester,
      lines: const [
        BudgetLine(
          id: 't2',
          amount: 30000,
          date: '2026-12-04',
          title: 'Bensin',
          category: 'Transportasi',
          time: '08:30',
        ),
        BudgetLine(
          id: 't1',
          amount: 10000,
          date: '2026-11-25',
          title: 'Kopi',
          category: 'Makan',
        ),
      ],
    );

    // Judul tampil di AppBar dan di kartu ringkasan.
    expect(find.text('Belanja Mingguan'), findsNWidgets(2));
    expect(find.text('Riwayat transaksi'), findsOneWidget);
    expect(find.text('2 transaksi'), findsOneWidget);
    expect(find.text('Rp50.000 dari Rp500.000'), findsOneWidget);

    // Kartu periode: label rentang, jumlah, dan total. Ringkasan di atas juga
    // memakai label minggu berjalan, jadi label itu muncul dua kali.
    expect(find.byKey(const Key('budget_period_2026-11-30')), findsOneWidget);
    expect(find.byKey(const Key('budget_period_2026-11-23')), findsOneWidget);
    expect(find.text('30 Nov – 6 Des 2026'), findsNWidgets(2));
    expect(find.text('23–29 Nov 2026'), findsOneWidget);
    expect(find.text('1 transaksi'), findsNWidgets(2));
    expect(find.text('-30.000'), findsOneWidget);
    expect(find.text('-10.000'), findsOneWidget);

    // Baris transaksi baru muncul setelah kartu ditekan.
    expect(find.text('Bensin'), findsNothing);
    expect(find.text('Kopi'), findsNothing);

    final newer = tester.getTopLeft(
      find.byKey(const Key('budget_period_2026-11-30')),
    );
    final older = tester.getTopLeft(
      find.byKey(const Key('budget_period_2026-11-23')),
    );
    expect(newer.dy, lessThan(older.dy));
  });

  testWidgets('kartu periode membuka daftar transaksi periode itu', (
    tester,
  ) async {
    await pumpDetail(
      tester,
      lines: const [
        BudgetLine(
          id: 't2',
          amount: 30000,
          date: '2026-12-04',
          title: 'Bensin',
          category: 'Transportasi',
        ),
        BudgetLine(
          id: 't1',
          amount: 10000,
          date: '2026-11-25',
          title: 'Kopi',
          category: 'Makan',
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('budget_period_2026-11-30')));
    await tester.pumpAndSettle();

    expect(find.byType(BudgetPeriodScreen), findsOneWidget);
    expect(find.text('30 Nov – 6 Des 2026'), findsOneWidget);
    expect(find.text('Bensin'), findsOneWidget);
    // Transaksi periode lain tidak ikut.
    expect(find.text('Kopi'), findsNothing);
  });

  testWidgets('menampilkan keadaan kosong saat belum ada pembelian', (
    tester,
  ) async {
    await pumpDetail(tester);

    expect(find.text('Belum ada pembelian'), findsOneWidget);
    expect(find.textContaining('Makan, Transportasi'), findsOneWidget);
  });

  testWidgets('anggaran yang sudah tidak ada ditandai jelas', (tester) async {
    await pumpDetail(tester, progress: const []);

    expect(find.text('Anggaran tidak ditemukan'), findsOneWidget);
    expect(find.byKey(const Key('budget_detail_edit')), findsNothing);
  });

  testWidgets('tombol Edit di bawah membuka form anggaran', (tester) async {
    await pumpDetail(tester);

    expect(find.byIcon(Icons.edit_outlined), findsNothing);

    await tester.tap(find.byKey(const Key('budget_detail_edit')));
    await tester.pumpAndSettle();

    expect(find.text('Ubah Anggaran'), findsOneWidget);
    expect(find.text('Belanja Mingguan'), findsOneWidget);
    expect(find.text('Makan'), findsOneWidget);
    expect(find.text('Transportasi'), findsOneWidget);
  });

  testWidgets('kartu riwayat dipotong per halaman dan bisa digeser', (
    tester,
  ) async {
    const pageSize = 10;
    final newest = BudgetRange.weekOf(AppDate.today()).start;
    final lines = [
      for (var index = 0; index < pageSize + 1; index++)
        BudgetLine(
          id: 't$index',
          amount: 10000,
          date: AppDate.shift(newest, -7 * index),
          title: 'Belanja $index',
          category: 'Makan',
        ),
    ];
    final secondPageFirst = AppDate.shift(newest, -7 * pageSize);

    await pumpDetail(
      tester,
      lines: lines,
      config: const ReportConfig(pageSize: pageSize),
    );

    expect(find.byKey(Key('budget_period_$newest')), findsOneWidget);
    expect(find.byKey(Key('budget_period_$secondPageFirst')), findsNothing);

    // Geser ke kanan = halaman berikutnya.
    await tester.fling(
      find.byKey(const Key('budget_history_swipe')),
      const Offset(300, 0),
      1000,
    );
    await tester.pumpAndSettle();

    expect(find.text('Halaman 2 dari 2'), findsOneWidget);
    expect(find.byKey(Key('budget_period_$secondPageFirst')), findsOneWidget);
    expect(find.byKey(Key('budget_period_$newest')), findsNothing);

    // Geser ke kiri = halaman sebelumnya.
    await tester.fling(
      find.byKey(const Key('budget_history_swipe')),
      const Offset(-300, 0),
      1000,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(Key('budget_period_$newest')), findsOneWidget);
    expect(find.byKey(Key('budget_period_$secondPageFirst')), findsNothing);
  });
}
