import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/providers.dart';
import '../../domain/budget.dart';

/// Form tambah/ubah anggaran. Satu anggaran boleh mencakup beberapa kategori.
class BudgetFormScreen extends ConsumerStatefulWidget {
  const BudgetFormScreen({super.key, this.budget});

  /// `null` berarti anggaran baru.
  final CategoryBudget? budget;

  @override
  ConsumerState<BudgetFormScreen> createState() => _BudgetFormScreenState();
}

class _BudgetFormScreenState extends ConsumerState<BudgetFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late Set<String> _selected;
  late BudgetPeriod _period;
  String? _categoryError;
  bool _busy = false;

  bool get _isEditing => widget.budget != null;

  @override
  void initState() {
    super.initState();
    _selected = {...?widget.budget?.categories};
    _title = TextEditingController(text: widget.budget?.title ?? '');
    _amount = TextEditingController(
      text: widget.budget == null
          ? ''
          : MoneyInputFormatter.formatValue(widget.budget!.amount),
    );
    _period = widget.budget?.period ?? BudgetPeriod.weekly;
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options =
        ref.watch(budgetCategoryOptionsProvider).value ?? const <String>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Ubah Anggaran' : 'Anggaran Baru'),
        actions: [
          if (_isEditing)
            IconButton(
              key: const Key('budget_delete'),
              tooltip: 'Hapus anggaran',
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              key: const Key('budget_title'),
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Judul',
                hintText: 'Contoh: Belanja mingguan',
                border: OutlineInputBorder(),
              ),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Judul wajib diisi.' : null,
            ),
            const SizedBox(height: 20),
            InkWell(
              key: const Key('budget_category_box'),
              onTap: _busy ? null : () => _pickCategories(options),
              borderRadius: BorderRadius.circular(4),
              child: InputDecorator(
                // Label selalu mengambang: isinya chip, bukan teks field biasa.
                isEmpty: false,
                decoration: InputDecoration(
                  labelText: 'Kategori',
                  errorText: _categoryError,
                  border: const OutlineInputBorder(),
                  suffixIcon: const Icon(Icons.expand_more),
                ),
                child: _selected.isEmpty
                    ? Text(
                        'Pilih satu atau beberapa kategori',
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(color: Theme.of(context).hintColor),
                      )
                    : Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final name in _selected)
                            InputChip(
                              label: Text(name),
                              onDeleted: _busy
                                  ? null
                                  : () => setState(() {
                                      _selected.remove(name);
                                      _categoryError = null;
                                    }),
                            ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              key: const Key('budget_amount'),
              controller: _amount,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: const [MoneyInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Batas pengeluaran',
                prefixText: 'Rp ',
                hintText: '300.000',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final amount = MoneyInput.tryParse(value ?? '');
                if (amount == null || amount <= 0) {
                  return 'Nominal harus lebih dari 0.';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            Text('Periode', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<BudgetPeriod>(
              key: const Key('budget_period'),
              showSelectedIcon: false,
              expandedInsets: EdgeInsets.zero,
              segments: const [
                ButtonSegment(
                  value: BudgetPeriod.weekly,
                  icon: Icon(Icons.view_week_outlined),
                  label: Text('Mingguan'),
                ),
                ButtonSegment(
                  value: BudgetPeriod.monthly,
                  icon: Icon(Icons.calendar_month_outlined),
                  label: Text('Bulanan'),
                ),
              ],
              selected: {_period},
              onSelectionChanged: (values) =>
                  setState(() => _period = values.first),
            ),
            const SizedBox(height: 10),
            Text(
              _period == BudgetPeriod.weekly
                  ? 'Dihitung Senin sampai Minggu, berulang tiap minggu.'
                  : 'Dihitung tanggal 1 sampai akhir bulan, berulang tiap bulan.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('budget_save'),
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Menyimpan…' : 'Simpan'),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickCategories(List<String> options) async {
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) =>
          _CategoryPickerSheet(options: options, initial: _selected),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selected = picked.toSet();
      _categoryError = null;
    });
  }

  Future<void> _save() async {
    if (_selected.isEmpty) {
      setState(() => _categoryError = 'Pilih minimal satu kategori.');
    }
    final formValid = _formKey.currentState!.validate();
    if (!formValid || _selected.isEmpty) return;

    final amount = MoneyInput.tryParse(_amount.text);
    if (amount == null || amount <= 0) return;

    final repository = ref.read(budgetRepositoryProvider);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _busy = true);
    try {
      await repository.save(
        id: widget.budget?.id,
        title: _title.text.trim(),
        categories: _selected.toList(),
        period: _period,
        amount: amount,
      );
      if (!mounted) return;
      navigator.pop();
    } on BudgetCategoryConflict catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal menyimpan anggaran: $error')),
      );
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus anggaran?'),
        content: const Text(
          'Anggaran dan kategori yang dipilih akan dihapus. Transaksi yang '
          'sudah ada tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('budget_delete_confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final repository = ref.read(budgetRepositoryProvider);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _busy = true);
    try {
      await repository.softDelete(widget.budget!.id);
      if (!mounted) return;
      navigator.pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal menghapus anggaran: $error')),
      );
    }
  }
}

/// Lembar pilih kategori jamak.
class _CategoryPickerSheet extends StatefulWidget {
  const _CategoryPickerSheet({required this.options, required this.initial});

  final List<String> options;
  final Set<String> initial;

  @override
  State<_CategoryPickerSheet> createState() => _CategoryPickerSheetState();
}

class _CategoryPickerSheetState extends State<_CategoryPickerSheet> {
  late final TextEditingController _custom;
  late Set<String> _selected;
  late List<String> _options;

  @override
  void initState() {
    super.initState();
    _custom = TextEditingController();
    _selected = {...widget.initial};
    _options = {...widget.options, ...widget.initial}.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _toggle(String name) {
    setState(() {
      final existing = _selected
          .where((value) => value.toLowerCase() == name.toLowerCase())
          .toList();
      if (existing.isEmpty) {
        _selected.add(name);
      } else {
        _selected.removeAll(existing);
      }
    });
  }

  void _addCustom() {
    final name = _custom.text.trim();
    if (name.isEmpty) return;
    setState(() {
      if (!_options.any((value) => value.toLowerCase() == name.toLowerCase())) {
        _options = {..._options, name}.toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      }
      if (!_selected.any(
        (value) => value.toLowerCase() == name.toLowerCase(),
      )) {
        _selected.add(name);
      }
      _custom.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pilih kategori',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  TextButton(
                    key: const Key('budget_category_done'),
                    onPressed: () =>
                        Navigator.of(context).pop(_selected.toList()),
                    child: const Text('Selesai'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('budget_new_category'),
                      controller: _custom,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addCustom(),
                      decoration: const InputDecoration(
                        labelText: 'Kategori baru',
                        hintText: 'Ketik lalu tambahkan',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const Key('budget_add_category'),
                    tooltip: 'Tambahkan kategori',
                    onPressed: _addCustom,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _options.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Belum ada kategori. Ketik kategori baru di atas.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _options.length,
                      itemBuilder: (context, index) {
                        final name = _options[index];
                        final checked = _selected.any(
                          (value) => value.toLowerCase() == name.toLowerCase(),
                        );
                        return CheckboxListTile(
                          key: Key('budget_category_option_$name'),
                          value: checked,
                          onChanged: (_) => _toggle(name),
                          title: Text(name),
                          controlAffinity: ListTileControlAffinity.leading,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
