import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/palette.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/budget.dart';

/// Daftar transaksi satu periode anggaran.
///
/// Menerima [group] sebagai snapshot dari layar detail; layar ini tidak
/// melakukan query ulang, jadi isinya tetap sama selama halaman terbuka.
class BudgetPeriodScreen extends ConsumerWidget {
  const BudgetPeriodScreen({
    super.key,
    required this.budgetTitle,
    required this.group,
  });

  final String budgetTitle;
  final BudgetPeriodGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyFormatProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(group.range.label)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(budgetTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            '${group.lines.length} transaksi · -${money.plain(group.total)}',
            style: theme.textTheme.bodySmall,
          ),
          const Divider(height: 24),
          if (group.lines.isEmpty)
            Text(
              'Belum ada transaksi pada periode ini.',
              style: theme.textTheme.bodySmall,
            )
          else
            ..._groupedLines(context, group.lines, money),
        ],
      ),
    );
  }

  static List<Widget> _groupedLines(
    BuildContext context,
    List<BudgetLine> lines,
    MoneyFormat money,
  ) {
    final groups = <String, List<BudgetLine>>{};
    for (final line in lines) {
      groups.putIfAbsent(line.date, () => []).add(line);
    }

    return [
      for (final group in groups.entries) ...[
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  AppDate.weekdayReadable(group.key),
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              if (group.value.length > 1)
                Text(
                  '-${money.plain(_total(group.value))}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
            ],
          ),
        ),
        for (final line in group.value) _ExpenseTile(line: line, money: money),
      ],
    ];
  }

  static int _total(List<BudgetLine> lines) =>
      lines.fold(0, (sum, line) => sum + line.amount);
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({required this.line, required this.money});

  final BudgetLine line;
  final MoneyFormat money;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = <String>[
      if ((line.category ?? '').trim().isNotEmpty &&
          line.category!.trim().toLowerCase() !=
              line.displayTitle.toLowerCase())
        line.category!.trim(),
      if ((line.time ?? '').trim().isNotEmpty) line.time!.trim(),
    ];

    return ListTile(
      key: Key('budget_expense_${line.id}'),
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: AppPalette.moneyOut.withValues(alpha: 0.12),
        child: const Icon(
          Icons.shopping_bag_outlined,
          color: AppPalette.moneyOut,
          size: 20,
        ),
      ),
      title: Text(
        line.displayTitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: subtitle.isEmpty ? null : Text(subtitle.join(' · ')),
      trailing: Text(
        '-${money.plain(line.amount)}',
        style: theme.textTheme.titleSmall,
      ),
    );
  }
}
