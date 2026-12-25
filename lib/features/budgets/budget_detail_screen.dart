import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/pagination_footer.dart';
import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/budget.dart';
import '../../domain/report_rules.dart';
import 'budget_form_screen.dart';
import 'budget_period_screen.dart';
import 'budget_progress_card.dart';

/// Detail satu anggaran: ringkasan periode berjalan dan kartu riwayat per
/// periode anggaran.
///
/// Setiap kartu periode merangkum satu minggu atau satu bulan yang punya
/// transaksi; menekannya membuka daftar transaksi periode itu. Daftar dibaca
/// dari `budget_categories` anggaran ini, jadi hanya transaksi dengan kategori
/// yang dipilih yang muncul.
class BudgetDetailScreen extends ConsumerStatefulWidget {
  const BudgetDetailScreen({super.key, required this.budgetId});

  final String budgetId;

  @override
  ConsumerState<BudgetDetailScreen> createState() =>
      _BudgetDetailScreenState();
}

class _BudgetDetailScreenState extends ConsumerState<BudgetDetailScreen> {
  /// Halaman berjalan, 0-based. Dibatasi ulang setiap kali isi berubah.
  int _page = 0;

  void _go(int delta, int pageCount) {
    final next = (_page + delta).clamp(0, pageCount - 1);
    if (next != _page) setState(() => _page = next);
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(budgetProgressProvider);
    final money = ref.watch(moneyFormatProvider);
    final current = _find(progress.value);

    return Scaffold(
      appBar: AppBar(
        title: Text(current?.budget.displayTitle ?? 'Detail Anggaran'),
      ),
      body: progress.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Gagal membaca anggaran: $error'),
          ),
        ),
        data: (_) {
          if (current == null) return const _MissingBudget();
          final history = ref.watch(
            budgetExpenseHistoryProvider(current.budget.id),
          );
          final groups = history.value == null
              ? null
              : groupBudgetLinesByPeriod(
                  history.value!,
                  current.budget.period,
                );
          final pageSize =
              (ref.watch(reportConfigProvider).value ?? const ReportConfig())
                  .pageSize;
          final pageCount = groups == null || groups.isEmpty
              ? 1
              : (groups.length / pageSize).ceil();
          final page = _page.clamp(0, pageCount - 1);
          final pageGroups = groups
              ?.skip(page * pageSize)
              .take(pageSize)
              .toList(growable: false);

          return GestureDetector(
            key: const Key('budget_history_swipe'),
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              // Geser ke kanan = halaman berikutnya, ke kiri = sebelumnya.
              if (velocity > 200) {
                _go(1, pageCount);
              } else if (velocity < -200) {
                _go(-1, pageCount);
              }
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                BudgetProgressCard(item: current, money: money),
                Text('Kategori', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final category in current.budget.categories)
                      Chip(label: Text(category)),
                  ],
                ),
                const Divider(height: 32),
                ..._periodSection(
                  context,
                  history,
                  pageGroups,
                  money,
                  current.budget,
                ),
                if (pageCount > 1)
                  PaginationFooter(
                    page: page + 1,
                    pageCount: pageCount,
                    onPrevious: () => _go(-1, pageCount),
                    onNext: () => _go(1, pageCount),
                  ),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: current == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('budget_detail_edit'),
                    onPressed: () => _edit(context, current.budget),
                    child: const Text('Edit'),
                  ),
                ),
              ),
            ),
    );
  }

  BudgetProgress? _find(List<BudgetProgress>? items) {
    if (items == null) return null;
    for (final item in items) {
      if (item.budget.id == widget.budgetId) return item;
    }
    return null;
  }

  Future<void> _edit(BuildContext context, CategoryBudget budget) async {
    final navigator = Navigator.of(context);
    final deleted = await navigator.push<bool>(
      MaterialPageRoute(builder: (_) => BudgetFormScreen(budget: budget)),
    );
    if (deleted == true && context.mounted) navigator.pop();
  }

  void _openPeriod(
    BuildContext context,
    CategoryBudget budget,
    BudgetPeriodGroup group,
  ) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => BudgetPeriodScreen(
          budgetTitle: budget.displayTitle,
          group: group,
        ),
      ),
    );
  }

  List<Widget> _periodSection(
    BuildContext context,
    AsyncValue<List<BudgetLine>> history,
    List<BudgetPeriodGroup>? pageGroups,
    MoneyFormat money,
    CategoryBudget budget,
  ) {
    final theme = Theme.of(context);
    final header = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text('Riwayat transaksi', style: theme.textTheme.titleMedium),
          ),
          if (history case AsyncData(:final value))
            Text('${value.length} transaksi', style: theme.textTheme.bodySmall),
        ],
      ),
    );

    return [
      header,
      ...history.when(
        loading: () => const [
          Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
        error: (error, _) => [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('Gagal membaca pembelian: $error'),
          ),
        ],
        data: (lines) {
          if (lines.isEmpty || pageGroups == null) {
            return [_EmptyExpenses(categories: budget.categories)];
          }
          return [
            for (final group in pageGroups)
              _PeriodCard(
                group: group,
                money: money,
                onTap: () => _openPeriod(context, budget, group),
              ),
          ];
        },
      ),
    ];
  }
}

/// Satu kartu periode riwayat: label rentang, jumlah transaksi, dan total.
class _PeriodCard extends StatelessWidget {
  const _PeriodCard({
    required this.group,
    required this.money,
    required this.onTap,
  });

  final BudgetPeriodGroup group;
  final MoneyFormat money;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('budget_period_${group.range.start}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.range.label,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${group.lines.length} transaksi',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Text(
                '-${money.plain(group.total)}',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyExpenses extends StatelessWidget {
  const _EmptyExpenses({required this.categories});

  final List<String> categories;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final names = categories.isEmpty
        ? 'kategori anggaran ini'
        : categories.join(', ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 56,
            color: theme.colorScheme.outline,
          ),
          const SizedBox(height: 12),
          Text(
            'Belum ada pembelian',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Pengeluaran dengan kategori $names akan muncul di sini.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _MissingBudget extends StatelessWidget {
  const _MissingBudget();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off, size: 56),
            const SizedBox(height: 12),
            Text(
              'Anggaran tidak ditemukan',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            const Text(
              'Anggaran ini mungkin sudah dihapus.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('Kembali'),
            ),
          ],
        ),
      ),
    );
  }
}
