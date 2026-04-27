import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:go_router/go_router.dart';

import '../../core/api/orders_api.dart';
import '../../core/auth.dart';
import '../../core/layout.dart';
import '../../router/routes.dart';
import '../../core/models/models.dart';
import '../../core/pdf_export.dart';
import '../../core/providers/orders_providers.dart';
import '../../core/theme.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/search_field.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_chip.dart';
import '../dashboard/pay_dialog.dart';
import 'cancel_item_dialog.dart';
import 'change_table_dialog.dart';
import 'edit_order_dialog.dart';
import 'receipt_view_dialog.dart';
import 'receipts_list_dialog.dart';

enum _Scope { all, mine, hall, takeaway }

extension on _Scope {
  String get label {
    switch (this) {
      case _Scope.all:
        return 'Все';
      case _Scope.mine:
        return 'Мои';
      case _Scope.hall:
        return 'В зале';
      case _Scope.takeaway:
        return 'Навынос';
    }
  }
}

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  _Scope _scope = _Scope.all;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  List<OrderDTO> _filter(List<OrderDTO> orders) {
    final user = ref.read(authSessionProvider).user;
    return orders.where((o) {
      switch (_scope) {
        case _Scope.all:
          break;
        case _Scope.mine:
          if (user == null || o.waiter?.id != user.userId) return false;
          break;
        case _Scope.hall:
          if (o.type != OrderType.dine) return false;
          break;
        case _Scope.takeaway:
          if (o.type != OrderType.takeaway) return false;
          break;
      }
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return o.orderNumber.toString().contains(q) ||
          (o.waiter?.fullName.toLowerCase().contains(q) ?? false) ||
          (o.table?.number.toString() == q) ||
          (o.clientName?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(activeOrdersProvider);
    final all = ref.watch(allOrdersProvider);
    final user = ref.watch(authSessionProvider).user;
    final canCreateOrder = user?.canAccess('pos') ?? false;

    return Scaffold(
      floatingActionButton: canCreateOrder
          ? FloatingActionButton.extended(
              onPressed: () => context.go(AppRoutes.pos),
              icon: const Icon(Icons.add_shopping_cart),
              label: const Text('Новый заказ'),
            )
          : null,
      appBar: AppBar(
        title: const Text('Заказы'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Активные'),
            Tab(text: 'Закрытые'),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {
              ref.invalidate(activeOrdersProvider);
              ref.invalidate(allOrdersProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Журнал чеков',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => const ReceiptsListDialog(),
              );
            },
          ),
          IconButton(
            tooltip: 'PDF: заказы за день',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () async {
              final list = all.valueOrNull ?? const <OrderDTO>[];
              final filtered = _filter(list);
              final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
              try {
                await PdfExport.printOrdersList(
                  orders: filtered,
                  periodFrom: today,
                  periodTo: today,
                  scope: _scope.label,
                );
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Ошибка PDF: $e')));
              }
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          _FiltersBar(
            scope: _scope,
            query: _query,
            onScope: (s) => setState(() => _scope = s),
            onQuery: (q) => setState(() => _query = q),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _OrderList(
                  state: active,
                  filter: _filter,
                  emptyMsg: 'Нет активных заказов',
                  isActive: true,
                  onInvalidate: () => ref.invalidate(activeOrdersProvider),
                ),
                _OrderList(
                  state: all.whenData(
                      (orders) => orders.where((o) => o.status.isClosed || o.status == OrderStatus.cancelled).toList()),
                  filter: _filter,
                  emptyMsg: 'Нет закрытых заказов за сегодня',
                  isActive: false,
                  onInvalidate: () => ref.invalidate(allOrdersProvider),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FiltersBar extends StatelessWidget {
  const _FiltersBar({
    required this.scope,
    required this.query,
    required this.onScope,
    required this.onQuery,
  });

  final _Scope scope;
  final String query;
  final ValueChanged<_Scope> onScope;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) {
    final bp = AppBreakpoints.of(context);
    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in _Scope.values)
          ChoiceChip(
            label: Text(s.label),
            selected: scope == s,
            onSelected: (_) => onScope(s),
          ),
      ],
    );
    final search = SearchField(
      initialValue: query,
      hint: '№ заказа, стол, официант',
      onChanged: onQuery,
    );
    final padding = EdgeInsets.fromLTRB(
        bp.isCompact ? 12 : 20, 12, bp.isCompact ? 12 : 20, 8);
    if (bp.isCompact) {
      return Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [chips, const SizedBox(height: 10), search],
        ),
      );
    }
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Flexible(child: chips),
          const SizedBox(width: 12),
          SizedBox(width: 280, child: search),
        ],
      ),
    );
  }
}

class _OrderList extends ConsumerWidget {
  const _OrderList({
    required this.state,
    required this.filter,
    required this.emptyMsg,
    required this.isActive,
    required this.onInvalidate,
  });

  final AsyncValue<List<OrderDTO>> state;
  final List<OrderDTO> Function(List<OrderDTO>) filter;
  final String emptyMsg;
  final bool isActive;
  final VoidCallback onInvalidate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: state.when(
        skipLoadingOnReload: true,
          loading: () => const ListSkeleton(key: ValueKey('skel'), count: 6),
        error: (e, _) => Center(
          key: const ValueKey('err'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  color: AppColors.danger, size: 48),
              const SizedBox(height: 8),
              Text('$e'),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: onInvalidate, child: const Text('Повторить')),
            ],
          ),
        ),
        data: (orders) {
          final filtered = filter(orders);
          if (filtered.isEmpty) {
            return Center(
              key: const ValueKey('empty'),
              child: Text(emptyMsg, style: AppTextStyles.bodyMuted),
            );
          }
          final bp = AppBreakpoints.of(context);
          final hp = bp.isCompact ? 12.0 : 20.0;
          return ListView.separated(
            key: ValueKey('list-${filtered.length}'),
            padding: EdgeInsets.fromLTRB(hp, 4, hp, 20),
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) => TweenAnimationBuilder<double>(
              key: ValueKey('o-${filtered[i].id}'),
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: 180 + (i * 30).clamp(0, 240)),
              curve: Curves.easeOut,
              builder: (_, v, child) => Opacity(
                opacity: v,
                child: Transform.translate(
                  offset: Offset(0, (1 - v) * 8),
                  child: child,
                ),
              ),
              child: _OrderCard(
                order: filtered[i],
                isActive: isActive,
                onInvalidate: onInvalidate,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OrderCard extends ConsumerWidget {
  const _OrderCard({
    required this.order,
    required this.isActive,
    required this.onInvalidate,
  });

  final OrderDTO order;
  final bool isActive;
  final VoidCallback onInvalidate;

  static final _time = DateFormat('HH:mm');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tappable = !isActive &&
        (order.status == OrderStatus.paid ||
            order.status == OrderStatus.debt ||
            order.status == OrderStatus.free);
    return Card(
      child: InkWell(
        onTap: tappable
            ? () => showDialog(
                  context: context,
                  builder: (_) =>
                      ReceiptViewDialog(orderId: order.id),
                )
            : null,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('#${order.orderNumber}', style: AppTextStyles.h3),
                StatusChip.order(order.status),
                Text(
                  order.table != null
                      ? order.table!.displayLabel
                      : 'Навынос',
                  style: AppTextStyles.bodyMuted,
                ),
                Text(
                  _time.format(order.createdAt.toLocal()),
                  style: AppTextStyles.caption,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${order.waiter?.fullName ?? "—"}  •  '
                    '${order.items.length} позиций'
                    '${order.discountAmount > 0 ? "  •  скидка ${formatMoney(order.discountAmount)}" : ""}',
                    style: AppTextStyles.bodyMuted,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(formatMoney(order.finalAmount),
                    style: AppTextStyles.h3),
              ],
            ),
            if (order.items.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  for (final it in order.items)
                    Text(
                      '${it.name} ×${it.quantity.toStringAsFixed(
                        it.quantity.truncateToDouble() == it.quantity ? 0 : 2,
                      )}',
                      style: it.isCancelled
                          ? AppTextStyles.caption.copyWith(
                              decoration: TextDecoration.lineThrough)
                          : AppTextStyles.caption,
                    ),
                ],
              ),
            ],
            if (isActive) ...[
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 8),
              if (order.items.where((i) => !i.isCancelled).isNotEmpty)
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final it
                        in order.items.where((i) => !i.isCancelled))
                      InputChip(
                        label: Text(
                          '${it.name} ×${_qty(it.quantity)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        onDeleted: () => _cancelItem(context, ref, it),
                        deleteIconColor: AppColors.danger,
                        deleteIcon: const Icon(Icons.close, size: 14),
                        tooltip: 'Отменить позицию',
                      ),
                  ],
                ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final next in _nextStatuses(order.status))
                    OutlinedButton(
                      onPressed: () => _setStatus(context, ref, next),
                      child: Text(_statusLabel(next)),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => _editItems(context, ref),
                    icon: const Icon(Icons.edit_note, size: 18),
                    label: const Text('Позиции'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _changeTable(context, ref),
                    icon: const Icon(Icons.swap_horiz, size: 18),
                    label: const Text('Стол'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _printKitchen(context),
                    icon: const Icon(Icons.restaurant_menu, size: 18),
                    label: const Text('Кухня'),
                  ),
                  TextButton.icon(
                    onPressed: () => _cancel(context, ref),
                    icon: const Icon(Icons.close,
                        size: 16, color: AppColors.danger),
                    label: const Text('Отменить',
                        style: TextStyle(color: AppColors.danger)),
                  ),
                  FilledButton.icon(
                    onPressed: () => _pay(context, ref),
                    icon: const Icon(Icons.payments_outlined, size: 18),
                    label: const Text('Оплатить'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      ),
    );
  }

  String _qty(double q) =>
      q.truncateToDouble() == q ? q.toStringAsFixed(0) : q.toStringAsFixed(2);

  Future<void> _editItems(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => EditOrderDialog(order: order),
    );
    if (ok == true) onInvalidate();
  }

  Future<void> _changeTable(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => ChangeTableDialog(order: order),
    );
    if (ok == true) onInvalidate();
  }

  Future<void> _printKitchen(BuildContext context) async {
    try {
      await PdfExport.printKitchenTicket(order: order);
    } catch (e) {
      if (context.mounted) _snack(context, 'Ошибка печати: $e');
    }
  }

  Future<void> _cancelItem(
      BuildContext context, WidgetRef ref, OrderItemDTO it) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => CancelItemDialog(orderId: order.id, item: it),
    );
    if (ok == true) onInvalidate();
  }

  List<OrderStatus> _nextStatuses(OrderStatus s) {
    switch (s) {
      case OrderStatus.newOrder:
        return [OrderStatus.cooking];
      case OrderStatus.cooking:
        return [OrderStatus.ready];
      case OrderStatus.ready:
        return [];
      default:
        return [];
    }
  }

  String _statusLabel(OrderStatus s) {
    switch (s) {
      case OrderStatus.cooking:
        return 'В готовку';
      case OrderStatus.ready:
        return 'Готов';
      default:
        return s.api;
    }
  }

  Future<void> _setStatus(
      BuildContext context, WidgetRef ref, OrderStatus next) async {
    try {
      await ref.read(ordersApiProvider).updateStatus(order.id, next);
      onInvalidate();
    } catch (e) {
      if (context.mounted) _snack(context, 'Ошибка: $e');
    }
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Отменить заказ №${order.orderNumber}?',
      message: 'Заказ будет помечен как отменённый. Действие необратимо.',
      confirmText: 'Отменить заказ',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(ordersApiProvider).cancel(order.id);
      onInvalidate();
    } catch (e) {
      if (context.mounted) _snack(context, 'Ошибка: $e');
    }
  }

  /// Закрытие заказа через единый PayDialog (тот же, что на Дашборде):
  /// показывает состав, подытог/скидку/итого, выбор метода оплаты,
  /// «Получено от клиента» с расчётом сдачи для наличных и т.д.
  Future<void> _pay(BuildContext context, WidgetRef ref) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PayDialog(order: order),
    );
    // PayDialog сам инвалидирует заказы/дашборд и открывает чек.
    // На всякий случай триггерим локальный колбэк (перезагрузка вкладки
    // «Активные»/«Закрытые» в OrdersScreen).
    onInvalidate();
  }

  void _snack(BuildContext context, String msg) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}
