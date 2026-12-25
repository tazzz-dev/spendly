import 'package:flutter/material.dart';

import '../../app/palette.dart';
import '../../core/money.dart';
import '../../domain/budget.dart';

/// Kartu ringkasan satu anggaran: kategori, periode, pemakaian, sisa, progres.
///
/// Dipakai daftar anggaran dan kepala layar detail supaya angkanya selalu
/// tampil dengan bentuk yang sama.
class BudgetProgressCard extends StatelessWidget {
  const BudgetProgressCard({
    super.key,
    required this.item,
    required this.money,
    this.onTap,
  });

  final BudgetProgress item;
  final MoneyFormat money;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final budget = item.budget;
    final color = item.isOver
        ? theme.colorScheme.error
        : item.isWarning
        ? AppPalette.moneyIn
        : theme.colorScheme.primary;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('budget_card_${budget.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          budget.displayTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(budget.label, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _PeriodBadge(period: budget.period),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${money.rupiah(item.spent)} dari '
                '${money.rupiah(budget.amount)}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: item.progress,
                  minHeight: 8,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.isOver
                          ? 'Melebihi ${money.rupiah(-item.remaining)}'
                          : 'Sisa ${money.rupiah(item.remaining)}',
                      style: theme.textTheme.titleSmall?.copyWith(color: color),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(item.range.label, style: theme.textTheme.bodySmall),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PeriodBadge extends StatelessWidget {
  const _PeriodBadge({required this.period});

  final BudgetPeriod period;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        period.label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
