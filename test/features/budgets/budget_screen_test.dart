import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pencatatan_keuangan/core/money.dart';
import 'package:pencatatan_keuangan/data/budget_repository.dart';
import 'package:pencatatan_keuangan/data/db/app_database.dart';
import 'package:pencatatan_keuangan/data/providers.dart';
import 'package:pencatatan_keuangan/domain/budget.dart';
import 'package:pencatatan_keuangan/features/budgets/budget_form_screen.dart';
import 'package:pencatatan_keuangan/features/budgets/budget_screen.dart';

void main() {
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  Widget app(Widget home, {List<BudgetProgress> progress = const []}) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        budgetProgressProvider.overrideWith((ref) => Stream.value(progress)),
        budgetCategoryOptionsProvider.overrideWith(
          (ref) => Stream.value(const ['Makan', 'Transportasi']),
        ),
        moneyFormatProvider.overrideWithValue(MoneyFormat(showDecimals: false)),
      ],
      child: MaterialApp(home: home),
    );
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<void> pickCategories(WidgetTester tester, List<String> names) async {
    await tester.tap(find.byKey(const Key('budget_category_box')));
    await tester.pumpAndSettle();
    for (final name in names) {
      await tester.tap(find.byKey(Key('budget_category_option_$name')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('budget_category_done')));
    await tester.pumpAndSettle();
  }

  testWidgets('menampilkan keadaan kosong saat belum ada anggaran', (
    tester,
  ) async {
    await tester.pumpWidget(app(const BudgetScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada anggaran'), findsOneWidget);
    expect(find.byKey(const Key('budget_empty_add')), findsOneWidget);

    await dispose(tester);
  });

  testWidgets('menampilkan pemakaian dan sisa anggaran per kategori', (
    tester,
  ) async {
    final range = BudgetRange.weekOf('2026-12-04');
    final progress = BudgetProgress(
      budget: const CategoryBudget(
        id: 'b1',
        title: 'Anggaran Transportasi',
        categories: ['Transportasi'],
        period: BudgetPeriod.weekly,
        amount: 500000,
        warnPercent: 80,
      ),
      spent: 50000,
      range: range,
    );

    await tester.pumpWidget(app(const BudgetScreen(), progress: [progress]));
    await tester.pumpAndSettle();

    expect(find.text('Transportasi'), findsOneWidget);
    expect(find.text('Mingguan'), findsOneWidget);
    expect(find.text('Rp50.000 dari Rp500.000'), findsOneWidget);
    expect(find.text('Sisa Rp450.000'), findsOneWidget);
    expect(find.text('30 Nov – 6 Des 2026'), findsOneWidget);

    await dispose(tester);
  });

  testWidgets('kartu menampilkan beberapa kategori yang digabung', (
    tester,
  ) async {
    final progress = BudgetProgress(
      budget: const CategoryBudget(
        id: 'b3',
        title: 'Belanja Mingguan',
        categories: ['Makan', 'Transportasi'],
        period: BudgetPeriod.weekly,
        amount: 500000,
        warnPercent: 80,
      ),
      spent: 50000,
      range: BudgetRange.weekOf('2026-12-04'),
    );

    await tester.pumpWidget(app(const BudgetScreen(), progress: [progress]));
    await tester.pumpAndSettle();

    expect(find.text('Makan + Transportasi'), findsOneWidget);
    expect(find.text('Belanja Mingguan'), findsOneWidget);
    expect(find.text('Sisa Rp450.000'), findsOneWidget);

    await dispose(tester);
  });

  testWidgets('menampilkan label melebihi batas saat anggaran terlampaui', (
    tester,
  ) async {
    final progress = BudgetProgress(
      budget: const CategoryBudget(
        id: 'b2',
        title: 'Anggaran Makan',
        categories: ['Makan'],
        period: BudgetPeriod.weekly,
        amount: 500000,
        warnPercent: 80,
      ),
      spent: 550000,
      range: BudgetRange.weekOf('2026-12-04'),
    );

    await tester.pumpWidget(app(const BudgetScreen(), progress: [progress]));
    await tester.pumpAndSettle();

    expect(find.text('Melebihi Rp50.000'), findsOneWidget);

    await dispose(tester);
  });

  testWidgets('kartu anggaran membuka layar detail', (tester) async {
    final progress = BudgetProgress(
      budget: const CategoryBudget(
        id: 'b1',
        title: 'Anggaran Transportasi',
        categories: ['Transportasi'],
        period: BudgetPeriod.weekly,
        amount: 500000,
        warnPercent: 80,
      ),
      spent: 50000,
      range: BudgetRange.weekOf('2026-12-04'),
    );

    await tester.pumpWidget(app(const BudgetScreen(), progress: [progress]));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('budget_card_b1')));
    await tester.pumpAndSettle();

    expect(find.text('Anggaran Transportasi'), findsWidgets);
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('Riwayat transaksi'), findsOneWidget);
    expect(find.byKey(const Key('budget_detail_edit')), findsOneWidget);
    expect(find.text('Ubah Anggaran'), findsNothing);

    await dispose(tester);
  });

  testWidgets('tombol tambah membuka form anggaran', (tester) async {
    await tester.pumpWidget(app(const BudgetScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('budget_add')));
    await tester.pumpAndSettle();

    expect(find.text('Anggaran Baru'), findsOneWidget);
    expect(find.byKey(const Key('budget_category_box')), findsOneWidget);
    expect(find.byKey(const Key('budget_amount')), findsOneWidget);

    await dispose(tester);
  });

  testWidgets('form menyimpan anggaran dengan beberapa kategori', (
    tester,
  ) async {
    await tester.pumpWidget(app(const BudgetFormScreen()));
    await tester.pumpAndSettle();

    await pickCategories(tester, ['Makan', 'Transportasi']);
    expect(find.byType(InputChip), findsNWidgets(2));

    await tester.enterText(
      find.byKey(const Key('budget_title')),
      'Belanja mingguan',
    );
    await tester.enterText(find.byKey(const Key('budget_amount')), '300000');
    await tester.tap(find.byKey(const Key('budget_save')));
    await tester.pumpAndSettle();

    final rows = await db.select(db.budgets).get();
    expect(rows, hasLength(1));
    expect(rows.single.title, 'Belanja mingguan');
    expect(rows.single.category, 'Makan, Transportasi');
    expect(rows.single.period, 'weekly');
    expect(rows.single.amount, 300000);

    final categories = await db.select(db.budgetCategories).get();
    expect(categories, hasLength(2));
    expect(
      categories.map((row) => row.category),
      containsAll(['Makan', 'Transportasi']),
    );

    await dispose(tester);
  });

  testWidgets('form menolak kategori kosong dan nominal nol', (tester) async {
    await tester.pumpWidget(app(const BudgetFormScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('budget_save')));
    await tester.pumpAndSettle();

    expect(find.text('Pilih minimal satu kategori.'), findsOneWidget);
    expect(find.text('Nominal harus lebih dari 0.'), findsOneWidget);
    expect(find.text('Judul wajib diisi.'), findsOneWidget);

    await dispose(tester);
  });

  testWidgets('form menolak judul kosong dan tidak menyimpan', (tester) async {
    await tester.pumpWidget(app(const BudgetFormScreen()));
    await tester.pumpAndSettle();

    await pickCategories(tester, ['Makan']);
    await tester.enterText(find.byKey(const Key('budget_title')), '   ');
    await tester.enterText(find.byKey(const Key('budget_amount')), '300000');
    await tester.tap(find.byKey(const Key('budget_save')));
    await tester.pumpAndSettle();

    expect(find.text('Judul wajib diisi.'), findsOneWidget);
    expect(await db.select(db.budgets).get(), isEmpty);

    await dispose(tester);
  });

  testWidgets('form mengubah periode, nominal, dan kategori yang ada', (
    tester,
  ) async {
    final id = await BudgetRepository(db).save(
      title: 'Anggaran Makan',
      categories: const ['Makan'],
      period: BudgetPeriod.weekly,
      amount: 300000,
    );
    final budget = CategoryBudget(
      id: id,
      title: 'Anggaran Makan',
      categories: const ['Makan'],
      period: BudgetPeriod.weekly,
      amount: 300000,
      warnPercent: 80,
    );

    await tester.pumpWidget(app(BudgetFormScreen(budget: budget)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bulanan'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('budget_title')),
      'Anggaran Bulanan',
    );
    await tester.enterText(find.byKey(const Key('budget_amount')), '450000');
    await pickCategories(tester, ['Transportasi']);
    await tester.tap(find.byKey(const Key('budget_save')));
    await tester.pumpAndSettle();

    final row = await (db.select(
      db.budgets,
    )..where((row) => row.id.equals(id))).getSingle();
    expect(row.title, 'Anggaran Bulanan');
    expect(row.period, 'monthly');
    expect(row.amount, 450000);

    final categories = await db.select(db.budgetCategories).get();
    final active = categories.where((category) => category.deletedAt == null);
    expect(
      active.map((category) => category.category),
      containsAll(['Makan', 'Transportasi']),
    );

    await dispose(tester);
  });
}
