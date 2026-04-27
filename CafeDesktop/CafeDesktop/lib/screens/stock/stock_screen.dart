import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/stock_api.dart';
import '../../core/layout.dart';
import '../../core/models/models.dart';
import '../../core/providers/stock_providers.dart';
import '../../core/theme.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/search_field.dart';
import '../../widgets/skeleton.dart';

class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({super.key});

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

enum _StockFilter { all, low }

class _StockScreenState extends ConsumerState<StockScreen> {
  _StockFilter _filter = _StockFilter.all;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(stockItemsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Склад'),
        actions: [
          IconButton(
            tooltip: 'Обновить',
            onPressed: () => ref.invalidate(stockItemsProvider),
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 4),
          FilledButton.icon(
            onPressed: () => _openEditor(context),
            icon: const Icon(Icons.add),
            label: const Text('Продукт'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          _FiltersBar(
            filter: _filter,
            query: _query,
            onFilter: (f) => setState(() => _filter = f),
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
                  onRetry: () => ref.invalidate(stockItemsProvider),
                ),
                data: (list) => _StockList(
                  items: _apply(list),
                  onEdit: (it) => _openEditor(context, edit: it),
                  onReceipt: (it) => _openReceipt(context, it),
                  onWriteOff: (it) => _openWriteOff(context, it),
                  onDelete: (it) => _deleteItem(context, it),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<StockItem> _apply(List<StockItem> list) {
    Iterable<StockItem> out = list;
    if (_filter == _StockFilter.low) out = out.where((e) => e.isLow);
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      out = out.where((e) => e.name.toLowerCase().contains(q));
    }
    return out.toList();
  }

  Future<void> _openEditor(BuildContext context, {StockItem? edit}) async {
    final saved = await showAdaptiveSheet<bool>(
      context,
      builder: (_) => _StockEditorSheet(item: edit),
    );
    if (saved == true) ref.invalidate(stockItemsProvider);
  }

  Future<void> _openReceipt(BuildContext context, StockItem it) async {
    final saved = await showAdaptiveSheet<bool>(
      context,
      builder: (_) => _ReceiptSheet(item: it),
    );
    if (saved == true) ref.invalidate(stockItemsProvider);
  }

  Future<void> _openWriteOff(BuildContext context, StockItem it) async {
    final saved = await showAdaptiveSheet<bool>(
      context,
      builder: (_) => _WriteOffSheet(item: it),
    );
    if (saved == true) ref.invalidate(stockItemsProvider);
  }

  Future<void> _deleteItem(BuildContext context, StockItem it) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Удалить «${it.name}»?',
      message: 'Продукт будет удалён со склада.',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(stockApiProvider).delete(it.id);
      if (!context.mounted) return;
      ref.invalidate(stockItemsProvider);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    }
  }
}

class _FiltersBar extends StatelessWidget {
  const _FiltersBar({
    required this.filter,
    required this.query,
    required this.onFilter,
    required this.onQuery,
  });

  final _StockFilter filter;
  final String query;
  final ValueChanged<_StockFilter> onFilter;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ChoiceChip(
            label: const Text('Все'),
            selected: filter == _StockFilter.all,
            onSelected: (_) => onFilter(_StockFilter.all),
          ),
          ChoiceChip(
            label: const Text('Низкий остаток'),
            selected: filter == _StockFilter.low,
            onSelected: (_) => onFilter(_StockFilter.low),
          ),
          SizedBox(
            width: 320,
            child: SearchField(
              hint: 'Поиск по названию…',
              initialValue: query,
              onChanged: onQuery,
            ),
          ),
        ],
      ),
    );
  }
}

class _StockList extends StatelessWidget {
  const _StockList({
    required this.items,
    required this.onEdit,
    required this.onReceipt,
    required this.onWriteOff,
    required this.onDelete,
  });

  final List<StockItem> items;
  final ValueChanged<StockItem> onEdit;
  final ValueChanged<StockItem> onReceipt;
  final ValueChanged<StockItem> onWriteOff;
  final ValueChanged<StockItem> onDelete;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Нет товаров', style: AppTextStyles.bodyMuted),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final it = items[i];
        return _StockCard(
          item: it,
          onEdit: () => onEdit(it),
          onReceipt: () => onReceipt(it),
          onWriteOff: () => onWriteOff(it),
          onDelete: () => onDelete(it),
        );
      },
    );
  }
}

class _StockCard extends StatelessWidget {
  const _StockCard({
    required this.item,
    required this.onEdit,
    required this.onReceipt,
    required this.onWriteOff,
    required this.onDelete,
  });

  final StockItem item;
  final VoidCallback onEdit;
  final VoidCallback onReceipt;
  final VoidCallback onWriteOff;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final low = item.isLow;
    final qtyColor = low ? AppColors.warning : AppColors.success;
    return Card(
      clipBehavior: Clip.hardEdge,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: LayoutBuilder(builder: (context, c) {
            final wide = c.maxWidth >= 720;
            final nameBlock = Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: qtyColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    low ? Icons.warning_amber : Icons.inventory_2_outlined,
                    color: qtyColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'мин: ${_fmtQty(item.minQuantity)} ${item.unit}  ·  '
                        '${formatMoney(item.pricePerKg)} / ${item.unit}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );

            final qtyBlock = Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${_fmtQty(item.quantity)} ${item.unit}',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: qtyColor),
                ),
                if (low)
                  const Text('низкий остаток',
                      style: TextStyle(
                          fontSize: 10,
                          color: AppColors.warning,
                          fontWeight: FontWeight.w600)),
              ],
            );

            final actions = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Приход',
                  onPressed: onReceipt,
                  icon: const Icon(Icons.add_box_outlined),
                  color: AppColors.success,
                ),
                IconButton(
                  tooltip: 'Списание',
                  onPressed: onWriteOff,
                  icon: const Icon(Icons.remove_circle_outline),
                  color: AppColors.warning,
                ),
                IconButton(
                  tooltip: 'Изменить',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Удалить',
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                  color: AppColors.danger,
                ),
              ],
            );

            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(flex: 5, child: nameBlock),
                  const SizedBox(width: 12),
                  qtyBlock,
                  const SizedBox(width: 12),
                  actions,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: nameBlock),
                    const SizedBox(width: 8),
                    qtyBlock,
                  ],
                ),
                const SizedBox(height: 4),
                Align(alignment: Alignment.centerRight, child: actions),
              ],
            );
          }),
        ),
      ),
    );
  }

  static String _fmtQty(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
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
              const Icon(Icons.error_outline, size: 40, color: AppColors.danger),
              const SizedBox(height: 8),
              Text(error, style: AppTextStyles.bodyMuted, textAlign: TextAlign.center),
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

// ── Редактор продукта ────────────────────────────────────────────────────
class _StockEditorSheet extends ConsumerStatefulWidget {
  const _StockEditorSheet({this.item});
  final StockItem? item;

  @override
  ConsumerState<_StockEditorSheet> createState() => _StockEditorSheetState();
}

class _StockEditorSheetState extends ConsumerState<_StockEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _unit;
  late final TextEditingController _qty;
  late final TextEditingController _minQty;
  late final TextEditingController _price;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _name = TextEditingController(text: it?.name ?? '');
    _unit = TextEditingController(text: it?.unit ?? 'кг');
    _qty = TextEditingController(
        text: it == null ? '' : it.quantity.toStringAsFixed(2));
    _minQty = TextEditingController(
        text: it == null ? '' : it.minQuantity.toStringAsFixed(2));
    _price = TextEditingController(
        text: it == null ? '' : it.pricePerKg.toStringAsFixed(2));
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _qty.dispose();
    _minQty.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Введите название')));
      return;
    }
    setState(() => _saving = true);
    try {
      final api = ref.read(stockApiProvider);
      final qty = double.tryParse(_qty.text.replaceAll(',', '.')) ?? 0;
      final minQty = double.tryParse(_minQty.text.replaceAll(',', '.')) ?? 0;
      final price = double.tryParse(_price.text.replaceAll(',', '.')) ?? 0;
      if (widget.item == null) {
        await api.create(
          name: _name.text.trim(),
          unit: _unit.text.trim().isEmpty ? 'кг' : _unit.text.trim(),
          quantity: qty,
          minQuantity: minQty,
          pricePerKg: price,
        );
      } else {
        await api.update(
          widget.item!.id,
          name: _name.text.trim(),
          unit: _unit.text.trim().isEmpty ? 'кг' : _unit.text.trim(),
          quantity: qty,
          minQuantity: minQty,
          pricePerKg: price,
        );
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
    return _sheetScaffold(
      title: widget.item == null ? 'Новый продукт' : 'Редактирование',
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Название')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: TextField(
                    controller: _unit,
                    decoration:
                        const InputDecoration(labelText: 'Ед. изм. (кг/шт/л)'))),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _qty,
                decoration: const InputDecoration(labelText: 'Остаток'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [_numFmt],
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _minQty,
                decoration: const InputDecoration(labelText: 'Мин. остаток'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [_numFmt],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _price,
                decoration: const InputDecoration(labelText: 'Цена за ед.'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [_numFmt],
              ),
            ),
          ]),
          const SizedBox(height: 20),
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
    );
  }
}

// ── Приход ──────────────────────────────────────────────────────────────
class _ReceiptSheet extends ConsumerStatefulWidget {
  const _ReceiptSheet({required this.item});
  final StockItem item;

  @override
  ConsumerState<_ReceiptSheet> createState() => _ReceiptSheetState();
}

class _ReceiptSheetState extends ConsumerState<_ReceiptSheet> {
  final _qty = TextEditingController();
  final _price = TextEditingController();
  final _supplier = TextEditingController();
  final _invoice = TextEditingController();
  final _note = TextEditingController();
  bool _isDebt = false;
  bool _saving = false;

  @override
  void dispose() {
    _qty.dispose();
    _price.dispose();
    _supplier.dispose();
    _invoice.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final qty = double.tryParse(_qty.text.replaceAll(',', '.'));
    if (qty == null || qty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Введите количество')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(stockApiProvider).addReceipt(
            stockItemId: widget.item.id,
            quantity: qty,
            pricePerUnit: double.tryParse(_price.text.replaceAll(',', '.')),
            supplier: _supplier.text.trim().isEmpty ? null : _supplier.text.trim(),
            invoiceNumber:
                _invoice.text.trim().isEmpty ? null : _invoice.text.trim(),
            note: _note.text.trim().isEmpty ? null : _note.text.trim(),
            isDebt: _isDebt,
          );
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
    return _sheetScaffold(
      title: 'Приход: ${widget.item.name}',
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            Expanded(
              child: TextField(
                controller: _qty,
                decoration:
                    InputDecoration(labelText: 'Количество (${widget.item.unit})'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [_numFmt],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _price,
                decoration: const InputDecoration(labelText: 'Цена за ед.'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [_numFmt],
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextField(
              controller: _supplier,
              decoration: const InputDecoration(labelText: 'Поставщик')),
          const SizedBox(height: 12),
          TextField(
              controller: _invoice,
              decoration: const InputDecoration(labelText: '№ накладной')),
          const SizedBox(height: 12),
          TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Комментарий'),
              maxLines: 2),
          const SizedBox(height: 12),
          SwitchListTile(
            value: _isDebt,
            onChanged: (v) => setState(() => _isDebt = v),
            title: const Text('В долг (создать счёт поставщика)'),
            subtitle: const Text('Без долга — сразу фиксируется оплата в кассе'),
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Оприходовать'),
          ),
        ],
      ),
    );
  }
}

// ── Списание ────────────────────────────────────────────────────────────
class _WriteOffSheet extends ConsumerStatefulWidget {
  const _WriteOffSheet({required this.item});
  final StockItem item;

  @override
  ConsumerState<_WriteOffSheet> createState() => _WriteOffSheetState();
}

class _WriteOffSheetState extends ConsumerState<_WriteOffSheet> {
  final _qty = TextEditingController();
  final _reason = TextEditingController(text: 'Порча / недостача');
  bool _saving = false;

  @override
  void dispose() {
    _qty.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final qty = double.tryParse(_qty.text.replaceAll(',', '.'));
    if (qty == null || qty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Введите количество')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(stockApiProvider).writeOff(
            stockItemId: widget.item.id,
            quantity: qty,
            reason: _reason.text.trim().isEmpty ? null : _reason.text.trim(),
          );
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
    return _sheetScaffold(
      title: 'Списание: ${widget.item.name}',
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          Text(
              'Текущий остаток: ${widget.item.quantity.toStringAsFixed(2)} ${widget.item.unit}',
              style: AppTextStyles.bodyMuted),
          const SizedBox(height: 12),
          TextField(
            controller: _qty,
            decoration: InputDecoration(
                labelText: 'Списать (${widget.item.unit})'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [_numFmt],
          ),
          const SizedBox(height: 12),
          TextField(
              controller: _reason,
              decoration: const InputDecoration(labelText: 'Причина')),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Списать'),
          ),
        ],
      ),
    );
  }
}

// ── Вспомогательное ─────────────────────────────────────────────────────
final _numFmt = FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'));

Widget _sheetScaffold({required String title, required Widget child}) {
  return SafeArea(
    top: false,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Row(children: [
            Expanded(child: Text(title, style: AppTextStyles.h2)),
            Builder(
              builder: (ctx) => IconButton(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close),
              ),
            ),
          ]),
        ),
        Flexible(child: child),
      ],
    ),
  );
}
