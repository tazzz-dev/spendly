import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pencatatan_keuangan/core/dates.dart';
import 'package:pencatatan_keuangan/data/db/app_database.dart';
import 'package:pencatatan_keuangan/core/money.dart';
import 'package:pencatatan_keuangan/data/providers.dart';
import 'package:pencatatan_keuangan/domain/daily_totals.dart';
import 'package:pencatatan_keuangan/domain/report_breakdown.dart';
import 'package:pencatatan_keuangan/domain/report_range.dart';
import 'package:pencatatan_keuangan/domain/report_rules.dart';
import 'package:pencatatan_keuangan/domain/report_window.dart';
import 'package:pencatatan_keuangan/domain/tx_kind.dart';
import 'package:pencatatan_keuangan/features/reports/report_detail_screen.dart';
import 'package:pencatatan_keuangan/features/reports/report_screen.dart';
import 'package:pencatatan_keuangan/features/reports/window_report_screen.dart';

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

  testWidgets('tab Custom membandingkan dana dengan pengeluaran siklus', (
    tester,
  ) async {
    // Tanggal diturunkan dari siklus pengeluaran berjalan (Senin–Minggu),
    // supaya test tidak bergantung pada hari saat dijalankan.
    final cycle = const WeekdayWindow(
      start: 1,
      end: 7,
    ).rangeFor(AppDate.today());
    final friday = AppDate.shift(cycle.start, 4);
    final days = [
      DailyTotals(date: cycle.start, income: 100000, expense: 60000),
      // Uang yang masuk Jumat sudah lewat Kamis: milik siklus berikutnya.
      DailyTotals(date: friday, income: 777000),
    ];
    final lines = [
      ReportLine(
        kind: TxKind.income,
        amount: 100000,
        title: 'Gaji',
        category: 'Gaji',
        date: cycle.start,
      ),
      ReportLine(
        kind: TxKind.expense,
        amount: -60000,
        title: 'Makan siang',
        category: 'Makan',
        date: cycle.start,
      ),
      ReportLine(
        kind: TxKind.income,
        amount: 777000,
        title: 'Jajan mingguan',
        category: 'Jajan',
        date: friday,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          pendingNotificationCountProvider.overrideWith(
            (ref) => Stream.value(0),
          ),
          dailyTotalsProvider.overrideWith((ref) => Stream.value(days)),
          reportLinesProvider.overrideWith(
            (ref, range) => Stream.value(
              lines
                  .where((line) => range.contains(line.date!))
                  .toList(growable: false),
            ),
          ),
          moneyFormatProvider.overrideWithValue(
            MoneyFormat(showDecimals: false),
          ),
        ],
        child: const MaterialApp(home: ReportScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();

    final card = find.byKey(Key('custom_cycle_${cycle.start}'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('+Rp100.000')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('Rp60.000')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('+Rp40.000')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('custom_cycle_running')), findsOneWidget);

    await tester.tap(card);
    await tester.pumpAndSettle();

    expect(find.byType(WindowReportScreen), findsOneWidget);
    expect(find.text('Gaji'), findsOneWidget);
    expect(find.text('Makan siang'), findsOneWidget);
    // Pemasukan Jumat tidak masuk dana siklus ini.
    expect(find.text('Jajan mingguan'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('tombol setelan menyimpan jendela baru', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          pendingNotificationCountProvider.overrideWith(
            (ref) => Stream.value(0),
          ),
          dailyTotalsProvider.overrideWith(
            (ref) => Stream.value(const <DailyTotals>[]),
          ),
          reportLinesProvider.overrideWith(
            (ref, range) => Stream.value(const <ReportLine>[]),
          ),
          moneyFormatProvider.overrideWithValue(
            MoneyFormat(showDecimals: false),
          ),
        ],
        child: const MaterialApp(home: ReportScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('custom_window_settings')));
    await tester.pumpAndSettle();

    expect(find.text('Jendela Custom'), findsOneWidget);
    expect(find.byKey(const Key('custom_income_start')), findsOneWidget);
    expect(find.byKey(const Key('custom_income_end')), findsOneWidget);
    expect(find.byKey(const Key('custom_expense_start')), findsOneWidget);
    expect(find.byKey(const Key('custom_expense_end')), findsOneWidget);

    await tester.tap(find.byKey(const Key('custom_income_start')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rabu').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('custom_window_save')));
    await tester.pumpAndSettle();

    final rows = await db.select(db.appSettings).get();
    final settings = {for (final row in rows) row.key: row.value};
    expect(settings[ReportRules.settingIncomeStart], '3');
    expect(settings[ReportRules.settingIncomeEnd], '4');
    expect(settings[ReportRules.settingExpenseStart], '1');
    expect(settings[ReportRules.settingExpenseEnd], '7');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('daftar Custom dipotong per halaman dan bisa digeser', (
    tester,
  ) async {
    const pageSize = 10;
    final newest = const WeekdayWindow(
      start: 1,
      end: 7,
    ).rangeFor(AppDate.today()).start;
    // 11 siklus berisi pengeluaran, berurutan 7 hari.
    final days = [
      for (var index = 10; index >= 0; index--)
        DailyTotals(date: AppDate.shift(newest, -7 * index), expense: 1000),
    ];
    final secondPageFirst = AppDate.shift(newest, -7 * pageSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          pendingNotificationCountProvider.overrideWith(
            (ref) => Stream.value(0),
          ),
          dailyTotalsProvider.overrideWith((ref) => Stream.value(days)),
          reportLinesProvider.overrideWith(
            (ref, range) => Stream.value(const <ReportLine>[]),
          ),
          reportConfigProvider.overrideWith(
            (ref) => Stream.value(const ReportConfig(pageSize: pageSize)),
          ),
          moneyFormatProvider.overrideWithValue(
            MoneyFormat(showDecimals: false),
          ),
        ],
        child: const MaterialApp(home: ReportScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();

    try {
      expect(find.byKey(Key('custom_cycle_$newest')), findsOneWidget);
      expect(find.byKey(Key('custom_cycle_$secondPageFirst')), findsNothing);

      // Geser ke kanan = halaman berikutnya. Halaman kedua hanya berisi satu
      // kartu, jadi kartu dan footer-nya pasti terbangun.
      await tester.fling(
        find.byKey(const Key('custom_page_swipe')),
        const Offset(300, 0),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.text('Halaman 2 dari 2'), findsOneWidget);
      expect(find.byKey(Key('custom_cycle_$secondPageFirst')), findsOneWidget);
      expect(find.byKey(Key('custom_cycle_$newest')), findsNothing);

      // Geser ke kiri = halaman sebelumnya.
      await tester.fling(
        find.byKey(const Key('custom_page_swipe')),
        const Offset(-300, 0),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(Key('custom_cycle_$newest')), findsOneWidget);
      expect(find.byKey(Key('custom_cycle_$secondPageFirst')), findsNothing);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    }
  });
}
