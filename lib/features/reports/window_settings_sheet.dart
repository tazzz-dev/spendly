import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/dates.dart';
import '../../data/providers.dart';
import '../../domain/report_rules.dart';
import '../../domain/report_window.dart';

/// Membuka lembar setelan jendela tab Custom.
Future<void> openWindowSettings(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const WindowSettingsSheet(),
  );
}

/// Setelan dua jendela tab Custom: dana dan pengeluaran.
///
/// Setiap jendela dipilih dengan hari mulai dan hari selesai; panjangnya
/// dihitung melingkar sehingga Mulai = Selesai berarti satu hari (SPEC L-8).
class WindowSettingsSheet extends ConsumerStatefulWidget {
  const WindowSettingsSheet({super.key});

  @override
  ConsumerState<WindowSettingsSheet> createState() =>
      _WindowSettingsSheetState();
}

class _WindowSettingsSheetState extends ConsumerState<WindowSettingsSheet> {
  late int _incomeStart;
  late int _incomeEnd;
  late int _expenseStart;
  late int _expenseEnd;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final config = ref.read(reportConfigProvider).value ?? const ReportConfig();
    _incomeStart = config.incomeStart;
    _incomeEnd = config.incomeEnd;
    _expenseStart = config.expenseStart;
    _expenseEnd = config.expenseEnd;
  }

  WeekdayWindow get _income => WeekdayWindow(start: _incomeStart, end: _incomeEnd);

  WeekdayWindow get _expense =>
      WeekdayWindow(start: _expenseStart, end: _expenseEnd);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = AppDate.today();
    final expenseRange = _expense.rangeFor(today);
    final incomeRange = _income.endingOnOrBefore(expenseRange.end);

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Jendela Custom', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Atur hari yang dihitung. Panjang jendela dihitung melingkar: '
              'Mulai = Selesai berarti satu hari.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text('Pemasukan', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _DayDropdown(
                    key: const Key('custom_income_start'),
                    label: 'Hari Mulai',
                    value: _incomeStart,
                    onChanged: (value) =>
                        setState(() => _incomeStart = value),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DayDropdown(
                    key: const Key('custom_income_end'),
                    label: 'Hari Selesai',
                    value: _incomeEnd,
                    onChanged: (value) => setState(() => _incomeEnd = value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Panjang ${_income.length} hari · ${_income.label}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text('Pengeluaran', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _DayDropdown(
                    key: const Key('custom_expense_start'),
                    label: 'Hari Mulai',
                    value: _expenseStart,
                    onChanged: (value) =>
                        setState(() => _expenseStart = value),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DayDropdown(
                    key: const Key('custom_expense_end'),
                    label: 'Hari Selesai',
                    value: _expenseEnd,
                    onChanged: (value) => setState(() => _expenseEnd = value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Panjang ${_expense.length} hari · ${_expense.label}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Siklus sekarang', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 6),
                    Text(
                      'Dana: ${incomeRange.compactLabel}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    Text(
                      'Pengeluaran: ${expenseRange.compactLabel}',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  key: const Key('custom_window_reset'),
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _incomeStart = ReportRules.defaultIncomeStart;
                          _incomeEnd = ReportRules.defaultIncomeEnd;
                          _expenseStart = ReportRules.defaultExpenseStart;
                          _expenseEnd = ReportRules.defaultExpenseEnd;
                        }),
                  child: const Text('Kembalikan bawaan'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const Key('custom_window_save'),
                  onPressed: _busy ? null : _save,
                  child: Text(_busy ? 'Menyimpan…' : 'Simpan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final config = ref.read(reportConfigProvider).value ?? const ReportConfig();
    final navigator = Navigator.of(context);
    try {
      await ref
          .read(reportSettingsRepositoryProvider)
          .save(
            config.copyWith(
              incomeStart: _incomeStart,
              incomeEnd: _incomeEnd,
              expenseStart: _expenseStart,
              expenseEnd: _expenseEnd,
            ),
          );
      if (!mounted) return;
      navigator.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan jendela: $error')),
      );
    }
  }
}

class _DayDropdown extends StatelessWidget {
  const _DayDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  static const List<String> _names = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<int>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      items: [
        for (var index = 1; index <= 7; index++)
          DropdownMenuItem(value: index, child: Text(_names[index - 1])),
      ],
      onChanged: (picked) {
        if (picked != null) onChanged(picked);
      },
    );
  }
}
