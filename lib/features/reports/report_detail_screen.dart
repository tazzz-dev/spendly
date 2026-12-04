import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/daily_totals.dart';
import '../../domain/report_breakdown.dart';
import '../../domain/report_comparison.dart';
import '../../domain/report_range.dart';
import '../../domain/report_rules.dart';
import '../../domain/report_summary.dart';
import '../../domain/report_trend.dart';
import '../../domain/tx_kind.dart';
import 'report_charts.dart';
import 'report_csv.dart';
import 'report_summary_card.dart';

/// Rincian satu rekap: ringkasan, perbandingan periode, tren harian, rincian
/// per kategori (bisa dibuka menjadi per judul), dan transaksi terbesar.
///
/// [cycle] menandai rentang siklus Realtime/Bulanan. Hanya rentang siklus yang
/// boleh berpindah periode dan memakai pembanding siklus sebelumnya; rekap
/// custom bernama tetap pada rentangnya.
class ReportDetailScreen extends ConsumerStatefulWidget {
  const ReportDetailScreen({
    super.key,
    required this.range,
    required this.title,
    this.cycle = false,
  });

  final ReportRange range;
  final String title;
  final bool cycle;

  @override
  ConsumerState<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends ConsumerState<ReportDetailScreen> {
  late ReportRange _range = widget.range;
  late String _title = widget.title;

  ReportConfig get _config =>
      ref.read(reportConfigProvider).value ?? const ReportConfig();

  /// Siklus berikutnya hanya ada bila siklus ini sudah lewat.
  bool get _canGoNext => _range.end.compareTo(AppDate.today()) < 0;

  void _previousPeriod() {
    setState(() {
      _range = ReportRange.cycleOf(
        AppDate.shift(_range.start, -1),
        _config.startDay,
      );
      _title = _range.label;
    });
  }

  void _nextPeriod() {
    setState(() {
      _range = ReportRange.cycleOf(
        AppDate.shift(_range.end, 1),
        _config.startDay,
      );
      _title = _range.label;
    });
  }

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    final totals = ref.read(dailyTotalsProvider).value;
    final lines = ref.read(reportLinesProvider(_range)).value;
    if (totals == null || lines == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Data rekap belum siap diekspor.')),
      );
      return;
    }

    final config = _config;
    final wallets = ref.read(walletBalancesProvider).value ?? const [];
    final opening = wallets.fold<int>(
      0,
      (sum, wallet) => sum + wallet.openingBalance,
    );
    final summary = ReportSummary.of(
      days: totals,
      range: _range,
      walletOpeningBalance: opening,
      accumulateBalance: config.accumulateBalance,
    );

    try {
      await ReportCsv.share(range: _range, summary: summary, lines: lines);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal mengekspor CSV: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final totals = ref.watch(dailyTotalsProvider);
    final lines = ref.watch(reportLinesProvider(_range));

    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: [
          if (widget.cycle) ...[
            IconButton(
              key: const Key('report_previous_period'),
              tooltip: 'Periode sebelumnya',
              icon: const Icon(Icons.chevron_left),
              onPressed: _previousPeriod,
            ),
            IconButton(
              key: const Key('report_next_period'),
              tooltip: 'Periode berikutnya',
              icon: const Icon(Icons.chevron_right),
              onPressed: _canGoNext ? _nextPeriod : null,
            ),
          ],
          IconButton(
            key: const Key('report_export_csv'),
            tooltip: 'Ekspor CSV',
            icon: const Icon(Icons.ios_share_outlined),
            onPressed: _export,
          ),
        ],
      ),
      body: totals.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _ErrorText('Gagal membaca rekap: $error'),
        data: (days) => lines.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) =>
              _ErrorText('Gagal membaca rincian rekap: $error'),
          data: (reportLines) => _body(days: days, lines: reportLines),
        ),
      ),
    );
  }

  Widget _body({
    required List<DailyTotals> days,
    required List<ReportLine> lines,
  }) {
    final config =
        ref.watch(reportConfigProvider).value ?? const ReportConfig();
    final wallets = ref.watch(walletBalancesProvider).value ?? const [];
    final opening = wallets.fold<int>(
      0,
      (sum, wallet) => sum + wallet.openingBalance,
    );
    final money = MoneyFormat(showDecimals: true);

    final comparison = ReportComparison.of(
      days: days,
      range: _range,
      walletOpeningBalance: opening,
      accumulateBalance: config.accumulateBalance,
      startDay: config.startDay,
      cycle: widget.cycle,
    );
    final summary = comparison.current;

    final hasActivity =
        summary.income != 0 ||
        summary.expense != 0 ||
        summary.debt != 0 ||
        summary.correction != 0 ||
        lines.isNotEmpty;

    final trend = ReportTrend.daily(range: _range, days: days);

    return ListView(
      children: [
        ReportSummaryCard(summary: summary, money: money, showBalances: true),
        _ComparisonCard(comparison: comparison, money: money),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(
            'Rata-rata pengeluaran per hari '
            '${money.rupiah(summary.averageExpensePerDay)} · '
            'rata-rata pemasukan per hari '
            '${money.rupiah(summary.averageIncomePerDay)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (!hasActivity)
          const _EmptyCard()
        else ...[
          _TrendSection(range: _range, points: trend, money: money),
          _CategorySection(
            title: 'Pengeluaran per Kategori',
            items: ReportBreakdown.build(lines: lines, kind: TxKind.expense),
            lines: lines,
            kind: TxKind.expense,
            money: money,
            showChart: true,
          ),
          _CategorySection(
            title: 'Pemasukan per Kategori',
            items: ReportBreakdown.build(lines: lines, kind: TxKind.income),
            lines: lines,
            kind: TxKind.income,
            money: money,
          ),
          _TopSection(
            title: 'Pengeluaran Terbesar',
            lines: ReportBreakdown.topLines(lines: lines, kind: TxKind.expense),
            kind: TxKind.expense,
            money: money,
          ),
          _TopSection(
            title: 'Pemasukan Terbesar',
            lines: ReportBreakdown.topLines(lines: lines, kind: TxKind.income),
            kind: TxKind.income,
            money: money,
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({required this.comparison, required this.money});

  final ReportComparison comparison;
  final MoneyFormat money;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dibanding ${comparison.previousRange.spanLabel}',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            _ChangeRow(
              label: 'Pengeluaran',
              change: comparison.expense,
              money: money,
            ),
            _ChangeRow(
              label: 'Pemasukan',
              change: comparison.income,
              money: money,
            ),
            _ChangeRow(
              label: 'Selisih',
              change: comparison.difference,
              money: money,
            ),
          ],
        ),
      ),
    );
  }
}

class _ChangeRow extends StatelessWidget {
  const _ChangeRow({
    required this.label,
    required this.change,
    required this.money,
  });

  final String label;
  final MetricChange change;
  final MoneyFormat money;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodyMedium),
                Text(
                  'sebelumnya ${money.rupiah(change.previous)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${signedRupiah(money, change.delta)} '
                  '(${change.percentLabel})',
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.end,
                ),
                Text(
                  'kini ${money.rupiah(change.current)}',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.end,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendSection extends StatelessWidget {
  const _TrendSection({
    required this.range,
    required this.points,
    required this.money,
  });

  final ReportRange range;
  final List<ReportTrendPoint> points;
  final MoneyFormat money;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tren Harian', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          DailyFlowChart(points: points, money: money),
          if (range.dayCount > ReportTrend.maxPoints)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Grafik menampilkan ${ReportTrend.maxPoints} hari pertama '
                'dari periode ini.',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.title,
    required this.items,
    required this.lines,
    required this.kind,
    required this.money,
    this.showChart = false,
  });

  final String title;
  final List<BreakdownItem> items;
  final List<ReportLine> lines;
  final TxKind kind;
  final MoneyFormat money;
  final bool showChart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Text('Belum ada data', style: theme.textTheme.bodySmall)
          else ...[
            if (showChart)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: BreakdownPieChart(items: items, money: money),
              ),
            for (final item in items)
              _CategoryRow(
                key: ValueKey('${kind.name}-${item.label}'),
                item: item,
                titles: ReportBreakdown.titlesIn(
                  lines: lines,
                  kind: kind,
                  category: item.label,
                  limit: 50,
                ),
                money: money,
                expandable:
                    item.label != ReportRules.expenseOtherLabel &&
                    item.label != ReportRules.incomeOtherLabel,
              ),
          ],
        ],
      ),
    );
  }
}

class _CategoryRow extends StatefulWidget {
  const _CategoryRow({
    super.key,
    required this.item,
    required this.titles,
    required this.money,
    required this.expandable,
  });

  final BreakdownItem item;
  final List<BreakdownItem> titles;
  final MoneyFormat money;
  final bool expandable;

  @override
  State<_CategoryRow> createState() => _CategoryRowState();
}

class _CategoryRowState extends State<_CategoryRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: widget.expandable
              ? () => setState(() => _open = !_open)
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      widget.money.rupiah(widget.item.amount),
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (widget.expandable)
                      Icon(
                        _open ? Icons.expand_less : Icons.expand_more,
                        size: 18,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: widget.item.share.clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.titles.isEmpty)
                  Text('Belum ada judul', style: theme.textTheme.bodySmall)
                else
                  for (final title in widget.titles)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              title.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          Text(
                            widget.money.rupiah(title.amount),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TopSection extends StatelessWidget {
  const _TopSection({
    required this.title,
    required this.lines,
    required this.kind,
    required this.money,
  });

  final String title;
  final List<ReportLine> lines;
  final TxKind kind;
  final MoneyFormat money;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          if (lines.isEmpty)
            Text('Belum ada data', style: theme.textTheme.bodySmall)
          else
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ReportBreakdown.labelOf(line, byTitle: true),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                          Text(
                            [
                              ReportBreakdown.labelOf(line, byTitle: false),
                              if (line.date != null)
                                AppDate.readable(line.date!),
                            ].join(' · '),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      kind == TxKind.income
                          ? '+${money.rupiah(line.amount.abs())}'
                          : money.rupiah(line.amount.abs()),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 40,
                color: theme.colorScheme.outline,
              ),
              const SizedBox(height: 12),
              Text(
                'Belum ada transaksi pada periode ini',
                style: theme.textTheme.titleSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                'Catat pemasukan atau pengeluaran untuk melihat rincian '
                'rekap di sini.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(padding: const EdgeInsets.all(24), child: Text(message)),
    );
  }
}
