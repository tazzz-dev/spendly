import '../domain/report_range.dart';
import '../domain/report_rules.dart';
import 'db/app_database.dart';

/// Membaca dan menyimpan setelan rekap dari tabel `app_settings`.
///
/// Hanya dua kunci yang dikelola di sini (SPEC L-7). Setelan lain aplikasi
/// nanti memakai tabel yang sama dengan kunci masing-masing.
class ReportSettingsRepository {
  ReportSettingsRepository(this._db);

  final AppDatabase _db;

  static const List<String> _keys = [
    ReportRules.settingStartDay,
    ReportRules.settingAccumulate,
    ReportRules.settingIncomeStart,
    ReportRules.settingIncomeEnd,
    ReportRules.settingExpenseStart,
    ReportRules.settingExpenseEnd,
    ReportRules.settingPageSize,
  ];

  /// Memancarkan setelan setiap kali tersimpan, sehingga seluruh layar rekap
  /// ikut berubah begitu Konfigurasi Rekap disimpan.
  Stream<ReportConfig> watch() {
    return (_db.select(
      _db.appSettings,
    )..where((row) => row.key.isIn(_keys))).watch().map(_toConfig);
  }

  Future<ReportConfig> read() async {
    final rows = await (_db.select(
      _db.appSettings,
    )..where((row) => row.key.isIn(_keys))).get();
    return _toConfig(rows);
  }

  Future<void> save(ReportConfig config) async {
    await _write(
      ReportRules.settingStartDay,
      '${clampStartDay(config.startDay)}',
    );
    await _write(
      ReportRules.settingAccumulate,
      config.accumulateBalance ? 'true' : 'false',
    );
    await _write(ReportRules.settingIncomeStart, '${config.incomeStart}');
    await _write(ReportRules.settingIncomeEnd, '${config.incomeEnd}');
    await _write(ReportRules.settingExpenseStart, '${config.expenseStart}');
    await _write(ReportRules.settingExpenseEnd, '${config.expenseEnd}');
    await _write(
      ReportRules.settingPageSize,
      '${ReportRules.clampPageSize(config.pageSize)}',
    );
  }

  Future<void> _write(String key, String value) {
    return _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }

  ReportConfig _toConfig(List<AppSetting> rows) {
    var startDay = ReportRules.defaultStartDay;
    var accumulate = ReportRules.defaultAccumulate;
    var incomeStart = ReportRules.defaultIncomeStart;
    var incomeEnd = ReportRules.defaultIncomeEnd;
    var expenseStart = ReportRules.defaultExpenseStart;
    var expenseEnd = ReportRules.defaultExpenseEnd;
    var pageSize = ReportRules.defaultPageSize;

    for (final row in rows) {
      switch (row.key) {
        case ReportRules.settingStartDay:
          startDay = clampStartDay(
            int.tryParse(row.value) ?? ReportRules.defaultStartDay,
          );
        case ReportRules.settingAccumulate:
          accumulate = row.value == 'true';
        case ReportRules.settingIncomeStart:
          incomeStart = ReportRules.clampWeekday(
            int.tryParse(row.value) ?? ReportRules.defaultIncomeStart,
            fallback: ReportRules.defaultIncomeStart,
          );
        case ReportRules.settingIncomeEnd:
          incomeEnd = ReportRules.clampWeekday(
            int.tryParse(row.value) ?? ReportRules.defaultIncomeEnd,
            fallback: ReportRules.defaultIncomeEnd,
          );
        case ReportRules.settingExpenseStart:
          expenseStart = ReportRules.clampWeekday(
            int.tryParse(row.value) ?? ReportRules.defaultExpenseStart,
            fallback: ReportRules.defaultExpenseStart,
          );
        case ReportRules.settingExpenseEnd:
          expenseEnd = ReportRules.clampWeekday(
            int.tryParse(row.value) ?? ReportRules.defaultExpenseEnd,
            fallback: ReportRules.defaultExpenseEnd,
          );
        case ReportRules.settingPageSize:
          pageSize = ReportRules.clampPageSize(
            int.tryParse(row.value) ?? ReportRules.defaultPageSize,
          );
      }
    }

    return ReportConfig(
      startDay: startDay,
      accumulateBalance: accumulate,
      incomeStart: incomeStart,
      incomeEnd: incomeEnd,
      expenseStart: expenseStart,
      expenseEnd: expenseEnd,
      pageSize: pageSize,
    );
  }
}
