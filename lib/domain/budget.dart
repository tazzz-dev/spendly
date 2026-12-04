import 'package:intl/intl.dart';

import '../core/dates.dart';

/// Periode anggaran yang berulang.
///
/// Nilai [storageValue] masuk ke kolom `budgets.period` dan tidak boleh
/// berubah. Mingguan selalu mulai Senin, mengikuti kebiasaan kalender
/// Indonesia; bulanan mengikuti bulan kalender.
enum BudgetPeriod {
  weekly('weekly', 'Mingguan'),
  monthly('monthly', 'Bulanan');

  const BudgetPeriod(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static BudgetPeriod fromStorage(String value) => values.firstWhere(
    (period) => period.storageValue == value,
    orElse: () =>
        throw ArgumentError('Periode anggaran tidak dikenal: "$value"'),
  );

  /// Rentang periode yang memuat [dateKey].
  BudgetRange rangeFor(String dateKey) => switch (this) {
    BudgetPeriod.weekly => BudgetRange.weekOf(dateKey),
    BudgetPeriod.monthly => BudgetRange.monthOf(dateKey),
  };
}

/// Rentang tanggal anggaran, inklusif di kedua ujung.
///
/// Sama seperti [ReportRange], tanggal disimpan sebagai teks `YYYY-MM-DD`
/// sehingga perbandingan tidak terpengaruh zona waktu.
class BudgetRange {
  const BudgetRange({required this.start, required this.end});

  final String start;
  final String end;

  /// Senin sampai Minggu yang memuat [dateKey].
  factory BudgetRange.weekOf(String dateKey) {
    final date = AppDate.parseKey(dateKey);
    final start = DateTime(
      date.year,
      date.month,
      date.day - (date.weekday - DateTime.monday),
    );
    final end = DateTime(start.year, start.month, start.day + 6);
    return BudgetRange(start: AppDate.key(start), end: AppDate.key(end));
  }

  /// Tanggal 1 sampai akhir bulan yang memuat [dateKey].
  factory BudgetRange.monthOf(String dateKey) => BudgetRange(
    start: AppDate.firstDayOfMonth(dateKey),
    end: AppDate.lastDayOfMonth(dateKey),
  );

  bool contains(String dateKey) =>
      dateKey.compareTo(start) >= 0 && dateKey.compareTo(end) <= 0;

  /// `30 Nov – 6 Des 2026` atau `1–31 Des 2026`.
  String get label {
    final from = AppDate.parseKey(start);
    final to = AppDate.parseKey(end);
    final sameMonth = from.year == to.year && from.month == to.month;
    final sameYear = from.year == to.year;

    if (sameMonth) {
      return '${from.day}–${to.day} ${_month.format(to)}';
    }
    if (sameYear) {
      return '${_dayMonth.format(from)} – ${_dayMonthYear.format(to)}';
    }
    return '${_dayMonthYear.format(from)} – ${_dayMonthYear.format(to)}';
  }

  static final DateFormat _month = DateFormat('MMM yyyy', 'id_ID');
  static final DateFormat _dayMonth = DateFormat('d MMM', 'id_ID');
  static final DateFormat _dayMonthYear = DateFormat('d MMM yyyy', 'id_ID');

  @override
  bool operator ==(Object other) =>
      other is BudgetRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => '$start..$end';
}

/// Anggaran yang mencakup satu atau beberapa kategori.
class CategoryBudget {
  const CategoryBudget({
    required this.id,
    required this.categories,
    required this.period,
    required this.amount,
    required this.warnPercent,
  });

  final String id;

  /// Kategori yang dijumlahkan terhadap satu batas. Tidak kosong.
  final List<String> categories;

  final BudgetPeriod period;

  /// Batas pengeluaran dalam rupiah utuh, selalu > 0.
  final int amount;

  /// Ambang peringatan, 1–100. Bawaan tabel 80.
  final int warnPercent;

  /// Label ringkas untuk kartu, mis. `Makan + Transportasi`.
  String get label => categories.join(' + ');
}

/// Kategori yang sudah dipakai anggaran lain.
///
/// Satu kategori hanya boleh masuk satu anggaran aktif supaya pengeluaran yang
/// sama tidak dihitung dua kali di dua kartu.
class BudgetCategoryConflict implements Exception {
  const BudgetCategoryConflict(this.categories);

  final List<String> categories;

  String get message =>
      'Kategori sudah dipakai anggaran lain: ${categories.join(', ')}.';

  @override
  String toString() => message;
}

/// Anggaran beserta pemakaiannya pada periode berjalan.
class BudgetProgress {
  const BudgetProgress({
    required this.budget,
    required this.spent,
    required this.range,
  });

  final CategoryBudget budget;

  /// Total pengeluaran kategori ini pada [range], selalu ≥ 0.
  final int spent;

  final BudgetRange range;

  /// Sisa anggaran. Negatif berarti sudah melewati batas.
  int get remaining => budget.amount - spent;

  bool get isOver => spent > budget.amount;

  /// Pemakaian mentah, bisa lebih dari 1.0. Dipakai untuk warna/peringatan.
  double get usage => budget.amount <= 0 ? 0 : spent / budget.amount;

  /// Nilai untuk bilah progres, dibatasi 0.0–1.0.
  double get progress => usage.clamp(0.0, 1.0);

  /// Sudah mencapai ambang peringatan tetapi belum melewati batas.
  bool get isWarning =>
      !isOver && usage >= (budget.warnPercent / 100).clamp(0.0, 1.0);
}
