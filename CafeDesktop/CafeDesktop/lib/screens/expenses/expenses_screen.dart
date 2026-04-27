import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/expenses_api.dart';
import '../../core/layout.dart';
import '../../core/models/models.dart';
import '../../core/providers/expenses_providers.dart';
import '../../core/theme.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/search_field.dart';
import '../../widgets/skeleton.dart';

class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  DateTime _day = DateTime.now();
  String? _category;
  String _query = '';

  String get _dayIso => DateFormat('yyyy-MM-dd').format(_day);

  ExpensesFilter get _filter =>
      ExpensesFilter(day: _dayIso, category: _category);

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(expenseCategoriesProvider);
    final items = ref.watch(expensesProvider(_filter));
    final summary = ref.watch(expensesSummaryProvider(_dayIso));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Расходы'),
        actions: [
          IconButton(
            tooltip: 'Обновить',
            onPressed: () {
              ref.invalidate(expensesProvider(_filter));
              ref.invalidate(expensesSummaryProvider(_dayIso));
            },
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 4),
          FilledButton.icon(
            onPressed: () => _openEditor(context),
            icon: const Icon(Icons.add),
            label: const Text('Расход'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          _Header(
            day: _day,
            onPickDay: _pickDay,
            summary: summary,
          ),
          _FiltersBar(
            category: _category,
            query: _query,
            categories: categories.valueOrNull ?? const [],
            onCategory: (v) => setState(() => _category = v),
            onQuery: (q) => setState(() => _query = q),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: items.when(
                skipLoadingOnReload: true,
          loading: () => const ListSkeleton(),
                error: (err, _) => _ErrorState(
                  error: '$err',
                  onRetry: () => ref.invalidate(expensesProvider(_filter)),
                ),
                data: (list) => _ExpensesList(
                  items: _apply(list),
                  onEdit: (e) => _openEditor(context, edit: e),
                  onDelete: (e) => _deleteExpense(context, e),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _day = picked);
  }

  List<Expense> _apply(List<Expense> src) {
    if (_query.isEmpty) return src;
    final q = _query.toLowerCase();
    return src
        .where((e) =>
            e.title.toLowerCase().contains(q) ||
            (e.supplier?.toLowerCase().contains(q) ?? false) ||
            e.categoryName.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _openEditor(BuildContext context, {Expense? edit}) async {
    final saved = await showAdaptiveSheet<bool>(
      context,
      builder: (_) => _ExpenseEditorSheet(item: edit, dayIso: _dayIso),
    );
    if (saved == true) {
      ref.invalidate(expensesProvider(_filter));
      ref.invalidate(expensesSummaryProvider(_dayIso));
    }
  }

  Future<void> _deleteExpense(BuildContext context, Expense e) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Удалить расход?',
      message: '«${e.title}» на ${formatMoney(e.amount)}',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(expensesApiProvider).delete(e.id);
      if (!context.mounted) return;
      ref.invalidate(expensesProvider(_filter));
      ref.invalidate(expensesSummaryProvider(_dayIso));
    } catch (err) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $err')));
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.day,
    required this.onPickDay,
    required this.summary,
  });

  final DateTime day;
  final VoidCallback onPickDay;
  final AsyncValue<Map<String, dynamic>> summary;

  @override
  Widget build(BuildContext context) {
    final s = summary.valueOrNull;
    final total = (s?['total'] as num?)?.toDouble() ?? 0;
    final operational = (s?['operational_total'] as num?)?.toDouble() ?? 0;
    final owner = (s?['owner_withdrawals'] as num?)?.toDouble() ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            onPressed: onPickDay,
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text(DateFormat('dd.MM.yyyy').format(day)),
          ),
          _chip('Всего: ${formatMoney(total)}', AppColors.info),
          _chip('Операционные: ${formatMoney(operational)}', AppColors.primary),
          _chip('Изъятия: ${formatMoney(owner)}', AppColors.warning),
        ],
      ),
    );
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Text(text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      );
}

class _FiltersBar extends StatelessWidget {
  const _FiltersBar({
    required this.category,
    required this.query,
    required this.categories,
    required this.onCategory,
    required this.onQuery,
  });

  final String? category;
  final String query;
  final List<ExpenseCategory> categories;
  final ValueChanged<String?> onCategory;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 220,
            child: DropdownButtonFormField<String?>(
              value: category,
              decoration: const InputDecoration(labelText: 'Категория'),
              isDense: true,
              items: <DropdownMenuItem<String?>>[
                const DropdownMenuItem(value: null, child: Text('Все')),
                ...categories.map(
                  (c) => DropdownMenuItem(value: c.key, child: Text(c.name)),
                ),
              ],
              onChanged: onCategory,
            ),
          ),
          SizedBox(
            width: 320,
            child: SearchField(
              hint: 'Поиск…',
              initialValue: query,
              onChanged: onQuery,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpensesList extends StatelessWidget {
  const _ExpensesList({
    required this.items,
    required this.onEdit,
    required this.onDelete,
  });

  final List<Expense> items;
  final ValueChanged<Expense> onEdit;
  final ValueChanged<Expense> onDelete;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Нет расходов за выбранный день',
              style: AppTextStyles.bodyMuted),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final e = items[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 280,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.title,
                          style: AppTextStyles.h3,
                          overflow: TextOverflow.ellipsis),
                      if (e.note != null && e.note!.isNotEmpty)
                        Text(e.note!, style: AppTextStyles.caption),
                    ],
                  ),
                ),
                _chip(e.categoryName, AppColors.primary),
                if (e.ownerWithdrawal) _chip('Изъятие', AppColors.warning),
                _chip(formatMoney(e.amount), AppColors.info),
                IconButton(
                  tooltip: 'Изменить',
                  onPressed: () => onEdit(e),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Удалить',
                  onPressed: () => onDelete(e),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Text(text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.error, required this.onRetry});
  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  size: 40, color: AppColors.danger),
              const SizedBox(height: 8),
              Text(error,
                  style: AppTextStyles.bodyMuted,
                  textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
}

// ── Редактор ────────────────────────────────────────────────────────────
class _ExpenseEditorSheet extends ConsumerStatefulWidget {
  const _ExpenseEditorSheet({this.item, required this.dayIso});
  final Expense? item;
  final String dayIso;

  @override
  ConsumerState<_ExpenseEditorSheet> createState() =>
      _ExpenseEditorSheetState();
}

class _ExpenseEditorSheetState extends ConsumerState<_ExpenseEditorSheet> {
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late final TextEditingController _supplier;
  late final TextEditingController _note;
  String _category = 'other';
  bool _ownerWithdrawal = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _title = TextEditingController(text: it?.title ?? '');
    _amount = TextEditingController(
        text: it == null ? '' : it.amount.toStringAsFixed(2));
    _supplier = TextEditingController(text: it?.supplier ?? '');
    _note = TextEditingController(text: it?.note ?? '');
    _category = it?.category ?? 'other';
    _ownerWithdrawal = it?.ownerWithdrawal ?? false;
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _supplier.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Введите название')));
      return;
    }
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Введите сумму')));
      return;
    }
    setState(() => _saving = true);
    try {
      final api = ref.read(expensesApiProvider);
      if (widget.item == null) {
        await api.create(
          title: _title.text.trim(),
          amount: amount,
          category: _category,
          supplier: _supplier.text.trim().isEmpty ? null : _supplier.text.trim(),
          note: _note.text.trim().isEmpty ? null : _note.text.trim(),
          dayDate: widget.dayIso,
          ownerWithdrawal: _ownerWithdrawal,
        );
      } else {
        await api.update(widget.item!.id, {
          'title': _title.text.trim(),
          'amount': amount,
          'category': _category,
          'supplier': _supplier.text.trim().isEmpty ? null : _supplier.text.trim(),
          'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
          'owner_withdrawal': _ownerWithdrawal,
        });
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(expenseCategoriesProvider);
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
            child: Row(children: [
              Expanded(
                child: Text(
                    widget.item == null ? 'Новый расход' : 'Редактирование',
                    style: AppTextStyles.h2),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ]),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                    controller: _title,
                    decoration: const InputDecoration(labelText: 'Название')),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _amount,
                      decoration:
                          const InputDecoration(labelText: 'Сумма'),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: categoriesAsync.when(
                      skipLoadingOnReload: true,
          loading: () => const SizedBox(height: 40),
                      error: (_, __) => const SizedBox(height: 40),
                      data: (cats) => DropdownButtonFormField<String>(
                        value: _category,
                        decoration:
                            const InputDecoration(labelText: 'Категория'),
                        isDense: true,
                        items: cats
                            .map((c) => DropdownMenuItem(
                                value: c.key, child: Text(c.name)))
                            .toList(),
                        onChanged: (v) => setState(() => _category = v ?? 'other'),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                TextField(
                    controller: _supplier,
                    decoration:
                        const InputDecoration(labelText: 'Поставщик')),
                const SizedBox(height: 12),
                TextField(
                    controller: _note,
                    decoration:
                        const InputDecoration(labelText: 'Комментарий'),
                    maxLines: 2),
                const SizedBox(height: 12),
                SwitchListTile(
                  value: _ownerWithdrawal,
                  onChanged: (v) => setState(() => _ownerWithdrawal = v),
                  title: const Text('Личное изъятие владельца'),
                  subtitle: const Text(
                      'Не учитывается в операционных расходах / P&L'),
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Сохранить'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
