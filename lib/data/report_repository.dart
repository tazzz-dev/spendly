import 'package:drift/drift.dart';

import '../domain/daily_totals.dart';
import '../domain/report_breakdown.dart';
import '../domain/report_range.dart';
import '../domain/tx_kind.dart';
import 'db/app_database.dart';

/// Seluruh pembacaan rekap lewat sini.
///
/// Rekap **tidak menulis** transaksi apa pun; ia hanya membaca. Karena itu
/// lapisan ini tipis: mengerutkan data di SQL sebisa mungkin, lalu menyerahkan
/// seluruh perhitungan ke `domain/`. Lihat RENCANA-BUILD §2.
class ReportRepository {
  ReportRepository(this._db);

  final AppDatabase _db;


  /// Total mutasi per hari, sudah menggabungkan transaksi dan entri hutang.
  ///
  /// Satu baris per hari. Inilah sumber tunggal seluruh rekap, sehingga tab
  /// Realtime, Bulanan, kustom, dan Tren Aset memakai angka yang sama persis.
  ///
  /// Baris transaksi yang lahir dari entri hutang (`debt_entry_id` terisi)
  /// **tidak** dihitung sebagai pemasukan atau pengeluaran; mutasinya sudah
  /// terwakili oleh entri hutangnya sendiri. Tanpa penyaringan ini, satu
  /// pembayaran hutang akan terhitung dua kali. SPEC INV-6.
  Stream<List<DailyTotals>> watchDailyTotals() {
    return _db
        .customSelect(
          '''
      SELECT d.date AS date,
             COALESCE(t.income, 0) AS income,
             COALESCE(t.expense, 0) AS expense,
             COALESCE(t.correction, 0) AS correction,
             COALESCE(e.debt, 0) AS debt
      FROM (
        SELECT date FROM transactions WHERE deleted_at IS NULL
        UNION
        SELECT date FROM debt_entries WHERE deleted_at IS NULL
      ) d
      LEFT JOIN (
        SELECT date,
               SUM(CASE WHEN kind = 'income' AND debt_entry_id IS NULL
                        THEN amount ELSE 0 END) AS income,
               SUM(CASE WHEN kind = 'expense' AND debt_entry_id IS NULL
                        THEN -amount ELSE 0 END) AS expense,
               SUM(CASE WHEN kind = 'correction' THEN amount ELSE 0 END)
                        AS correction
        FROM transactions
        WHERE deleted_at IS NULL
        GROUP BY date
      ) t ON t.date = d.date
      LEFT JOIN (
        SELECT date, SUM(amount) AS debt
        FROM debt_entries
        WHERE deleted_at IS NULL
        GROUP BY date
      ) e ON e.date = d.date
      ORDER BY d.date ASC
      ''',
          readsFrom: {_db.transactions, _db.debtEntries},
        )
        .watch()
        .map(
          (rows) => rows
              .map(
                (row) => DailyTotals(
                  date: row.read<String>('date'),
                  income: row.read<int>('income'),
                  expense: row.read<int>('expense'),
                  correction: row.read<int>('correction'),
                  debt: row.read<int>('debt'),
                ),
              )
              .toList(growable: false),
        );
  }

  /// Baris pemasukan dan pengeluaran dalam satu rentang, untuk rincian.
  ///
  /// Pindah saldo tidak punya judul maupun kategori, dan koreksi saldo bukan
  /// pemasukan/pengeluaran, jadi keduanya tidak ikut. SPEC L-3 dan INV-6.
  Stream<List<ReportLine>> watchLines(ReportRange range) {
    return _db
        .customSelect(
          '''
      SELECT t.kind AS kind,
             t.title AS title,
             t.category AS category,
             t.amount AS amount,
             t.date AS date
      FROM transactions t
      WHERE t.deleted_at IS NULL
        AND t.date BETWEEN ? AND ?
        AND t.kind IN ('income', 'expense')
        AND t.debt_entry_id IS NULL
      ORDER BY t.amount DESC
      ''',
          variables: [
            Variable<String>(range.start),
            Variable<String>(range.end),
          ],
          readsFrom: {_db.transactions},
        )
        .watch()
        .map(
          (rows) => rows
              .map(
                (row) => ReportLine(
                  kind: TxKind.fromStorage(row.read<String>('kind')),
                  title: row.read<String?>('title'),
                  category: row.read<String?>('category'),
                  amount: row.read<int>('amount'),
                  date: row.read<String>('date'),
                ),
              )
              .toList(growable: false),
        );
  }
}
