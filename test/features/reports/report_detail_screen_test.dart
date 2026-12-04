import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pencatatan_keuangan/data/providers.dart';
import 'package:pencatatan_keuangan/domain/daily_totals.dart';
import 'package:pencatatan_keuangan/domain/report_breakdown.dart';
import 'package:pencatatan_keuangan/domain/report_range.dart';
import 'package:pencatatan_keuangan/domain/report_rules.dart';
import 'package:pencatatan_keuangan/domain/tx_kind.dart';
import 'package:pencatatan_keuangan/domain/wallet_balance.dart';
import 'package:pencatatan_keuangan/features/reports/report_detail_screen.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  Future<void> pumpDetail(
    WidgetTester tester, {
    List<DailyTotals> days = const [],
    List<ReportLine> lines = const [],
    ReportRange? range,
    String title = 'Okt 2026',
    bool cycle = false,
    Stream<List<DailyTotals>>? totalsStream,
    bool settle = true,
    Size surface = const Size(800, 2600),
  }) async {
    // Layar uji diperbesar supaya ListView membangun seluruh bagian yang
    // diperiksa, bukan hanya yang muat di 800x600.
    tester.view.physicalSize = surface;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dailyTotalsProvider.overrideWith(
            (ref) => totalsStream ?? Stream.value(days),
          ),
          reportLinesProvider.overrideWith((ref, _) => Stream.value(lines)),
          reportConfigProvider.overrideWith(
            (ref) => Stream.value(const ReportConfig()),
          ),
          walletBalancesProvider.overrideWith(
            (ref) => Stream.value(const <WalletBalance>[]),
          ),
        ],
        child: MaterialApp(
          home: ReportDetailScreen(
            range:
                range ??
                const ReportRange(start: '2026-10-01', end: '2026-10-31'),
            title: title,
            cycle: cycle,
          ),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  testWidgets('menampilkan perbandingan periode sebelumnya', (tester) async {
    await pumpDetail(
      tester,
      days: const [
        DailyTotals(date: '2026-09-10', expense: 80000),
        DailyTotals(date: '2026-10-05', expense: 100000),
      ],
      lines: const [
        ReportLine(
          kind: TxKind.expense,
          amount: -100000,
          category: 'Makanan',
          title: 'Nasi Goreng',
          date: '2026-10-05',
        ),
      ],
    );

    expect(find.text('Dibanding 1 Sep 2026 – 30 Sep 2026'), findsOneWidget);
    expect(find.text('+Rp20.000,00 (+25%)'), findsOneWidget);
    expect(find.text('sebelumnya Rp80.000,00'), findsOneWidget);
    expect(find.text('kini Rp100.000,00'), findsOneWidget);
    expect(find.text('Tren Harian'), findsOneWidget);
  });

  testWidgets('kategori bisa dibuka untuk melihat judul-judulnya', (
    tester,
  ) async {
    await pumpDetail(
      tester,
      days: const [DailyTotals(date: '2026-10-05', expense: 201000)],
      lines: const [
        ReportLine(
          kind: TxKind.expense,
          amount: -60000,
          category: 'Makanan',
          title: 'Sate',
          date: '2026-10-05',
        ),
        ReportLine(
          kind: TxKind.expense,
          amount: -50000,
          category: 'Makanan',
          title: 'Soto',
          date: '2026-10-05',
        ),
        ReportLine(
          kind: TxKind.expense,
          amount: -40000,
          category: 'Makanan',
          title: 'Bakmi',
          date: '2026-10-05',
        ),
        ReportLine(
          kind: TxKind.expense,
          amount: -30000,
          category: 'Makanan',
          title: 'Gado-gado',
          date: '2026-10-05',
        ),
        ReportLine(
          kind: TxKind.expense,
          amount: -20000,
          category: 'Makanan',
          title: 'Es Teh',
          date: '2026-10-05',
        ),
        ReportLine(
          kind: TxKind.expense,
          amount: -1000,
          category: 'Makanan',
          title: 'Bakso',
          date: '2026-10-05',
        ),
      ],
    );

    // Lima transaksi terbesar tidak memuat Bakso, jadi teks ini hanya bisa
    // muncul dari rincian judul di dalam kategori.
    expect(find.text('Bakso'), findsNothing);

    final category = find.byKey(const ValueKey('expense-Makanan'));
    await tester.scrollUntilVisible(category, 300);
    await tester.tap(category);
    await tester.pumpAndSettle();

    expect(find.text('Bakso'), findsOneWidget);
  });

  testWidgets('periode kosong menampilkan pesan kosong tanpa tren', (
    tester,
  ) async {
    await pumpDetail(tester);

    expect(find.text('Belum ada transaksi pada periode ini'), findsOneWidget);
    expect(find.text('Tren Harian'), findsNothing);
    expect(find.text('Pengeluaran Terbesar'), findsNothing);
  });

  testWidgets('panah periode memindahkan siklus ke bulan sebelumnya', (
    tester,
  ) async {
    await pumpDetail(tester, cycle: true);

    await tester.tap(find.byKey(const Key('report_previous_period')));
    await tester.pumpAndSettle();

    expect(find.text('Sep 2026'), findsOneWidget);
  });

  testWidgets('rekap custom tidak menampilkan panah periode', (tester) async {
    await pumpDetail(tester);

    expect(find.byKey(const Key('report_previous_period')), findsNothing);
    expect(find.byKey(const Key('report_next_period')), findsNothing);
  });

  testWidgets('tata letak layar sempit tidak meluap', (tester) async {
    await pumpDetail(
      tester,
      surface: const Size(360, 740),
      days: const [
        DailyTotals(date: '2026-09-10', expense: 80000),
        DailyTotals(date: '2026-10-05', income: 2500000, expense: 1200000),
      ],
      lines: const [
        ReportLine(
          kind: TxKind.expense,
          amount: -1200000,
          category: 'Belanja Bulanan',
          title: 'Belanja Bulanan Keluarga Besar',
          date: '2026-10-05',
        ),
        ReportLine(
          kind: TxKind.income,
          amount: 2500000,
          category: 'Gaji',
          title: 'Gaji Oktober',
          date: '2026-10-05',
        ),
      ],
    );

    await tester.drag(find.byType(ListView), const Offset(0, -1600));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('keadaan memuat menampilkan indikator', (tester) async {
    // Future yang tidak pernah selesai: provider bertahan di AsyncLoading
    // tanpa timer yang harus dibereskan saat test berakhir.
    final never = Completer<List<DailyTotals>>();
    await pumpDetail(
      tester,
      totalsStream: Stream.fromFuture(never.future),
      settle: false,
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('keadaan galat menampilkan pesan', (tester) async {
    await pumpDetail(
      tester,
      totalsStream: Stream<List<DailyTotals>>.error(Exception('rusak')),
    );

    expect(find.textContaining('Gagal membaca rekap'), findsOneWidget);
  });
}
