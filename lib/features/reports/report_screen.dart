import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/pagination_footer.dart';
import '../../app/palette.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/daily_totals.dart';
import '../../domain/report_range.dart';
import '../../domain/report_rules.dart';
import '../../domain/report_summary.dart';
import '../../domain/report_window.dart';
import '../notifications/notification_inbox_button.dart';
import '../settings/settings_button.dart';
import 'asset_trend_screen.dart';
import 'report_config_screen.dart';
import 'report_detail_screen.dart';
import 'report_summary_card.dart';
import 'window_report_screen.dart';
import 'window_settings_sheet.dart';

/// Halaman Rekap: tiga tab — Realtime, Bulanan, Custom.
/// SPEC §5.8, L-8, L-14, dan L-19.
///
/// Layar ini membawa bilah judulnya sendiri, karena ikon gerigi (SPEC L-14)
/// harus berada di baris aksi bilah itu. Kerangka lima tab karena itu tidak
/// lagi menggambar bilah judul untuk tab ini.
class ReportScreen extends ConsumerWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          leading: const SettingsButton(),
          title: const Text('Rekap'),
          actions: [
            const NotificationInboxButton(),
            IconButton(
              key: const Key('open_report_detail'),
              // Rekap Detail membawa seluruh analisis periode berjalan:
              // perbandingan, tren harian, rincian kategori, dan transaksi
              // terbesar. Ikon ini pintu masuk yang selalu terlihat.
              icon: const Icon(Icons.insights_outlined),
              tooltip: 'Rekap Detail',
              onPressed: () {
                final config =
                    ref.watch(reportConfigProvider).value ??
                    const ReportConfig();
                final range = ReportRange.cycleOf(
                  AppDate.today(),
                  config.startDay,
                );
                _openDetail(context, range, range.label, cycle: true);
              },
            ),
            IconButton(
              // Ikon tune, bukan gerigi: gerigi kiri atas sudah menjadi
              // pengaturan aplikasi. Yang ini khusus Konfigurasi Rekap.
              icon: const Icon(Icons.tune_outlined),
              tooltip: 'Konfigurasi Rekap',
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const ReportConfigScreen()),
              ),
            ),
          ],
        ),
        body: const Column(
          children: [
            _ReportTabs(),
            Expanded(
              child: TabBarView(
                children: [_RealtimeTab(), _MonthlyTab(), _CustomTab()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pemilih **Realtime / Bulanan / Custom**.
///
/// Aplikasi lama menaruhnya **di bawah** bilah biru, bukan di dalamnya: bingkai biru
/// tipis di atas latar halaman, pilihan aktif terisi biru penuh dengan teks
/// putih. Kalau ditaruh di dalam bilah (seperti `TabBar` bawaan), pilihan aktif
/// menjadi biru di atas biru dan tulisannya lenyap. SPEC L-14.
class _ReportTabs extends StatelessWidget {
  const _ReportTabs();

  static const List<String> _labels = ['Realtime', 'Bulanan', 'Custom'];

  @override
  Widget build(BuildContext context) {
    final controller = DefaultTabController.of(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) => Container(
        height: 42,
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          border: Border.all(color: primary),
          borderRadius: BorderRadius.circular(6),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            for (var index = 0; index < _labels.length; index++) ...[
              if (index > 0)
                VerticalDivider(width: 1, thickness: 1, color: primary),
              Expanded(
                child: Material(
                  color: controller.index == index
                      ? primary
                      : Colors.transparent,
                  child: InkWell(
                    onTap: () => controller.animateTo(index),
                    child: Center(
                      child: Text(
                        _labels[index],
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: controller.index == index
                              ? Colors.white
                              : primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Jumlah saldo awal seluruh rekening. Ini titik tolak Saldo Awal rekap.
int _walletOpeningTotal(WidgetRef ref) {
  final wallets = ref.watch(walletBalancesProvider).value ?? const [];
  return wallets.fold<int>(0, (sum, wallet) => sum + wallet.openingBalance);
}

ReportSummary _summaryFor(
  WidgetRef ref,
  ReportRange range,
  Iterable<DailyTotals> days,
) {
  final config = ref.watch(reportConfigProvider).value ?? const ReportConfig();
  return ReportSummary.of(
    days: days,
    range: range,
    walletOpeningBalance: _walletOpeningTotal(ref),
    accumulateBalance: config.accumulateBalance,
  );
}

/// Tab **Realtime**: siklus yang sedang berjalan, lengkap dengan tiga saldo.
///
/// SPEC L-1c menandai isi tab ini sebagai `[?]` — aplikasi lama belum pernah
/// terekam.
/// Susunan kita: kartu lima baris ditambah Saldo Awal, Saldo Akhir, dan Sisa
/// Saldo, karena kata "Realtime" paling masuk akal berarti "posisi sekarang".
class _RealtimeTab extends ConsumerWidget {
  const _RealtimeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = ref.watch(dailyTotalsProvider);
    final money = MoneyFormat(showDecimals: true);

    return totals.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ErrorText(error),
      data: (days) {
        final config =
            ref.watch(reportConfigProvider).value ?? const ReportConfig();
        final range = ReportRange.cycleOf(AppDate.today(), config.startDay);
        final summary = _summaryFor(ref, range, days);

        return ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text(
                range.label,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ReportSummaryCard(
              summary: summary,
              money: money,
              showBalances: true,
            ),
            _AverageCard(summary: summary, money: money),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          _openDetail(context, range, range.label, cycle: true),
                      icon: const Icon(Icons.list_alt_outlined),
                      label: const Text('Rincian'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => openAssetTrend(context),
                      icon: const Icon(Icons.show_chart),
                      label: const Text('Tren Aset'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}

/// Tab **Bulanan**: daftar kartu per bulan dalam satu gulir. SPEC L-13.
class _MonthlyTab extends ConsumerWidget {
  const _MonthlyTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = ref.watch(dailyTotalsProvider);
    final money = MoneyFormat(showDecimals: true);

    return totals.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ErrorText(error),
      data: (days) {
        final config =
            ref.watch(reportConfigProvider).value ?? const ReportConfig();
        final today = AppDate.today();

        // Hari paling awal yang punya catatan; kalau kosong, cukup siklus ini.
        final earliest = days.isEmpty ? today : days.first.date;
        final ranges = ReportCycles.recent(
          earliest: earliest,
          latest: today,
          startDay: config.startDay,
        );

        final cards = <Widget>[];
        for (var index = 0; index < ranges.length; index++) {
          final range = ranges[index];
          final summary = _summaryFor(ref, range, days);
          // Bulan tanpa catatan apa pun dilewati, kecuali siklus yang sedang
          // berjalan supaya pengguna tetap melihat posisi hari ini.
          final hasData =
              summary.income != 0 ||
              summary.expense != 0 ||
              summary.debt != 0 ||
              summary.correction != 0;
          if (index > 0 && !hasData) {
            continue;
          }
          cards.add(
            ReportSummaryCard(
              title: range.label,
              summary: summary,
              money: money,
              onTap: () =>
                  _openDetail(context, range, range.label, cycle: true),
            ),
          );
        }

        if (cards.isEmpty) {
          return const Center(child: Text('Belum ada rekap'));
        }

        return ListView(children: [...cards, const SizedBox(height: 24)]);
      },
    );
  }
}

/// Tab **Custom**: perbandingan dana vs pengeluaran per siklus. SPEC L-8.
///
/// Kedua jendela diatur pengguna (hari mulai/selesai untuk pemasukan dan
/// pengeluaran). Siklus mengikuti jendela pengeluaran; dana diambil dari
/// jendela pemasukan yang selesai paling akhir sebelum siklus itu berakhir.
class _CustomTab extends ConsumerStatefulWidget {
  const _CustomTab();

  @override
  ConsumerState<_CustomTab> createState() => _CustomTabState();
}

class _CustomTabState extends ConsumerState<_CustomTab> {
  /// Halaman berjalan, 0-based. Dibatasi ulang setiap kali isi berubah.
  int _page = 0;

  void _go(int delta, int pageCount) {
    final next = (_page + delta).clamp(0, pageCount - 1);
    if (next != _page) setState(() => _page = next);
  }

  @override
  Widget build(BuildContext context) {
    final totals = ref.watch(dailyTotalsProvider);
    final money = ref.watch(moneyFormatProvider);
    final config =
        ref.watch(reportConfigProvider).value ?? const ReportConfig();
    final income = WeekdayWindow(
      start: config.incomeStart,
      end: config.incomeEnd,
    );
    final expense = WeekdayWindow(
      start: config.expenseStart,
      end: config.expenseEnd,
    );

    return Scaffold(
      body: totals.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _ErrorText(error),
        data: (days) {
          final today = AppDate.today();
          final earliest = days.isEmpty ? today : days.first.date;
          final cycles = recentExpenseCycles(
            earliest: earliest,
            latest: today,
            window: expense,
          );
          final reports = <WindowReport>[
            for (final cycle in cycles)
              windowReportOf(
                days,
                income: income,
                expense: expense,
                dateKey: cycle.start,
              ),
          ];

          // Siklus tanpa catatan dilewati, kecuali siklus berjalan supaya
          // pengguna tetap melihat posisi saat ini.
          final visible = <WindowReport>[
            for (var index = 0; index < reports.length; index++)
              if (index == 0 || !reports[index].isEmpty) reports[index],
          ];

          final pageSize = config.pageSize;
          final pageCount = visible.isEmpty
              ? 1
              : (visible.length / pageSize).ceil();
          final page = _page.clamp(0, pageCount - 1);
          final start = page * pageSize;
          final slice = visible.skip(start).take(pageSize).toList();

          return GestureDetector(
            key: const Key('custom_page_swipe'),
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              // Sesuai permintaan: geser ke kanan = halaman berikutnya,
              // ke kiri = halaman sebelumnya.
              if (velocity > 200) {
                _go(1, pageCount);
              } else if (velocity < -200) {
                _go(-1, pageCount);
              }
            },
            child: ListView(
              children: [
                for (var index = 0; index < slice.length; index++)
                  _CycleCard(
                    report: slice[index],
                    previous: start + index + 1 < visible.length
                        ? visible[start + index + 1]
                        : null,
                    money: money,
                    running:
                        slice[index].expense.start.compareTo(today) <= 0 &&
                        AppDate.shift(
                              slice[index].expense.start,
                              6,
                            ).compareTo(today) >=
                            0,
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => WindowReportScreen(
                          dateKey: slice[index].expense.start,
                        ),
                      ),
                    ),
                  ),
                if (pageCount > 1)
                  PaginationFooter(
                    page: page + 1,
                    pageCount: pageCount,
                    onPrevious: () => _go(-1, pageCount),
                    onNext: () => _go(1, pageCount),
                  ),
                const SizedBox(height: 96),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('custom_window_settings'),
        tooltip: 'Atur jendela',
        onPressed: () => openWindowSettings(context),
        child: const Icon(Icons.tune),
      ),
    );
  }
}

/// Kartu satu siklus: dana, pengeluaran, dan selisihnya.
class _CycleCard extends StatelessWidget {
  const _CycleCard({
    required this.report,
    required this.previous,
    required this.money,
    required this.running,
    required this.onTap,
  });

  final WindowReport report;
  final WindowReport? previous;
  final MoneyFormat money;
  final bool running;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final difference = report.difference;
    final differenceColor = difference < 0
        ? theme.colorScheme.error
        : AppPalette.positive;
    final delta = previous == null || previous!.isEmpty
        ? null
        : difference - previous!.difference;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('custom_cycle_${report.expense.start}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      report.expense.compactLabel,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  if (running)
                    Text(
                      'berjalan',
                      key: const Key('custom_cycle_running'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, size: 20),
                ],
              ),
              const SizedBox(height: 10),
              _CycleRow(
                label: 'Dana',
                value: '+${money.rupiah(report.incomeTotal)}',
                color: AppPalette.positive,
              ),
              const SizedBox(height: 4),
              _CycleRow(
                label: 'Pengeluaran',
                value: money.rupiah(report.expenseTotal),
              ),
              const SizedBox(height: 4),
              _CycleRow(
                label: 'Selisih',
                value:
                    '${difference < 0 ? '-' : '+'}'
                    '${money.rupiah(difference.abs())}',
                color: differenceColor,
                bold: true,
              ),
              const SizedBox(height: 8),
              Text(
                'Dana ${report.income.compactLabel} · '
                'Pengeluaran ${report.expense.compactLabel}',
                style: theme.textTheme.bodySmall,
              ),
              if (delta != null)
                Text(
                  'vs siklus lalu: '
                  '${delta < 0 ? '-' : '+'}${money.plain(delta.abs())}',
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CycleRow extends StatelessWidget {
  const _CycleRow({
    required this.label,
    required this.value,
    this.color,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        Text(
          value,
          style: (bold ? theme.textTheme.titleSmall : theme.textTheme.bodyLarge)
              ?.copyWith(color: color),
        ),
      ],
    );
  }
}

class _AverageCard extends StatelessWidget {
  const _AverageCard({required this.summary, required this.money});

  final ReportSummary summary;
  final MoneyFormat money;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Rata-rata pengeluaran per hari '
              '${money.rupiah(summary.averageExpensePerDay)}',
              style: theme.textTheme.bodySmall,
            ),
          ),
          Text('${summary.dayCount} hari', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.error);

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text('Gagal membaca rekap: $error'),
      ),
    );
  }
}

void _openDetail(
  BuildContext context,
  ReportRange range,
  String title, {
  bool cycle = false,
}) {
  Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) =>
          ReportDetailScreen(range: range, title: title, cycle: cycle),
    ),
  );
}
