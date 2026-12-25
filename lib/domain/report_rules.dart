// Aturan rekap yang murni: setelan, batas, dan pesan validasi.
// Sengaja tanpa import, supaya ringan dan bisa dipakai di mana saja.
// Rujukan kode mengacu ke docs/SPEC.md.

/// Setelan rekap, disimpan di tabel `app_settings` (kunci-nilai).
///
/// SPEC L-7: halaman "Konfigurasi Rekap" hanya punya **dua** setelan, Tanggal
/// Mulai dan Saldo Akumulasi.
class ReportConfig {
  const ReportConfig({
    this.startDay = ReportRules.defaultStartDay,
    this.accumulateBalance = ReportRules.defaultAccumulate,
    this.incomeStart = ReportRules.defaultIncomeStart,
    this.incomeEnd = ReportRules.defaultIncomeEnd,
    this.expenseStart = ReportRules.defaultExpenseStart,
    this.expenseEnd = ReportRules.defaultExpenseEnd,
    this.pageSize = ReportRules.defaultPageSize,
  });

  /// Hari dimulainya periode rekap. SPEC L-7b.
  final int startDay;

  /// Bila menyala, Saldo Awal dihitung dari seluruh pergerakan sebelum rentang.
  /// SPEC L-9.
  final bool accumulateBalance;

  /// Hari pertama jendela dana tab Custom, 1 = Senin … 7 = Minggu.
  final int incomeStart;
  final int incomeEnd;

  /// Hari pertama jendela pengeluaran tab Custom.
  final int expenseStart;
  final int expenseEnd;

  /// Banyak kartu per halaman di tab Custom dan riwayat anggaran.
  final int pageSize;

  ReportConfig copyWith({
    int? startDay,
    bool? accumulateBalance,
    int? incomeStart,
    int? incomeEnd,
    int? expenseStart,
    int? expenseEnd,
    int? pageSize,
  }) => ReportConfig(
    startDay: startDay ?? this.startDay,
    accumulateBalance: accumulateBalance ?? this.accumulateBalance,
    incomeStart: incomeStart ?? this.incomeStart,
    incomeEnd: incomeEnd ?? this.incomeEnd,
    expenseStart: expenseStart ?? this.expenseStart,
    expenseEnd: expenseEnd ?? this.expenseEnd,
    pageSize: pageSize ?? this.pageSize,
  );

  @override
  bool operator ==(Object other) =>
      other is ReportConfig &&
      other.startDay == startDay &&
      other.accumulateBalance == accumulateBalance &&
      other.incomeStart == incomeStart &&
      other.incomeEnd == incomeEnd &&
      other.expenseStart == expenseStart &&
      other.expenseEnd == expenseEnd &&
      other.pageSize == pageSize;

  @override
  int get hashCode => Object.hash(
    startDay,
    accumulateBalance,
    incomeStart,
    incomeEnd,
    expenseStart,
    expenseEnd,
    pageSize,
  );

  @override
  String toString() =>
      'ReportConfig(startDay: $startDay, accumulate: $accumulateBalance, '
      'income: $incomeStart–$incomeEnd, expense: $expenseStart–$expenseEnd, '
      'pageSize: $pageSize)';
}

/// Aturan tetap modul Rekap.
class ReportRules {
  const ReportRules._();

  /// SPEC L-7: nilai bawaan Tanggal Mulai.
  static const int defaultStartDay = 1;

  /// Hari mulai dibatasi 1–28. Di atas 28 tidak ada di semua bulan, sehingga
  /// siklus bisa terlewat atau tumpang tindih.
  static const int minStartDay = 1;
  static const int maxStartDay = 28;

  /// SPEC L-7: Saldo Akumulasi bawaan **mati**.
  static const bool defaultAccumulate = false;

  /// Jendela bawaan tab Custom: dana Jumat–Kamis, pengeluaran Senin–Minggu.
  /// 1 = Senin … 7 = Minggu.
  static const int defaultIncomeStart = 5;
  static const int defaultIncomeEnd = 4;
  static const int defaultExpenseStart = 1;
  static const int defaultExpenseEnd = 7;

  /// Hari dalam minggu selalu 1–7; nilai lain jatuh ke bawaan terkait.
  static int clampWeekday(int value, {required int fallback}) =>
      value < 1 || value > 7 ? fallback : value;

  /// Pilihan jumlah kartu per halaman. SPEC L-20.
  static const List<int> pageSizes = [10, 25, 50];

  /// SPEC L-20: bawaan 25 kartu per halaman.
  static const int defaultPageSize = 25;

  /// Nilai di luar pilihan jatuh ke [defaultPageSize].
  static int clampPageSize(int value) =>
      pageSizes.contains(value) ? value : defaultPageSize;

  /// Berapa kategori atau judul yang ditampilkan utuh sebelum sisanya
  /// digabung menjadi baris "Lainnya". SPEC L-4.
  static const int breakdownLimit = 7;

  /// SPEC L-4: baris pengelompokan sisa.
  static const String expenseOtherLabel = 'Pengeluaran Lainnya';
  static const String incomeOtherLabel = 'Pemasukan Lainnya';

  /// Judul atau kategori yang kosong tetap ditampilkan, dengan sebutan ini.
  static const String noCategoryLabel = 'Tanpa Kategori';
  static const String noTitleLabel = 'Tanpa Judul';

  /// Kunci setelan di tabel `app_settings`.
  static const String settingStartDay = 'report.start_day';
  static const String settingAccumulate = 'report.accumulate_balance';
  static const String settingIncomeStart = 'report.income_start';
  static const String settingIncomeEnd = 'report.income_end';
  static const String settingExpenseStart = 'report.expense_start';
  static const String settingExpenseEnd = 'report.expense_end';
  static const String settingPageSize = 'report.page_size';
}
