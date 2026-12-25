import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../core/dates.dart';
import '../domain/budget.dart';
import 'db/app_database.dart';

/// Gerbang tunggal ke tabel `budgets`, kategori jamaknya, dan pemakaiannya.
///
/// Satu anggaran boleh mencakup beberapa kategori. Kategori hanya boleh masuk
/// satu anggaran aktif supaya pengeluaran yang sama tidak dihitung dua kali di
/// dua kartu; pengecekan itu dilakukan di sini.
class BudgetRepository {
  BudgetRepository(this._db);

  final AppDatabase _db;

  static const Uuid _uuid = Uuid();

  /// Pemisah kategori di hasil `GROUP_CONCAT`. Karakter kontrol tidak mungkin
  /// muncul di nama kategori yang diketik pengguna.
  static const String _categorySeparator = '\u001F';

  /// Anggaran aktif beserta pemakaian pada periode yang memuat [today].
  ///
  /// [today] hanya dipakai test; aplikasi selalu memakai hari ini.
  ///
  /// Hanya transaksi `expense` yang dihitung. Pindah saldo dan koreksi saldo
  /// bukan pengeluaran (SPEC M-2), dan baris cermin hutang sudah diwakili entri
  /// hutangnya sendiri (SPEC INV-6). Kategori dicocokkan tanpa membedakan
  /// huruf besar/kecil dan spasi tepi.
  Stream<List<BudgetProgress>> watchProgress({String? today}) {
    final day = today ?? AppDate.today();
    final week = BudgetRange.weekOf(day);
    final month = BudgetRange.monthOf(day);
    final overallStart = week.start.compareTo(month.start) <= 0
        ? week.start
        : month.start;
    final overallEnd = week.end.compareTo(month.end) >= 0
        ? week.end
        : month.end;

    return _db
        .customSelect(
          '''
      SELECT b.id AS id,
             b.title AS title,
             b.period AS period,
             b.amount AS amount,
             b.warn_percent AS warn_percent,
             (
               SELECT GROUP_CONCAT(bc2.category, char(31))
               FROM budget_categories bc2
               WHERE bc2.budget_id = b.id
                 AND bc2.deleted_at IS NULL
             ) AS categories,
             COALESCE(SUM(CASE
               WHEN b.period = 'weekly'
                    AND t.date BETWEEN ? AND ? THEN -t.amount
               WHEN b.period = 'monthly'
                    AND t.date BETWEEN ? AND ? THEN -t.amount
               ELSE 0
             END), 0) AS spent
      FROM budgets b
      LEFT JOIN budget_categories bc
             ON bc.budget_id = b.id
            AND bc.deleted_at IS NULL
      LEFT JOIN transactions t
             ON LOWER(TRIM(t.category)) = LOWER(TRIM(bc.category))
            AND t.deleted_at IS NULL
            AND t.kind = 'expense'
            AND t.debt_entry_id IS NULL
            AND t.date BETWEEN ? AND ?
      WHERE b.deleted_at IS NULL
      GROUP BY b.id
      ORDER BY b.created_at ASC
      ''',
          variables: [
            Variable<String>(week.start),
            Variable<String>(week.end),
            Variable<String>(month.start),
            Variable<String>(month.end),
            Variable<String>(overallStart),
            Variable<String>(overallEnd),
          ],
          readsFrom: {_db.budgets, _db.budgetCategories, _db.transactions},
        )
        .watch()
        .map(
          (rows) => rows
              .map((row) {
                final period = BudgetPeriod.fromStorage(
                  row.read<String>('period'),
                );
                final rawCategories = row.read<String?>('categories') ?? '';
                final categories =
                    rawCategories.isEmpty
                          ? const <String>[]
                          : rawCategories.split(_categorySeparator)
                      ..sort();
                return BudgetProgress(
                  budget: CategoryBudget(
                    id: row.read<String>('id'),
                    title: row.read<String>('title'),
                    categories: categories,
                    period: period,
                    amount: row.read<int>('amount'),
                    warnPercent: row.read<int>('warn_percent'),
                  ),
                  spent: row.read<int>('spent'),
                  range: period.rangeFor(day),
                );
              })
              .toList(growable: false),
        );
  }

  /// Seluruh pengeluaran yang masuk hitungan [budgetId], lintas periode.
  ///
  /// Aturan baris sama dengan [watchProgress]: hanya `expense`, bukan baris
  /// cermin hutang, kategori dicocokkan tanpa membedakan huruf besar/kecil dan
  /// spasi tepi. Pengelompokan periode dilakukan pemanggil.
  Stream<List<BudgetLine>> watchExpenseHistory(String budgetId) {
    return _db
        .customSelect(
          '''
      SELECT DISTINCT t.id AS id,
             t.title AS title,
             t.category AS category,
             -t.amount AS amount,
             t.date AS date,
             t.time AS time
      FROM budget_categories bc
      JOIN transactions t
        ON LOWER(TRIM(t.category)) = LOWER(TRIM(bc.category))
      WHERE bc.budget_id = ?
        AND bc.deleted_at IS NULL
        AND t.deleted_at IS NULL
        AND t.kind = 'expense'
        AND t.debt_entry_id IS NULL
      ORDER BY t.date DESC,
               COALESCE(NULLIF(t.time, ''), '') DESC,
               t.created_at DESC
      ''',
          variables: [Variable<String>(budgetId)],
          readsFrom: {_db.budgetCategories, _db.transactions},
        )
        .watch()
        .map(
          (rows) => rows
              .map(
                (row) => BudgetLine(
                  id: row.read<String>('id'),
                  amount: row.read<int>('amount'),
                  date: row.read<String>('date'),
                  title: row.read<String?>('title'),
                  category: row.read<String?>('category'),
                  time: row.read<String?>('time'),
                ),
              )
              .toList(growable: false),
        );
  }

  /// Nama kategori yang pernah dipakai atau sudah punya anggaran.
  ///
  /// Dipakai sebagai pilihan di form. Pengguna tetap boleh mengetik kategori
  /// baru; kategori transaksi adalah teks bebas (SPEC C-1).
  Stream<List<String>> watchCategoryOptions() {
    return _db
        .customSelect(
          '''
      SELECT name FROM (
        SELECT name FROM suggestions
        WHERE type = 'category'
          AND kind = 'expense'
          AND TRIM(name) <> ''
        UNION
        SELECT category AS name FROM transactions
        WHERE deleted_at IS NULL
          AND kind = 'expense'
          AND debt_entry_id IS NULL
          AND category IS NOT NULL
          AND TRIM(category) <> ''
        UNION
        SELECT category AS name FROM budget_categories
        WHERE deleted_at IS NULL
          AND TRIM(category) <> ''
      )
      ORDER BY name COLLATE NOCASE ASC
      ''',
          readsFrom: {_db.suggestions, _db.transactions, _db.budgetCategories},
        )
        .watch()
        .map(
          (rows) => rows
              .map((row) => row.read<String>('name'))
              .toList(growable: false),
        );
  }

  /// Menyimpan anggaran baru atau mengubah yang sudah ada.
  ///
  /// [title] wajib berisi teks; [categories] wajib berisi minimal satu nama.
  /// Bila salah satu kategori sudah dipakai anggaran aktif lain (selain [id]),
  /// [BudgetCategoryConflict] dilempar agar pemakaian tidak dihitung dua kali.
  Future<String> save({
    String? id,
    required String title,
    required List<String> categories,
    required BudgetPeriod period,
    required int amount,
    int warnPercent = 80,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Judul wajib diisi.');
    }
    final names = _normalizeCategories(categories);
    if (names.isEmpty) {
      throw ArgumentError.value(
        categories,
        'categories',
        'Pilih minimal satu kategori.',
      );
    }
    if (amount <= 0) {
      throw ArgumentError.value(
        amount,
        'amount',
        'Nominal harus lebih dari 0.',
      );
    }

    final editing = id != null && id.isNotEmpty;
    await _ensureCategoriesFree(names, excludingId: editing ? id : null);

    final warn = warnPercent < 1
        ? 1
        : warnPercent > 100
        ? 100
        : warnPercent;
    final now = DateTime.now().millisecondsSinceEpoch;
    final budgetId = editing ? id : _uuid.v4();
    final summary = names.join(', ');

    await _db.transaction(() async {
      if (editing) {
        await (_db.update(
          _db.budgets,
        )..where((row) => row.id.equals(budgetId))).write(
          BudgetsCompanion(
            title: Value(cleanTitle),
            category: Value(summary),
            period: Value(period.storageValue),
            amount: Value(amount),
            warnPercent: Value(warn),
            updatedAt: Value(now),
          ),
        );
      } else {
        await _db
            .into(_db.budgets)
            .insert(
              BudgetsCompanion.insert(
                id: budgetId,
                title: cleanTitle,
                category: summary,
                period: period.storageValue,
                amount: amount,
                warnPercent: Value(warn),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      // Ganti seluruh kategori dalam satu transaksi. Baris lama dihapus lunak
      // supaya sinkronisasi tetap melihat riwayatnya.
      await (_db.update(_db.budgetCategories)..where(
            (row) => row.budgetId.equals(budgetId) & row.deletedAt.isNull(),
          ))
          .write(
            BudgetCategoriesCompanion(
              deletedAt: Value(now),
              updatedAt: Value(now),
            ),
          );

      for (final name in names) {
        await _db
            .into(_db.budgetCategories)
            .insert(
              BudgetCategoriesCompanion.insert(
                id: _uuid.v4(),
                budgetId: budgetId,
                category: name,
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
    });

    return budgetId;
  }

  /// Hapus lunak anggaran beserta kategorinya.
  Future<void> softDelete(String id) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction(() async {
      await (_db.update(_db.budgets)..where((row) => row.id.equals(id))).write(
        BudgetsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await (_db.update(_db.budgetCategories)
            ..where((row) => row.budgetId.equals(id) & row.deletedAt.isNull()))
          .write(
            BudgetCategoriesCompanion(
              deletedAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    });
  }

  static List<String> _normalizeCategories(Iterable<String> categories) {
    final names = <String>[];
    final seen = <String>{};
    for (final raw in categories) {
      final name = raw.trim();
      if (name.isEmpty) continue;
      final key = name.toLowerCase();
      if (!seen.add(key)) continue;
      names.add(name);
    }
    names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return names;
  }

  /// Memastikan tidak ada kategori yang sudah dipakai anggaran aktif lain.
  Future<void> _ensureCategoriesFree(
    List<String> names, {
    String? excludingId,
  }) async {
    // Kedua sisi diturunkan di SQLite. Tanpa ini nama kategori berhuruf
    // besar dari UI (mis. "Belanja") lolos dari pemeriksaan karena hanya
    // kolom yang di-LOWER.
    final placeholders = List.filled(
      names.length,
      'LOWER(TRIM(?))',
    ).join(', ');
    final variables = <Variable<Object>>[
      if (excludingId != null) Variable<String>(excludingId),
      for (final name in names) Variable<String>(name),
    ];
    final rows = await _db
        .customSelect(
          '''
      SELECT bc.category AS category
      FROM budget_categories bc
      JOIN budgets b ON b.id = bc.budget_id
      WHERE bc.deleted_at IS NULL
        AND b.deleted_at IS NULL
        ${excludingId == null ? '' : 'AND b.id <> ?'}
        AND LOWER(TRIM(bc.category)) IN ($placeholders)
      ''',
          variables: variables,
          readsFrom: {_db.budgets, _db.budgetCategories},
        )
        .get();

    if (rows.isEmpty) return;
    final conflicts =
        rows.map((row) => row.read<String>('category')).toSet().toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    throw BudgetCategoryConflict(conflicts);
  }
}
