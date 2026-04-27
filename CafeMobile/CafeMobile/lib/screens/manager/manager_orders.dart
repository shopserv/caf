import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/orders_api.dart';
import '../../core/format.dart';
import '../../core/models/order.dart';
import '../../core/theme.dart';
import '../../widgets/error_view.dart';

/// Управление заказами для менеджера: список активных + детали + оплата/отмена.
class ManagerOrdersScreen extends ConsumerStatefulWidget {
  const ManagerOrdersScreen({super.key});

  @override
  ConsumerState<ManagerOrdersScreen> createState() =>
      _ManagerOrdersScreenState();
}

class _ManagerOrdersScreenState extends ConsumerState<ManagerOrdersScreen> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final ordersAsync =
        _showAll ? ref.watch(allOrdersProvider) : ref.watch(activeOrdersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Заказы'),
        actions: [
          IconButton(
            icon: Icon(_showAll
                ? Icons.event_available
                : Icons.history),
            tooltip: _showAll ? 'Только активные' : 'Все заказы за сегодня',
            onPressed: () => setState(() => _showAll = !_showAll),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(activeOrdersProvider);
              ref.invalidate(allOrdersProvider);
            },
          ),
        ],
      ),
      body: ordersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
            error: e,
            onRetry: () {
              ref.invalidate(activeOrdersProvider);
              ref.invalidate(allOrdersProvider);
            }),
        data: (orders) {
          if (orders.isEmpty) {
            return Center(
              child: Text('Заказов нет', style: AppText.muted(context)),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(activeOrdersProvider);
              ref.invalidate(allOrdersProvider);
            },
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: orders.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) => _OrderCard(
                order: orders[i],
                onTap: () => _openDetails(orders[i]),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openDetails(OrderDTO order) async {
    // В мобильной админке нет ни оплаты, ни отмены — оба действия
    // выполняются только в десктопном терминале у официанта/кассира.
    // Здесь админ только видит детали заказа.
    await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _OrderDetailsSheet(
          order: order, canPay: false, canCancel: false),
    );
  }

}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});
  final OrderDTO order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.15),
          child: Text('№${order.orderNumber}',
              style: const TextStyle(fontSize: 11)),
        ),
        title: Text(order.table != null
            ? order.table!.displayLabel
            : 'Навынос'),
        subtitle: Text(
          '${order.waiter?.fullName ?? "—"}'
          ' · ${formatTime(order.createdAt)} · ${order.status.label}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(formatMoney(order.totalAmount),
            style: const TextStyle(fontWeight: FontWeight.w700)),
        onTap: onTap,
      ),
    );
  }
}

class _OrderDetailsSheet extends StatelessWidget {
  const _OrderDetailsSheet({
    required this.order,
    required this.canPay,
    required this.canCancel,
  });

  final OrderDTO order;
  final bool canPay;
  final bool canCancel;

  @override
  Widget build(BuildContext context) {
    final activeItems = order.items.where((i) => !i.isCancelled).toList();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Заказ №${order.orderNumber}', style: AppText.h2),
            const SizedBox(height: 4),
            Text(
              '${order.table != null ? order.table!.displayLabel : "Навынос"}'
              '${order.waiter != null ? " · ${order.waiter!.fullName}" : ""}'
              ' · ${order.status.label}',
              style: AppText.muted(context),
            ),
            const SizedBox(height: 12),
            if (order.comment?.isNotEmpty == true)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.note_alt_outlined,
                        size: 16, color: AppColors.warning),
                    const SizedBox(width: 6),
                    Expanded(child: Text(order.comment!)),
                  ],
                ),
              ),
            ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.45),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final i in activeItems)
                    ListTile(
                      dense: true,
                      title: Text(i.name),
                      subtitle: Text(formatMoney(i.price)),
                      trailing: Text('× ${i.quantity.toStringAsFixed(0)}',
                          style:
                              const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
            ),
            const Divider(),
            Row(
              children: [
                const Text('Итого', style: AppText.h3),
                const Spacer(),
                Text(formatMoney(order.totalAmount),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 16),
            if (order.status.isActive && (canPay || canCancel))
              Row(
                children: [
                  if (canCancel)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.pop(context, 'cancel'),
                        style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger),
                        icon: const Icon(Icons.cancel_outlined),
                        label: const Text('Отменить'),
                      ),
                    ),
                  if (canCancel && canPay) const SizedBox(width: 12),
                  if (canPay)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => Navigator.pop(context, 'pay'),
                        icon: const Icon(Icons.payments_outlined),
                        label: const Text('Оплата'),
                      ),
                    ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Закрыть'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
