import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/palette.dart';
import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/budget.dart';
import 'budget_form_screen.dart';

/// Tab **Anggaran**: batas pengeluaran per kategori.
///
/// Setiap kategori punya periodenya sendiri. Angka sisa dihitung dari
/// transaksi pengeluaran kategori itu pada periode berjalan, sehingga tidak
/// perlu tabel pemakaian terpisah.
class BudgetScreen extends ConsumerWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(budgetProgressProvider);
    final money = ref.watch(moneyFormatProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        key: const Key('budget_add'),
        tooltip: 'Tambah anggaran',
        onPressed: () => _openForm(context),
        child: const Icon(Icons.add),
      ),
      body: progress.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Gagal membaca anggaran: $error'),
          ),
        ),
        data: (items) => items.isEmpty
            ? _EmptyState(onAdd: () => _openForm(context))
            : _BudgetList(items: items, money: money),
      ),
    );
  }

  void _openForm(BuildContext context, {CategoryBudget? budget}) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => BudgetFormScreen(budget: budget)),
    );
  }
}

class _BudgetList extends StatelessWidget {
  const _BudgetList({required this.items, required this.money});

  final List<BudgetProgress> items;
  final MoneyFormat money;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Text(
          'Anggaran per kategori',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          'Sisa dihitung dari pengeluaran kategori pada periode berjalan. '
          'Mingguan mulai Senin; bulanan mulai tanggal 1.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        for (final item in items) _BudgetCard(item: item, money: money),
      ],
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.item, required this.money});

  final BudgetProgress item;
  final MoneyFormat money;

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
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => BudgetFormScreen(budget: budget)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      budget.label,
                      style: theme.textTheme.titleMedium,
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 80),
        Icon(
          Icons.savings_outlined,
          size: 72,
          color: theme.colorScheme.outline,
        ),
        const SizedBox(height: 16),
        Text(
          'Belum ada anggaran',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          'Tentukan batas pengeluaran per kategori. Contoh: Makan '
          'Rp300.000 per minggu, Transportasi Rp500.000 per minggu.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        Center(
          child: FilledButton.icon(
            key: const Key('budget_empty_add'),
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Buat anggaran'),
          ),
        ),
      ],
    );
  }
}
