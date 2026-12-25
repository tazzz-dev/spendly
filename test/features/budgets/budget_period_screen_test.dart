import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pencatatan_keuangan/core/money.dart';
import 'package:pencatatan_keuangan/data/providers.dart';
import 'package:pencatatan_keuangan/domain/budget.dart';
import 'package:pencatatan_keuangan/features/budgets/budget_period_screen.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  const group = BudgetPeriodGroup(
    range: BudgetRange(start: '2026-11-30', end: '2026-12-06'),
    lines: [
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
        amount: 20000,
        date: '2026-12-01',
        title: 'Nasi Padang',
        category: 'Makan',
      ),
    ],
  );

  Future<void> pumpPeriod(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          moneyFormatProvider.overrideWithValue(
            MoneyFormat(showDecimals: false),
          ),
        ],
        child: const MaterialApp(
          home: BudgetPeriodScreen(budgetTitle: 'Belanja Mingguan', group: group),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('menampilkan judul, ringkasan, dan transaksi periode', (
    tester,
  ) async {
    await pumpPeriod(tester);

    expect(find.text('30 Nov – 6 Des 2026'), findsOneWidget);
    expect(find.text('Belanja Mingguan'), findsOneWidget);
    expect(find.text('2 transaksi · -50.000'), findsOneWidget);

    expect(find.textContaining('4 Des 2026'), findsOneWidget);
    expect(find.textContaining('1 Des 2026'), findsOneWidget);
    expect(find.text('Bensin'), findsOneWidget);
    expect(find.text('Nasi Padang'), findsOneWidget);
    expect(find.text('-30.000'), findsOneWidget);
    expect(find.text('-20.000'), findsOneWidget);
    expect(find.text('Transportasi · 08:30'), findsOneWidget);
  });
}
