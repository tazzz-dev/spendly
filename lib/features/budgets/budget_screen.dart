import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/budget.dart';
import 'budget_detail_screen.dart';
import 'budget_form_screen.dart';
import 'budget_progress_card.dart';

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
            : _BudgetList(
                items: items,
                money: money,
                onOpen: (budgetId) => _openDetail(context, budgetId),
              ),
      ),
    );
  }

  void _openForm(BuildContext context) {
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const BudgetFormScreen()));
  }

  void _openDetail(BuildContext context, String budgetId) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => BudgetDetailScreen(budgetId: budgetId)),
    );
  }
}

class _BudgetList extends StatelessWidget {
  const _BudgetList({
    required this.items,
    required this.money,
    required this.onOpen,
  });

  final List<BudgetProgress> items;
  final MoneyFormat money;
  final ValueChanged<String> onOpen;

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
        for (final item in items)
          BudgetProgressCard(
            item: item,
            money: money,
            onTap: () => onOpen(item.budget.id),
          ),
      ],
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
