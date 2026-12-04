import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pencatatan_keuangan/core/dates.dart';
import 'package:pencatatan_keuangan/data/db/app_database.dart';
import 'package:pencatatan_keuangan/data/providers.dart';
import 'package:pencatatan_keuangan/domain/report_range.dart';
import 'package:pencatatan_keuangan/domain/report_rules.dart';
import 'package:pencatatan_keuangan/features/reports/report_detail_screen.dart';
import 'package:pencatatan_keuangan/features/reports/report_screen.dart';

void main() {
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    // Paksa skema dan rekening bawaan selesai dibuat sebelum layar dipasang.
    await db.select(db.wallets).get();
  });

  tearDown(() => db.close());

  testWidgets('ikon Rekap Detail membuka rincian siklus berjalan', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          // Lonceng notifikasi punya jajak pendapat 15 detik; test ini tidak
          // menguji lonceng, jadi ganti dengan nilai tetap agar tidak ada timer
          // yang tertinggal.
          pendingNotificationCountProvider.overrideWith(
            (ref) => Stream.value(0),
          ),
        ],
        child: const MaterialApp(home: ReportScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_report_detail')));
    await tester.pumpAndSettle();

    expect(find.byType(ReportDetailScreen), findsOneWidget);

    final range = ReportRange.cycleOf(
      AppDate.today(),
      ReportRules.defaultStartDay,
    );
    expect(find.text(range.label), findsOneWidget);

    // Biarkan stream drift dibatalkan sebelum basis data ditutup.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
