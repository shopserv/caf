import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/ru.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/virtual_keyboard.dart';
import 'close_order_screen.dart';

/// Список активных заказов со ВСЕХ терминалов.
///
/// Сервер `/orders/active` возвращает все незавершённые заказы;
/// доступ к разделу контролируется правом `orders` при логине.
/// У принятого заказа больше нет переходов «готовится/готов»,
/// остались только действия «Редактировать», «Закрыть заказ»
/// и «Отменить». Редактирование позволяет добавлять/удалять позиции,
/// менять количество и переназначать стол — как в основной
/// десктопной программе.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  /// 'all' / 'dine' / 'takeaway' / 'mine' — фильтрация списка.
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final app = context.read<AppState>();
      app.refreshActiveOrders();
      if (app.menu.isEmpty) app.refreshMenu();
      if (app.tables.isEmpty) app.refreshTables();
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    var list = app.activeOrders;
    switch (_filter) {
      case 'dine':
        list = list.where((o) => o.orderType != 'takeaway').toList();
        break;
      case 'takeaway':
        list = list.where((o) => o.orderType == 'takeaway').toList();
        break;
      case 'mine':
        final myId = app.user?.id;
        list = list.where((o) => o.waiterId == myId).toList();
        break;
    }
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(L.navOrders,
                  style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 22,
                      fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              Text(
                'всего активных: ${app.activeOrders.length}',
                style: TextStyle(color: AppColors.textMuted),
              ),
              const Spacer(),
              for (final f in const [
                ['all', 'Все'],
                ['mine', 'Мои'],
                ['dine', 'В зале'],
                ['takeaway', 'На вынос'],
              ]) ...[
                PillButton(
                  label: f[1],
                  selected: _filter == f[0],
                  onTap: () => setState(() => _filter = f[0]),
                ),
                const SizedBox(width: 6),
              ],
              IconButton(
                onPressed: () => app.refreshActiveOrders(),
                icon: Icon(Icons.refresh, color: AppColors.text),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Text('Нет активных заказов',
                        style: TextStyle(color: AppColors.textMuted, fontSize: 16)),
                  )
                : LayoutBuilder(
                    builder: (ctx, c) {
                      final cross = (c.maxWidth / 360).floor().clamp(1, 4);
                      return GridView.builder(
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cross,
                          childAspectRatio: 0.9,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemCount: list.length,
                        itemBuilder: (_, i) => _OrderCard(order: list[i]),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final OrderInfo order;
  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('#${order.orderNumber}',
                  style: const TextStyle(
                      color: AppColors.gold,
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
              const Spacer(),
              StatusChip(
                label: 'Активен',
                color: AppColors.blue,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.table_bar_outlined,
                  color: AppColors.textMuted, size: 16),
              const SizedBox(width: 4),
              Text(
                  order.tableNumber == null
                      ? L.noTable
                      : '${L.table} ${order.tableNumber}',
                  style: TextStyle(color: AppColors.textDim)),
              const SizedBox(width: 10),
              Icon(
                order.orderType == 'takeaway'
                    ? Icons.shopping_bag_outlined
                    : Icons.restaurant_outlined,
                color: AppColors.textMuted,
                size: 16,
              ),
              const SizedBox(width: 4),
              Text(
                order.orderType == 'takeaway' ? L.takeaway : L.dineIn,
                style: TextStyle(color: AppColors.textDim, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.person_outline,
                  color: AppColors.textMuted, size: 16),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  order.waiterName ?? '—',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.textDim),
                ),
              ),
              if ((order.terminalId ?? '').isNotEmpty) ...[
                const SizedBox(width: 6),
                Icon(Icons.computer_outlined,
                    color: AppColors.textMuted, size: 14),
                const SizedBox(width: 2),
                Flexible(
                  child: Text(order.terminalId!,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: AppColors.textMuted, fontSize: 11)),
                ),
              ],
            ],
          ),
          Divider(color: AppColors.border2, height: 14),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: order.items.length,
              itemBuilder: (_, i) {
                final it = order.items[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text('${it.quantity}x',
                            style: TextStyle(
                                color: AppColors.text,
                                fontWeight: FontWeight.w700)),
                      ),
                      Expanded(
                        child: Text(it.name,
                            style: TextStyle(
                              color: it.isCancelled
                                  ? AppColors.textMuted
                                  : AppColors.text,
                              decoration: it.isCancelled
                                  ? TextDecoration.lineThrough
                                  : null,
                              fontSize: 13,
                            )),
                      ),
                      Text('${it.subtotal.toStringAsFixed(2)} m',
                          style: const TextStyle(
                              color: AppColors.gold, fontSize: 13)),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                order.createdAt == null
                    ? ''
                    : DateFormat('HH:mm').format(order.createdAt!.toLocal()),
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              const Spacer(),
              Text('${order.payable.toStringAsFixed(2)} m',
                  style: const TextStyle(
                      color: AppColors.gold,
                      fontSize: 18,
                      fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _sm(
                  'Редактировать',
                  AppColors.blue,
                  () => _edit(context),
                  icon: Icons.edit_outlined,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _sm(
                  L.navCloseOrder,
                  AppColors.gold,
                  () => _closeOrder(context),
                  icon: Icons.payments_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _sm('Отменить заказ', AppColors.red, () => _cancelOrder(context),
              icon: Icons.close),
        ],
      ),
    );
  }

  Widget _sm(String label, Color color, VoidCallback onTap,
      {IconData? icon}) {
    return Builder(
      builder: (ctx) => Material(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withValues(alpha: 0.7)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: color, size: 15),
                  const SizedBox(width: 6),
                ],
                Text(label,
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => EditOrderDialog(order: order),
    );
  }

  Future<void> _cancelOrder(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Отменить заказ?',
            style: TextStyle(color: AppColors.gold)),
        content: Text(
          'Заказ #${order.orderNumber} будет отменён.',
          style: TextStyle(color: AppColors.text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(L.no),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
            child: const Text(L.yes),
          ),
        ],
      ),
    );
    if (ok == true) {
      final app = context.read<AppState>();
      try {
        await app.api.cancelOrder(order.id);
        app.refreshActiveOrders();
      } on ApiException catch (e) {
        showToast(context, e.message, error: true);
      }
    }
  }

  Future<void> _closeOrder(BuildContext context) async {
    // Полноценный диалог закрытия заказа с теми же блоками, что и
    // десктопный pay_dialog: способы оплаты, скидка m/%, поле
    // «Получено» с расчётом сдачи, ввод должника и т.д.
    // Раньше здесь был мини-диалог из 4 кнопок без сдачи и скидки.
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) => Dialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, maxHeight: 720),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text('Закрытие заказа #${order.orderNumber}',
                        style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 18,
                            fontWeight: FontWeight.w700)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(dlgCtx),
                    icon: Icon(Icons.close, color: AppColors.text),
                  ),
                ],
              ),
              Divider(height: 1, color: AppColors.border2),
              Expanded(
                child: OrderPayDetail(
                  order: order,
                  onDone: () {
                    Navigator.of(dlgCtx).pop();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Диалог редактирования активного заказа.
///
/// Позволяет:
///   • сменить стол (или убрать — «вынос»);
///   • изменить количество у существующих позиций (-/+);
///   • удалить позицию;
///   • добавить новые позиции из меню.
///
/// Сохранение отправляет на сервер полный новый список позиций через
/// `PUT /orders/{id}/items` и, при изменении стола,
/// `PATCH /orders/{id}/table`.
class EditOrderDialog extends StatefulWidget {
  final OrderInfo order;
  const EditOrderDialog({super.key, required this.order});

  @override
  State<EditOrderDialog> createState() => _EditOrderDialogState();
}

class _EditOrderDialogState extends State<EditOrderDialog> {
  /// Рабочая копия позиций заказа.
  ///
  /// Используем структуру, совместимую с payload'ом сервера
  /// (`menu_item_id`, `name`, `quantity`, `price`, `subtotal`, `category`).
  late List<Map<String, dynamic>> _items;
  int? _tableId;
  int? _tableNumber;
  bool _saving = false;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tableId = widget.order.tableId;
    _tableNumber = widget.order.tableNumber;
    _items = widget.order.items
        .where((i) => !i.isCancelled)
        .map((i) => <String, dynamic>{
              'menu_item_id': i.menuItemId,
              'name': i.name,
              'category': i.category,
              'price': i.price,
              'quantity': i.quantity,
              'subtotal': i.price * i.quantity,
            })
        .toList();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  double get _total => _items.fold<double>(
      0, (s, e) => s + ((e['subtotal'] as num?)?.toDouble() ?? 0));

  void _recalc(Map<String, dynamic> row) {
    final q = (row['quantity'] as int);
    final p = (row['price'] as num).toDouble();
    row['subtotal'] = p * q;
  }

  void _inc(int idx) {
    setState(() {
      final row = _items[idx];
      row['quantity'] = (row['quantity'] as int) + 1;
      _recalc(row);
    });
  }

  void _dec(int idx) {
    final row = _items[idx];
    final q = row['quantity'] as int;
    if (q <= 1) {
      setState(() => _items.removeAt(idx));
      return;
    }
    setState(() {
      row['quantity'] = q - 1;
      _recalc(row);
    });
  }

  void _remove(int idx) {
    setState(() => _items.removeAt(idx));
  }

  void _addMenuItem(MenuItem m) {
    final existing = _items.indexWhere(
        (r) => r['menu_item_id'] == m.id);
    setState(() {
      if (existing >= 0) {
        _items[existing]['quantity'] =
            (_items[existing]['quantity'] as int) + 1;
        _recalc(_items[existing]);
      } else {
        _items.add(<String, dynamic>{
          'menu_item_id': m.id,
          'name': m.nameRu,
          'category': m.category,
          'price': m.price,
          'quantity': 1,
          'subtotal': m.price,
        });
      }
    });
  }

  Future<void> _pickTable() async {
    final app = context.read<AppState>();
    if (app.tables.isEmpty) await app.refreshTables();
    if (!mounted) return;
    final res = await showDialog<_TableChoice>(
      context: context,
      builder: (_) => _PickTableDialog(
        tables: app.tables,
        currentId: _tableId,
      ),
    );
    if (res == null) return;
    setState(() {
      _tableId = res.id;
      _tableNumber = res.number;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final app = context.read<AppState>();
    try {
      // 1) стол — если менялся
      if (_tableId != widget.order.tableId) {
        await app.api.changeOrderTable(widget.order.id, _tableId);
      }
      // 2) позиции (отправляем всегда — даже если визуально не менялись,
      //    серверу это безопасно)
      await app.api.updateOrderItems(
        widget.order.id,
        _items
            .map((r) => <String, dynamic>{
                  'menu_item_id': r['menu_item_id'],
                  'quantity': r['quantity'],
                  'price': (r['price'] as num).toDouble(),
                })
            .toList(),
      );
      await app.refreshActiveOrders();
      await app.refreshTables();
      if (!mounted) return;
      Navigator.pop(context);
      showToast(context, 'Заказ обновлён');
    } on ApiException catch (e) {
      if (!mounted) return;
      showToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final q = _search.text.trim().toLowerCase();
    final menu = app.menu
        .where((m) => m.isAvailable)
        .where((m) => q.isEmpty || m.nameRu.toLowerCase().contains(q))
        .take(120)
        .toList();

    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'Редактировать заказ #${widget.order.orderNumber}',
                    style: const TextStyle(
                        color: AppColors.gold,
                        fontSize: 18,
                        fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close, color: AppColors.text),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Стол
              Row(
                children: [
                  const Icon(Icons.table_bar_outlined,
                      color: AppColors.gold),
                  const SizedBox(width: 6),
                  Text(
                    _tableNumber == null
                        ? 'Без стола (вынос)'
                        : '${L.table} $_tableNumber',
                    style: const TextStyle(
                        color: AppColors.gold,
                        fontSize: 16,
                        fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: _pickTable,
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Сменить стол'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.gold,
                      side: const BorderSide(color: AppColors.gold),
                    ),
                  ),
                  const Spacer(),
                  Text('Итого: ${_total.toStringAsFixed(2)} m',
                      style: const TextStyle(
                          color: AppColors.gold,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 10),
              Divider(color: AppColors.border2, height: 1),
              const SizedBox(height: 10),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Левая колонка — позиции заказа
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Позиции заказа',
                              style: TextStyle(
                                  color: AppColors.textDim,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Expanded(
                            child: _items.isEmpty
                                ? Center(
                                    child: Text('Нет позиций',
                                        style: TextStyle(
                                            color: AppColors.textMuted)))
                                : ListView.separated(
                                    itemCount: _items.length,
                                    separatorBuilder: (_, __) =>
                                        Divider(
                                            color: AppColors.border2,
                                            height: 6),
                                    itemBuilder: (_, i) {
                                      final r = _items[i];
                                      return Row(
                                        children: [
                                          _icon(
                                              Icons.remove, () => _dec(i)),
                                          const SizedBox(width: 6),
                                          SizedBox(
                                            width: 28,
                                            child: Text(
                                                '${r['quantity']}x',
                                                textAlign:
                                                    TextAlign.center,
                                                style: TextStyle(
                                                    color:
                                                        AppColors.text,
                                                    fontWeight:
                                                        FontWeight
                                                            .w700)),
                                          ),
                                          const SizedBox(width: 6),
                                          _icon(
                                              Icons.add, () => _inc(i)),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              r['name'] as String,
                                              overflow:
                                                  TextOverflow.ellipsis,
                                              style: TextStyle(
                                                  color: AppColors.text,
                                                  fontSize: 14),
                                            ),
                                          ),
                                          Text(
                                            '${(r['subtotal'] as num).toDouble().toStringAsFixed(2)} m',
                                            style: const TextStyle(
                                                color: AppColors.gold,
                                                fontWeight:
                                                    FontWeight.w600),
                                          ),
                                          IconButton(
                                            onPressed: () => _remove(i),
                                            icon: const Icon(
                                                Icons.delete_outline,
                                                color: AppColors.red,
                                                size: 18),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    VerticalDivider(
                        color: AppColors.border2, width: 1),
                    const SizedBox(width: 12),
                    // Правая колонка — меню для добавления
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Добавить из меню',
                              style: TextStyle(
                                  color: AppColors.textDim,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          VirtualKeyboardField(
                            controller: _search,
                            hint: L.searchMenu,
                            icon: Icons.search,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 6),
                          Expanded(
                            child: menu.isEmpty
                                ? Center(
                                    child: Text('Меню пусто',
                                        style: TextStyle(
                                            color: AppColors.textMuted)))
                                : ListView.separated(
                                    itemCount: menu.length,
                                    separatorBuilder: (_, __) =>
                                        Divider(
                                            color: AppColors.border2,
                                            height: 6),
                                    itemBuilder: (_, i) {
                                      final m = menu[i];
                                      return InkWell(
                                        onTap: () => _addMenuItem(m),
                                        child: Padding(
                                          padding: const EdgeInsets
                                              .symmetric(
                                              vertical: 6, horizontal: 2),
                                          child: Row(
                                            children: [
                                              Text(m.emoji,
                                                  style: const TextStyle(
                                                      fontSize: 18)),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  m.nameRu,
                                                  overflow: TextOverflow
                                                      .ellipsis,
                                                  style: TextStyle(
                                                      color: AppColors
                                                          .text,
                                                      fontSize: 14),
                                                ),
                                              ),
                                              Text(
                                                  '${m.price.toStringAsFixed(2)} m',
                                                  style: const TextStyle(
                                                      color: AppColors
                                                          .gold,
                                                      fontWeight:
                                                          FontWeight
                                                              .w600)),
                                              const SizedBox(width: 6),
                                              Icon(Icons.add,
                                                  color:
                                                      AppColors.textDim,
                                                  size: 18),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(L.cancel,
                        style: TextStyle(color: AppColors.textDim)),
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_saving ? '...' : L.save),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 22, vertical: 14),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _icon(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: AppColors.surface2,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.border2),
        ),
        child: Icon(icon, color: AppColors.text, size: 16),
      ),
    );
  }
}

class _TableChoice {
  final int? id;
  final int? number;
  _TableChoice(this.id, this.number);
}

class _PickTableDialog extends StatelessWidget {
  final List<TableInfo> tables;
  final int? currentId;
  const _PickTableDialog({required this.tables, required this.currentId});

  @override
  Widget build(BuildContext context) {
    final free = tables.where((t) => t.status != 'occupied').toList();
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Text('Выбор стола',
                      style: TextStyle(
                          color: AppColors.gold,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => Navigator.pop(
                        context, _TableChoice(null, null)),
                    icon: const Icon(Icons.shopping_bag_outlined),
                    label: const Text('На вынос'),
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.gold),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: GridView.builder(
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    childAspectRatio: 1,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: free.length,
                  itemBuilder: (_, i) {
                    final t = free[i];
                    final selected = t.id == currentId;
                    return InkWell(
                      onTap: () => Navigator.pop(
                          context, _TableChoice(t.id, t.number)),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.gold.withValues(alpha: 0.18)
                              : AppColors.surface2,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: selected
                                  ? AppColors.gold
                                  : AppColors.border2),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('${t.number}',
                                  style: TextStyle(
                                      color: AppColors.text,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800)),
                              Text('${t.capacity} мест',
                                  style: TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 11)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
