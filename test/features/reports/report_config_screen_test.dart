import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pencatatan_keuangan/data/db/app_database.dart';
import 'package:pencatatan_keuangan/data/providers.dart';
import 'package:pencatatan_keuangan/domain/report_rules.dart';
import 'package:pencatatan_keuangan/features/reports/report_config_screen.dart';

void main() {
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.select(db.wallets).get();
  });

  tearDown(() => db.close());

  Future<void> pumpConfig(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: ReportConfigScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<Map<String, String>> storedSettings() async {
    final rows = await db.select(db.appSettings).get();
    return {for (final row in rows) row.key: row.value};
  }

  testWidgets('menyimpan jumlah per halaman tanpa mengubah setelan lain', (
    tester,
  ) async {
    // Setelan jendela Custom dan tanggal mulai sudah ada sebelumnya.
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: ReportRules.settingIncomeStart,
            value: '3',
          ),
        );
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: ReportRules.settingStartDay,
            value: '25',
          ),
        );

    await pumpConfig(tester);

    try {
      await tester.tap(find.text('10'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

      final settings = await storedSettings();
      expect(settings[ReportRules.settingPageSize], '10');
      expect(settings[ReportRules.settingIncomeStart], '3');
      expect(settings[ReportRules.settingStartDay], '25');
    } finally {
      // Biarkan stream drift dibatalkan sebelum basis data ditutup.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    }
  });
}
