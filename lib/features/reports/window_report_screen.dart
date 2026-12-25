import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/palette.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/report_breakdown.dart';
import '../../domain/report_rules.dart';
import '../../domain/report_window.dart';
import '../../domain/tx_kind.dart';

/// Rincian satu siklus tab Custom: dana yang masuk vs pengeluaran siklus itu.
///
/// Jendela dana dan pengeluaran mengikuti setelan tab Custom (SPEC L-8):
/// dana adalah jendela pemasukan yang selesai paling akhir sebelum siklus
/// pengeluaran berakhir.
class WindowReportScreen extends ConsumerWidget {
  const WindowReportScreen({super.key, required this.dateKey});

  /// Satu tanggal di dalam siklus pengeluaran yang dibuka.
  final String dateKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = ref.watch(dailyTotalsProvider);
    final config = ref.watch(reportConfigProvider).value ?? const ReportConfig();
    final money = ref.watch(moneyFormatProvider);
    final report = windowReportOf(
      totals.value ?? const [],
      income: WeekdayWindow(start: config.incomeStart, end: config.incomeEnd),
      expense: WeekdayWindow(
        start: config.expenseStart,
        end: config.expenseEnd,
      ),
      dateKey: dateKey,
    );
    final incomeLines = ref.watch(reportLinesProvider(report.income));
    final expenseLines = ref.watch(reportLinesProvider(report.expense));

    return Scaffold(
      appBar: AppBar(title: Text(report.expense.compactLabel)),
      body: totals.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Gagal membaca rekap: $error'),
          ),
        ),
        data: (_) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            _Summary(
              report: report,
              money: money,
              incomeLoading: incomeLines.isLoading,
              expenseLoading: expenseLines.isLoading,
            ),
            const Divider(height: 32),
            _SectionHeader(
              title: 'Pemasukan',
              caption: 'Dana ${report.income.spanLabel}',
            ),
            ..._lineTiles(
              context,
              lines: incomeLines,
              kind: TxKind.income,
              money: money,
              emptyLabel: 'Tidak ada pemasukan pada jendela dana ini.',
              errorLabel: 'Gagal membaca pemasukan',
            ),
            const Divider(height: 32),
            _SectionHeader(
              title: 'Pengeluaran',
              caption: 'Siklus ${report.expense.spanLabel}',
            ),
            ..._lineTiles(
              context,
              lines: expenseLines,
              kind: TxKind.expense,
              money: money,
              emptyLabel: 'Tidak ada pengeluaran pada siklus ini.',
              errorLabel: 'Gagal membaca pengeluaran',
            ),
          ],
        ),
      ),
    );
  }

  static List<Widget> _lineTiles(
    BuildContext context, {
    required AsyncValue<List<ReportLine>> lines,
    required TxKind kind,
    required MoneyFormat money,
    required String emptyLabel,
    required String errorLabel,
  }) {
    final theme = Theme.of(context);
    return lines.when(
      loading: () => const [
        Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      ],
      error: (error, _) => [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text('$errorLabel: $error'),
        ),
      ],
      data: (rows) {
        final visible = rows.where((row) => row.kind == kind).toList();
        if (visible.isEmpty) {
          return [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(emptyLabel, style: theme.textTheme.bodySmall),
            ),
          ];
        }
        return [
          for (final line in visible)
            _LineTile(line: line, money: money, kind: kind),
        ];
      },
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.report,
    required this.money,
    required this.incomeLoading,
    required this.expenseLoading,
  });

  final WindowReport report;
  final MoneyFormat money;
  final bool incomeLoading;
  final bool expenseLoading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final difference = report.difference;
    final differenceColor = difference < 0
        ? theme.colorScheme.error
        : AppPalette.positive;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dana vs pengeluaran', style: theme.textTheme.titleSmall),
            const SizedBox(height: 10),
            _Row(
              label: 'Pemasukan (dana)',
              value: incomeLoading
                  ? '…'
                  : '+${money.rupiah(report.incomeTotal)}',
              color: AppPalette.positive,
            ),
            const SizedBox(height: 6),
            _Row(
              label: 'Pengeluaran',
              value: expenseLoading ? '…' : money.rupiah(report.expenseTotal),
            ),
            const SizedBox(height: 6),
            _Row(
              label: 'Selisih',
              value:
                  '${difference < 0 ? '-' : '+'}'
                  '${money.rupiah(difference.abs())}',
              color: differenceColor,
            ),
            const SizedBox(height: 10),
            Text(
              'Dana: ${report.income.spanLabel} · Pengeluaran: '
              '${report.expense.spanLabel}. Atur jendelanya lewat tombol di '
              'tab Custom.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        Text(
          value,
          key: Key('custom_value_${label.toLowerCase()}'),
          style: theme.textTheme.titleSmall?.copyWith(color: color),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.caption});

  final String title;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          Text(caption, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({
    required this.line,
    required this.money,
    required this.kind,
  });

  final ReportLine line;
  final MoneyFormat money;
  final TxKind kind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = (line.title ?? '').trim().isNotEmpty
        ? line.title!.trim()
        : (line.category ?? '').trim().isNotEmpty
        ? line.category!.trim()
        : 'Tanpa judul';
    final subtitle = <String>[
      if ((line.category ?? '').trim().isNotEmpty &&
          line.category!.trim().toLowerCase() != title.toLowerCase())
        line.category!.trim(),
      if ((line.date ?? '').isNotEmpty) AppDate.weekdayReadable(line.date!),
    ];

    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: subtitle.isEmpty ? null : Text(subtitle.join(' · ')),
      trailing: Text(
        kind == TxKind.income
            ? '+${money.plain(line.amount)}'
            : '-${money.plain(line.amount.abs())}',
        style: theme.textTheme.titleSmall?.copyWith(
          color: kind == TxKind.income ? AppPalette.positive : null,
        ),
      ),
    );
  }
}
