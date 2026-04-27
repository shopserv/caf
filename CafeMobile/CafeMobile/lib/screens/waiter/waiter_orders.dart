import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/orders_api.dart';
import '../../core/auth.dart';
import '../../core/format.dart';
import '../../core/models/order.dart';
import '../../core/theme.dart';
import '../../router/router.dart';
import '../../widgets/error_view.dart';

class WaiterOrdersScreen extends ConsumerWidget {
  const WaiterOrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authSessionProvider).user!;
    final canViewAll = user.hasPermission('orders_view_all');
    final ordersAsync = ref.watch(activeOrdersProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(canViewAll ? 'Заказы' : 'Мои заказы'),
        actions: [
          IconButton(
            onPressed: () => ref.invalidate(activeOrdersProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ordersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
            error: e, onRetry: () => ref.invalidate(activeOrdersProvider)),
        data: (orders) {
          final mine = canViewAll
              ? orders
              : orders.where((o) => o.waiter?.id == user.userId).toList();
          if (mine.isEmpty) {
            return Center(
              child: Text('Активных заказов нет',
                  style: AppText.muted(context)),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(activeOrdersProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: mine.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) => _OrderCard(order: mine[i]),
            ),
          );
        },
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});
  final OrderDTO order;

  @override
  Widget build(BuildContext context) {
    final tableLabel =
        order.table != null ? order.table!.displayLabel : 'Навынос';
    final itemsCount = order.items
        .where((i) => !i.isCancelled)
        .fold<int>(0, (s, i) => s + i.quantity.round());
    return Card(
      child: InkWell(
        onTap: () => context.push(
          AppRoutes.waiterOrderEdit.replaceFirst(':id', '${order.id}'),
        ),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                child: Text('№${order.orderNumber}',
                    style: const TextStyle(fontSize: 11)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tableLabel,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(
                      '$itemsCount поз. · ${formatTime(order.createdAt)}'
                      '${order.waiter != null ? " · ${order.waiter!.fullName}" : ""}',
                      style: AppText.muted(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(formatMoney(order.totalAmount),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _statusColor(order.status).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      order.status.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _statusColor(order.status),
                      ),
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

  Color _statusColor(OrderStatus s) {
    switch (s) {
      case OrderStatus.newOrder:
        return AppColors.statusOpen;
      case OrderStatus.cooking:
        return AppColors.statusInProgress;
      case OrderStatus.ready:
        return AppColors.statusClosed;
      case OrderStatus.paid:
      case OrderStatus.free:
        return AppColors.success;
      case OrderStatus.debt:
        return AppColors.warning;
      case OrderStatus.cancelled:
        return AppColors.statusCancelled;
    }
  }
}
