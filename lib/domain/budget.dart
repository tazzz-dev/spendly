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
    required this.title,
    required this.categories,
    required this.period,
    required this.amount,
    required this.warnPercent,
  });

  final String id;

  /// Judul bebas yang ditampilkan di kartu dan halaman riwayat.
  final String title;

  /// Kategori yang dijumlahkan terhadap satu batas. Tidak kosong.
  final List<String> categories;

  final BudgetPeriod period;

  /// Batas pengeluaran dalam rupiah utuh, selalu > 0.
  final int amount;

  /// Ambang peringatan, 1–100. Bawaan tabel 80.
  final int warnPercent;

  /// Judul untuk UI; jatuh ke daftar kategori bila data lama kosong.
  String get displayTitle {
    final value = title.trim();
    return value.isEmpty ? label : value;
  }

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

/// Satu pengeluaran yang masuk hitungan sebuah anggaran.
///
/// [amount] selalu positif (nilai absolut baris `expense` yang bertanda
/// negatif di tabel transaksi). [date] dan [time] memakai bentuk penyimpanan
/// `YYYY-MM-DD` dan `HH:MM`; layar yang memformatnya.
class BudgetLine {
  const BudgetLine({
    required this.id,
    required this.amount,
    required this.date,
    this.title,
    this.category,
    this.time,
  });

  final String id;
  final int amount;
  final String date;
  final String? title;
  final String? category;
  final String? time;

  /// Judul transaksi; bila kosong, pakai kategori supaya baris tidak hampa.
  String get displayTitle {
    final name = title?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final fallback = category?.trim() ?? '';
    return fallback.isEmpty ? 'Tanpa judul' : fallback;
  }
}

/// Transaksi satu periode anggaran, untuk kartu riwayat per periode.
class BudgetPeriodGroup {
  const BudgetPeriodGroup({required this.range, required this.lines});

  final BudgetRange range;
  final List<BudgetLine> lines;

  int get total => lines.fold(0, (sum, line) => sum + line.amount);
}

/// Kelompokkan transaksi per periode [period] lalu urutkan periode terbaru
/// di atas. Periode tanpa transaksi tidak menghasilkan grup.
List<BudgetPeriodGroup> groupBudgetLinesByPeriod(
  Iterable<BudgetLine> lines,
  BudgetPeriod period,
) {
  final grouped = <String, List<BudgetLine>>{};
  final ranges = <String, BudgetRange>{};
  for (final line in lines) {
    final range = period.rangeFor(line.date);
    ranges[range.start] = range;
    grouped.putIfAbsent(range.start, () => []).add(line);
  }
  final keys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final key in keys)
      BudgetPeriodGroup(
        range: ranges[key]!,
        lines: grouped[key]!
          ..sort((a, b) {
            final byDate = b.date.compareTo(a.date);
            if (byDate != 0) return byDate;
            return (b.time ?? '').compareTo(a.time ?? '');
          }),
      ),
  ];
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
