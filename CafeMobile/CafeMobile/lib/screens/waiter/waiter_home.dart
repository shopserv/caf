import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/orders_api.dart';
import '../../core/api/reports_api.dart';
import '../../core/auth.dart';
import '../../core/format.dart';
import '../../core/models/order.dart';
import '../../core/theme.dart';
import '../../router/router.dart';
import '../../widgets/error_view.dart';

class WaiterHomeScreen extends ConsumerWidget {
  const WaiterHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authSessionProvider).user!;
    final activeOrders = ref.watch(activeOrdersProvider);
    final showReport = user.hasPermission('waiter_report_view');
    final mySalesAsync =
        showReport ? ref.watch(mySalesTodayProvider) : const AsyncValue<dynamic>.loading();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Главная'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Обновить',
            onPressed: () {
              ref.invalidate(activeOrdersProvider);
              if (showReport) ref.invalidate(mySalesTodayProvider);
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.account_circle_outlined),
            tooltip: 'Аккаунт',
            onSelected: (v) async {
              if (v == 'logout') {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Выйти из аккаунта?'),
                    content: const Text('Потребуется ввести логин снова.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Отмена')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Выйти')),
                    ],
                  ),
                );
                if (ok == true) {
                  await ref.read(authApiProvider).logout();
                  await ref.read(authSessionProvider.notifier).logout();
                }
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.fullName,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text('@${user.username}', style: AppText.caption),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'logout',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.logout, color: AppColors.danger),
                  title: Text('Выйти'),
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(activeOrdersProvider);
          if (showReport) ref.invalidate(mySalesTodayProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _GreetingCard(user: user),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _ActionCard(
                    icon: Icons.add_box_outlined,
                    color: AppColors.primary,
                    title: 'Новый заказ',
                    subtitle: 'Создать заказ',
                    onTap: () => context.go(AppRoutes.waiterNewOrder),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ActionCard(
                    icon: Icons.table_restaurant_outlined,
                    color: AppColors.info,
                    title: 'Столы',
                    subtitle: 'Выбрать стол',
                    onTap: () => context.go(AppRoutes.waiterTables),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Если у официанта нет доступа к «Мини-отчёту», правая
            // половина строки оставалась пустой и сетка выглядела
            // сломанной. В этом случае «Активные» становятся
            // полноширинной горизонтальной плиткой (в стиле списка),
            // чтобы иконка не «висела» в углу пустой карточки.
            if (showReport)
              Row(
                children: [
                  Expanded(
                    child: _ActionCard(
                      icon: Icons.list_alt_outlined,
                      color: AppColors.warning,
                      title: 'Активные',
                      subtitle: 'Список заказов',
                      onTap: () => context.go(AppRoutes.waiterOrders),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ActionCard(
                      icon: Icons.receipt_long_outlined,
                      color: AppColors.success,
                      title: 'Мини-отчёт',
                      subtitle: 'Мои продажи',
                      onTap: () => context.go(AppRoutes.waiterReport),
                    ),
                  ),
                ],
              )
            else
              _ActionCardWide(
                icon: Icons.list_alt_outlined,
                color: AppColors.warning,
                title: 'Активные заказы',
                subtitle: 'Список текущих заказов',
                onTap: () => context.go(AppRoutes.waiterOrders),
              ),
            const SizedBox(height: 24),
            Text('Активные заказы', style: AppText.h3),
            const SizedBox(height: 8),
            activeOrders.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) =>
                  ErrorView(error: e, onRetry: () => ref.invalidate(activeOrdersProvider)),
              data: (orders) {
                final mine = orders
                    .where((o) =>
                        o.waiter?.id == user.userId ||
                        user.hasPermission('orders_view_all'))
                    .toList();
                if (mine.isEmpty) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: Text('Активных заказов нет',
                            style: AppText.muted(context)),
                      ),
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final o in mine.take(5))
                      _OrderTile(
                        order: o,
                        onTap: () => context.push(
                          AppRoutes.waiterOrderEdit
                              .replaceFirst(':id', '${o.id}'),
                        ),
                      ),
                    if (mine.length > 5)
                      TextButton(
                        onPressed: () => context.go(AppRoutes.waiterOrders),
                        child: Text('Показать все (${mine.length})'),
                      ),
                  ],
                );
              },
            ),
            if (showReport) ...[
              const SizedBox(height: 24),
              Text('Сегодня', style: AppText.h3),
              const SizedBox(height: 8),
              mySalesAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, __) => const SizedBox.shrink(),
                data: (s) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Wrap(
                        spacing: 24,
                        runSpacing: 12,
                        children: [
                          _Metric(label: 'Закрытых', value: '${s.closedOrders}'),
                          _Metric(label: 'Активных', value: '${s.activeOrders}'),
                          _Metric(label: 'Столов', value: '${s.tablesServed}'),
                          _Metric(label: 'Выручка', value: formatMoney(s.revenue)),
                          if (s.debtTotal > 0)
                            _Metric(
                                label: 'В долг',
                                value: formatMoney(s.debtTotal),
                                color: AppColors.danger),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GreetingCard extends StatelessWidget {
  const _GreetingCard({required this.user});
  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour < 6
        ? 'Доброй ночи'
        : hour < 12
            ? 'Доброе утро'
            : hour < 18
                ? 'Добрый день'
                : 'Добрый вечер';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: AppColors.primary.withValues(alpha: 0.15),
              child: const Icon(Icons.person, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(greeting, style: AppText.muted(context)),
                  Text(
                    user.fullName.isEmpty ? user.username : user.fullName,
                    style: AppText.h2,
                  ),
                  if (user.positionName != null && user.positionName!.isNotEmpty)
                    Text(user.positionName!, style: AppText.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, color: color, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: AppText.h3,
                      maxLines: 2,
                      softWrap: true,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: AppText.muted(context),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order, required this.onTap});
  final OrderDTO order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tableLabel =
        order.table != null ? order.table!.displayLabel : 'Без стола';
    final itemsCount = order.items
        .where((i) => !i.isCancelled)
        .fold<int>(0, (s, i) => s + i.quantity.round());
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.receipt)),
        title: Text('Заказ №${order.orderNumber}'),
        subtitle: Text('$tableLabel · $itemsCount поз.'),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(formatMoney(order.totalAmount),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(order.status.label, style: AppText.caption),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppText.muted(context)),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: color,
            )),
      ],
    );
  }
}

/// Полноширинная «строчная» карточка действия — используется когда
/// в строке действий должна быть только одна плитка (например, у
/// официанта без права на «Мини-отчёт»). Иконка слева, заголовок и
/// подзаголовок столбиком справа, занимает всю ширину родителя.
class _ActionCardWide extends StatelessWidget {
  const _ActionCardWide({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: AppText.h3),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: AppText.muted(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
