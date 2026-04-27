import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/orders_api.dart';
import '../../core/models/models.dart';
import '../../core/pdf_export.dart';
import '../../core/providers/menu_providers.dart';
import '../../core/theme.dart';
import '../../core/layout.dart';

class _DraftItem {
  _DraftItem({
    required this.menuItem,
    required this.quantity,
    this.comment,
    this.existingId,
  });

  MenuItem menuItem;
  int quantity;
  String? comment;
  int? existingId;

  Money get subtotal => menuItem.price * quantity;
}

/// Редактирование позиций открытого заказа + печать KOT.
class EditOrderDialog extends ConsumerStatefulWidget {
  const EditOrderDialog({super.key, required this.order});

  final OrderDTO order;

  @override
  ConsumerState<EditOrderDialog> createState() => _EditOrderDialogState();
}

class _EditOrderDialogState extends ConsumerState<EditOrderDialog> {
  late List<_DraftItem> _items;
  bool _saving = false;
  bool _printing = false;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _items = widget.order.items
        .where((i) => !i.isCancelled)
        .map((i) => _DraftItem(
              menuItem: MenuItem(
                id: i.menuItemId,
                nameRu: i.name,
                category: i.category,
                price: i.price,
                emoji: '🍽️',
                isAvailable: true,
              ),
              quantity: i.quantity.round(),
              comment: i.comment,
              existingId: i.id,
            ))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final menu = ref.watch(menuItemsProvider);
    final total =
        _items.fold<Money>(0, (sum, it) => sum + it.subtotal);
    return Dialog(
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 900, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Редактировать заказ №${widget.order.orderNumber}',
                      style: AppTextStyles.h2,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 3, child: _menuPanel(menu)),
                    const VerticalDivider(),
                    Expanded(flex: 2, child: _cartPanel(total)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton.icon(
                    icon: _printing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child:
                                CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.restaurant_menu, size: 18),
                    label: const Text('Печать на кухню'),
                    onPressed: _printing ? null : _printKitchen,
                  ),
                  Row(children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Отмена'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      icon: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.save_outlined, size: 18),
                      label: const Text('Сохранить'),
                      onPressed: _saving ? null : _save,
                    ),
                  ]),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuPanel(AsyncValue<List<MenuItem>> menu) {
    return Column(
      children: [
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Поиск блюда…',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: menu.when(
            skipLoadingOnReload: true,
          loading: () =>
                const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Ошибка меню: $e')),
            data: (items) {
              final filtered = items
                  .where((m) =>
                      m.isAvailable &&
                      (_search.isEmpty ||
                          m.nameRu.toLowerCase().contains(_search)))
                  .toList();
              return Scrollbar(
                child: ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final m = filtered[i];
                    return ListTile(
                      dense: true,
                      leading: Text(m.emoji,
                          style: const TextStyle(fontSize: 20)),
                      title: Text(m.nameRu),
                      subtitle: Text(formatMoney(m.price),
                          style: AppTextStyles.caption),
                      trailing: IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () => _addItem(m),
                      ),
                      onTap: () => _addItem(m),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _cartPanel(Money total) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Позиции заказа', style: AppTextStyles.h3),
        const SizedBox(height: 8),
        Expanded(
          child: _items.isEmpty
              ? const Center(
                  child: Text('Пусто — добавьте блюда из меню слева'),
                )
              : Scrollbar(
                  child: ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const Divider(height: 8),
                    itemBuilder: (_, i) {
                      final it = _items[i];
                      return Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(it.menuItem.nameRu,
                                    style: AppTextStyles.body),
                                Text(
                                  '${formatMoney(it.menuItem.price)} × ${it.quantity}'
                                  ' = ${formatMoney(it.subtotal)}',
                                  style: AppTextStyles.caption,
                                ),
                                if (it.comment != null &&
                                    it.comment!.isNotEmpty)
                                  Text('— ${it.comment!}',
                                      style: AppTextStyles.caption),
                              ],
                            ),
                          ),
                          IconButton(
                            iconSize: 18,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.remove),
                            onPressed: () => _changeQty(i, -1),
                          ),
                          Text('${it.quantity}',
                              style: AppTextStyles.body),
                          IconButton(
                            iconSize: 18,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.add),
                            onPressed: () => _changeQty(i, 1),
                          ),
                          IconButton(
                            iconSize: 18,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.notes, size: 16),
                            tooltip: 'Комментарий',
                            onPressed: () => _editComment(i),
                          ),
                          IconButton(
                            iconSize: 18,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.delete_outline,
                                color: AppColors.danger),
                            onPressed: () =>
                                setState(() => _items.removeAt(i)),
                          ),
                        ],
                      );
                    },
                  ),
                ),
        ),
        const Divider(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Итого', style: AppTextStyles.h3),
            Text(formatMoney(total), style: AppTextStyles.h2),
          ],
        ),
      ],
    );
  }

  void _addItem(MenuItem m) {
    setState(() {
      final existing = _items.indexWhere((it) => it.menuItem.id == m.id);
      if (existing >= 0) {
        _items[existing].quantity += 1;
      } else {
        _items.add(_DraftItem(menuItem: m, quantity: 1));
      }
    });
  }

  void _changeQty(int i, int delta) {
    setState(() {
      final q = _items[i].quantity + delta;
      if (q <= 0) {
        _items.removeAt(i);
      } else {
        _items[i].quantity = q;
      }
    });
  }

  Future<void> _editComment(int i) async {
    final ctl = TextEditingController(text: _items[i].comment ?? '');
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Комментарий к позиции'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Без лука, острее…'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctl.text.trim()),
              child: const Text('Сохранить')),
        ],
      ),
    );
    if (res == null) return;
    setState(() => _items[i].comment = res.isEmpty ? null : res);
  }

  Future<void> _save() async {
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Заказ не может быть пустым')));
      return;
    }
    setState(() => _saving = true);
    try {
      final payload = _items
          .map((it) => {
                'menu_item_id': it.menuItem.id,
                'quantity': it.quantity,
                'price': it.menuItem.price.toDouble(),
                if (it.comment != null) 'comment': it.comment,
              })
          .toList();
      await ref
          .read(ordersApiProvider)
          .updateItems(widget.order.id, payload);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Ошибка сохранения: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _printKitchen() async {
    setState(() => _printing = true);
    try {
      final draftOrder = OrderDTO(
        id: widget.order.id,
        orderNumber: widget.order.orderNumber,
        status: widget.order.status,
        type: widget.order.type,
        totalAmount:
            _items.fold<Money>(0, (s, it) => s + it.subtotal),
        discountAmount: 0,
        createdAt: widget.order.createdAt,
        table: widget.order.table,
        waiter: widget.order.waiter,
        comment: widget.order.comment,
        items: _items
            .asMap()
            .entries
            .map((e) => OrderItemDTO(
                  id: e.value.existingId ?? e.key,
                  menuItemId: e.value.menuItem.id,
                  name: e.value.menuItem.nameRu,
                  quantity: e.value.quantity.toDouble(),
                  price: e.value.menuItem.price,
                  comment: e.value.comment,
                ))
            .toList(),
      );
      await PdfExport.printKitchenTicket(order: draftOrder);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Ошибка печати: $e')));
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }
}
