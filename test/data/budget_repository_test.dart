import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pencatatan_keuangan/data/budget_repository.dart';
import 'package:pencatatan_keuangan/data/db/app_database.dart';
import 'package:pencatatan_keuangan/data/transaction_repository.dart';
import 'package:pencatatan_keuangan/data/wallet_repository.dart';
import 'package:pencatatan_keuangan/domain/budget.dart';
import 'package:pencatatan_keuangan/domain/tx_kind.dart';
import 'package:pencatatan_keuangan/domain/wallet_type.dart';

void main() {
  late AppDatabase db;
  late BudgetRepository budgets;
  late TransactionRepository transactions;
  late WalletRepository wallets;
  late String cashId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    budgets = BudgetRepository(db);
    transactions = TransactionRepository(db);
    wallets = WalletRepository(db);
    cashId = (await wallets.watchBalances().first)
        .firstWhere((wallet) => wallet.isDefault)
        .id;
  });

  tearDown(() => db.close());

  Future<String> addExpense({
    required int amount,
    required String date,
    required String category,
  }) => transactions.createSimple(
    kind: TxKind.expense,
    amount: amount,
    walletId: cashId,
    title: 'Uji',
    category: category,
    date: date,
  );

  test('menghitung pemakaian per kategori pada periode berjalan', () async {
    await budgets.save(
      title: 'Anggaran Uji',
      categories: const ['Makan'],
      period: BudgetPeriod.weekly,
      amount: 300000,
    );
    await budgets.save(
      title: 'Anggaran Uji',
      categories: const ['Transportasi'],
      period: BudgetPeriod.weekly,
      amount: 500000,
    );
    await budgets.save(
      title: 'Anggaran Uji',
      categories: const ['Belanja'],
      period: BudgetPeriod.monthly,
      amount: 1000000,
    );

    // Minggu 30 Nov – 6 Des 2026.
    await addExpense(amount: 50000, date: '2026-12-01', category: 'Makan');
    await addExpense(
      amount: 50000,
      date: '2026-12-04',
      category: 'Transportasi',
    );
    // Minggu lalu, tidak boleh masuk anggaran mingguan.
    await addExpense(amount: 20000, date: '2026-11-29', category: 'Makan');
    // Masih Desember, jadi masuk anggaran bulanan Belanja.
    await addExpense(amount: 100000, date: '2026-12-15', category: 'Belanja');
    // November, tidak masuk anggaran bulanan Desember.
    await addExpense(amount: 25000, date: '2026-11-30', category: 'Belanja');
    // Pemasukan dengan kategori sama bukan pengeluaran.
    await transactions.createSimple(
      kind: TxKind.income,
      amount: 999999,
      walletId: cashId,
      title: 'Bukan pengeluaran',
      category: 'Makan',
      date: '2026-12-02',
    );

    final rows = await budgets.watchProgress(today: '2026-12-04').first;
    final byCategory = {for (final row in rows) row.budget.label: row};

    expect(rows, hasLength(3));
    expect(byCategory['Makan']!.spent, 50000);
    expect(byCategory['Makan']!.remaining, 250000);
    expect(byCategory['Transportasi']!.spent, 50000);
    expect(byCategory['Transportasi']!.remaining, 450000);
    expect(byCategory['Belanja']!.spent, 100000);
    expect(byCategory['Belanja']!.remaining, 900000);
  });

  test('riwayat anggaran memuat pengeluaran lintas periode', () async {
    final id = await budgets.save(
      title: 'Anggaran Uji',
      categories: const ['Makan', 'Transportasi'],
      period: BudgetPeriod.weekly,
      amount: 500000,
    );

    await addExpense(amount: 20000, date: '2026-12-01', category: 'makan ');
    await addExpense(
      amount: 30000,
      date: '2026-12-04',
      category: 'Transportasi',
    );
    // Kategori di luar anggaran tidak ikut.
    await addExpense(amount: 40000, date: '2026-12-04', category: 'Belanja');
    // Minggu lalu tetap masuk riwayat walau di luar periode berjalan.
    await addExpense(amount: 50000, date: '2026-11-29', category: 'Makan');
    // Pemasukan dengan kategori yang sama bukan pengeluaran.
    await transactions.createSimple(
      kind: TxKind.income,
      amount: 999999,
      walletId: cashId,
      title: 'Gaji',
      category: 'Makan',
      date: '2026-12-02',
    );
    // Transaksi terhapus tidak ikut.
    final deleted = await addExpense(
      amount: 70000,
      date: '2026-12-03',
      category: 'Makan',
    );
    await transactions.softDelete(deleted);

    final lines = await budgets.watchExpenseHistory(id).first;

    expect(lines, hasLength(3));
    expect(lines.map((line) => line.category), [
      'Transportasi',
      'makan ',
      'Makan',
    ]);
    expect(lines.map((line) => line.date), [
      '2026-12-04',
      '2026-12-01',
      '2026-11-29',
    ]);
    expect(lines.fold<int>(0, (sum, line) => sum + line.amount), 100000);

    final progress = await budgets.watchProgress(today: '2026-12-04').first;
    expect(progress.single.spent, 50000);
  });

  test('satu anggaran menjumlahkan beberapa kategori', () async {
    final id = await budgets.save(
      title: 'Anggaran Uji',
      categories: const ['Makan', 'Transportasi'],
      period: BudgetPeriod.weekly,
      amount: 500000,
    );

    await addExpense(amount: 20000, date: '2026-12-01', category: 'Makan');
    await addExpense(
      amount: 30000,
      date: '2026-12-04',
      category: 'Transportasi',
    );

    final rows = await budgets.watchProgress(today: '2026-12-04').first;
    final row = rows.single;

    expect(row.budget.id, id);
    expect(row.budget.categories, ['Makan', 'Transportasi']);
    expect(row.spent, 50000);
    expect(row.remaining, 450000);
  });

  test('pindah saldo tidak memotong anggaran', () async {
    await budgets.save(
      title: 'Anggaran Uji',
      categories: const ['Transportasi'],
      period: BudgetPeriod.weekly,
      amount: 500000,
    );
    final bank = await wallets.create(
      name: 'BCA',
      type: WalletType.bank,
      openingBalance: 0,
      iconKey: 'bank',
      color: 0xFF1E88E5,
    );
    await transactions.createTransfer(
      amount: 100000,
      fromWalletId: cashId,
      toWalletId: bank,
      date: '2026-12-04',
    );

    final rows = await budgets.watchProgress(today: '2026-12-04').first;

    expect(rows.single.spent, 0);
    expect(rows.single.remaining, 500000);
  });

  test('kategori yang sudah dipakai anggaran lain ditolak', () async {
    final first = await budgets.save(
      title: 'Anggaran Uji',
      categories: const ['Makan'],
      period: BudgetPeriod.weekly,
      amount: 300000,
    );

    await expectLater(
      budgets.save(
        title: 'Anggaran Uji',
        categories: const ['  makan  ', 'Transportasi'],
        period: BudgetPeriod.monthly,
        amount: 350000,
      ),
      throwsA(isA<BudgetCategoryConflict>()),
    );

    final rows = await db.select(db.budgets).get();
    expect(rows, hasLength(1));
    expect(rows.single.id, first);
    expect(rows.single.amount, 300000);
    final categories = await db.select(db.budgetCategories).get();
    expect(categories.where((row) => row.deletedAt == null), hasLength(1));
    expect(categories.first.category, 'Makan');
  });

  test('mengubah anggaran mengganti kategori lama', () async {
    final id = await budgets.save(
      title: 'Anggaran Awal',
      categories: const ['Makan', 'Transportasi'],
      period: BudgetPeriod.weekly,
      amount: 500000,
    );

    await budgets.save(
      id: id,
      title: 'Anggaran Baru',
      categories: const ['Belanja', 'Kopi'],
      period: BudgetPeriod.monthly,
      amount: 600000,
    );

    final rows = await budgets.watchProgress(today: '2026-12-04').first;
    expect(rows.single.budget.title, 'Anggaran Baru');
    expect(rows.single.budget.displayTitle, 'Anggaran Baru');
    expect(rows.single.budget.categories, ['Belanja', 'Kopi']);
    expect(rows.single.budget.period, BudgetPeriod.monthly);
    expect(rows.single.budget.amount, 600000);

    final all = await db.select(db.budgetCategories).get();
    expect(all.where((row) => row.deletedAt == null), hasLength(2));
    expect(
      all.where((row) => row.deletedAt == null).map((row) => row.category),
      containsAll(['Belanja', 'Kopi']),
    );
  });

  test('hapus lunak menghilangkan anggaran dan kategorinya', () async {
    final id = await budgets.save(
      title: 'Anggaran Uji',
      categories: const ['Makan'],
      period: BudgetPeriod.weekly,
      amount: 300000,
    );

    await budgets.softDelete(id);

    expect(await budgets.watchProgress(today: '2026-12-04').first, isEmpty);
    final row = await (db.select(
      db.budgets,
    )..where((row) => row.id.equals(id))).getSingle();
    expect(row.deletedAt, isNotNull);
    final categories = await db.select(db.budgetCategories).get();
    expect(categories.single.deletedAt, isNotNull);
  });

  test('judul kosong ditolak', () async {
    await expectLater(
      budgets.save(
        title: '   ',
        categories: const ['Makan'],
        period: BudgetPeriod.weekly,
        amount: 300000,
      ),
      throwsArgumentError,
    );
    expect(await db.select(db.budgets).get(), isEmpty);
  });

  test('pilihan kategori menggabungkan saran dan transaksi', () async {
    await addExpense(amount: 10000, date: '2026-12-04', category: 'Kopi');
    await transactions.createSimple(
      kind: TxKind.income,
      amount: 100000,
      walletId: cashId,
      title: 'Gaji',
      category: 'Gaji',
      date: '2026-12-04',
    );
    await budgets.save(
      title: 'Anggaran Uji',
      categories: const ['Transportasi'],
      period: BudgetPeriod.weekly,
      amount: 500000,
    );

    final options = await budgets.watchCategoryOptions().first;

    expect(options, contains('Kopi'));
    expect(options, contains('Transportasi'));
    expect(options, isNot(contains('Gaji')));
  });
}
