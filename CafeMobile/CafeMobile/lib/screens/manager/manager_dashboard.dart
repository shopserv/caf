import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/orders_api.dart';
import '../../core/api/reports_api.dart';
import '../../core/auth.dart';
import '../../core/format.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../router/router.dart';
import '../../widgets/error_view.dart';

class ManagerDashboardScreen extends ConsumerWidget {
  const ManagerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authSessionProvider).user!;
    final dashboard = ref.watch(dashboardProvider);
    final activeOrders = ref.watch(activeOrdersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Дашборд'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(dashboardProvider);
              ref.invalidate(activeOrdersProvider);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardProvider);
          ref.invalidate(activeOrdersProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Greeting(user: user),
            const SizedBox(height: 16),
            dashboard.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorView(
                  error: e, onRetry: () => ref.invalidate(dashboardProvider)),
              data: (d) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _MetricsGrid(d: d),
                  const SizedBox(height: 16),
                  const _QuickActions(),
                  const SizedBox(height: 16),
                  _OnlineEmployeesCard(d: d),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text('Активные заказы', style: AppText.h3),
            const SizedBox(height: 8),
            activeOrders.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorView(
                  error: e,
                  onRetry: () => ref.invalidate(activeOrdersProvider)),
              data: (orders) {
                if (orders.isEmpty) {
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
                    for (final o in orders.take(8))
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.receipt)),
                          title: Text('Заказ №${o.orderNumber}'),
                          subtitle: Text(
                            (o.table != null
                                    ? o.table!.displayLabel
                                    : 'Навынос') +
                                (o.waiter != null
                                    ? ' · ${o.waiter!.fullName}'
                                    : ''),
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(formatMoney(o.totalAmount),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              Text(o.status.label, style: AppText.caption),
                            ],
                          ),
                          onTap: () => context.go(AppRoutes.managerOrders),
                        ),
                      ),
                    if (orders.length > 8)
                      TextButton(
                        onPressed: () => context.go(AppRoutes.managerOrders),
                        child: Text('Все заказы (${orders.length})'),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.user});
  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: AppColors.primary.withValues(alpha: 0.15),
              child: const Icon(Icons.admin_panel_settings,
                  color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.fullName.isEmpty ? user.username : user.fullName,
                      style: AppText.h2),
                  Text(
                    user.isAdmin ? 'Администратор' : 'Менеджер',
                    style: AppText.muted(context),
                  ),
                ],
              ),
            ),
            Text(formatDate(DateTime.now()), style: AppText.muted(context)),
          ],
        ),
      ),
    );
  }
}

class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid({required this.d});
  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    // Бэкенд возвращает плоские поля (для мобильного) и вложенный
    // `report` (для десктопа). Читаем с фоллбеком — на случай старого
    // сервера без плоских ключей.
    final report = (d['report'] is Map)
        ? Map<String, dynamic>.from(d['report'] as Map)
        : const <String, dynamic>{};
    // Алиасы — мобильный использует свои ключи, бэкенд кладёт часть
    // тех же чисел в `report` под другими именами.
    const aliases = {
      'today_revenue': 'total_revenue',
      'today_orders': 'orders_count',
    };
    num? pick(String k) {
      final v = d[k] ?? report[k];
      if (v is num) return v;
      final alt = aliases[k];
      if (alt != null) {
        final av = d[alt] ?? report[alt];
        if (av is num) return av;
      }
      return null;
    }
    double asNum(String k) => (pick(k))?.toDouble() ?? 0;
    int asInt(String k) => (pick(k))?.toInt() ?? 0;

    final tiles = [
      _Tile(
        icon: Icons.attach_money,
        color: AppColors.success,
        label: 'Выручка сегодня',
        value: formatMoney(asNum('today_revenue')),
      ),
      _Tile(
        icon: Icons.receipt_long,
        color: AppColors.primary,
        label: 'Заказов сегодня',
        value: '${asInt('today_orders')}',
      ),
      _Tile(
        icon: Icons.timer,
        color: AppColors.warning,
        label: 'Активных',
        value: '${asInt('active_orders')}',
      ),
      _Tile(
        icon: Icons.account_balance_wallet,
        color: AppColors.info,
        label: 'В кассе',
        value: formatMoney(asNum('cashbox_balance')),
      ),
      _Tile(
        icon: Icons.trending_down,
        color: AppColors.danger,
        label: 'Долги',
        value: formatMoney(asNum('debt_total')),
      ),
      _Tile(
        icon: Icons.people,
        color: AppColors.primary,
        label: 'Сотрудников онлайн',
        value: '${asInt('online_users')}',
      ),
    ];

    // Адаптивно: phone 2 кол., tablet 3, large tablet 4 — чтобы плитки
    // не были слишком широкими на 10" планшете.
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: context.gridColumns(phone: 2, tablet: 3, largeTablet: 4),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: context.isLargeTablet ? 1.7 : 1.5,
      children: tiles,
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const Spacer(),
            Text(value,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700)),
            Text(label, style: AppText.muted(context)),
          ],
        ),
      ),
    );
  }
}

/// Быстрые действия для админа/менеджера. На десктопе в home
/// этоо решается боковыми кнопками; в мобильной версии добавляем
/// явные карточки для основных экранов.
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final items = <({IconData icon, String label, String path, Color color})>[
      (
        icon: Icons.list_alt_outlined,
        label: 'Заказы',
        path: AppRoutes.managerOrders,
        color: AppColors.primary,
      ),
      (
        icon: Icons.bar_chart,
        label: 'Отчёты',
        path: AppRoutes.managerReports,
        color: AppColors.info,
      ),
      (
        icon: Icons.people_outline,
        label: 'Сотрудники',
        path: AppRoutes.managerStaff,
        color: AppColors.success,
      ),
      (
        icon: Icons.inventory_2_outlined,
        label: 'Склад',
        path: AppRoutes.managerStock,
        color: AppColors.info,
      ),
      (
        icon: Icons.settings_outlined,
        label: 'Настройки',
        path: AppRoutes.managerSettings,
        color: AppColors.warning,
      ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text('Быстрые действия', style: AppText.h3),
            ),
            const SizedBox(height: 8),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: context.gridColumns(
                  phone: 2, tablet: 3, largeTablet: 5),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.6,
              children: [
                for (final it in items)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => context.go(it.path),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: it.color.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(it.icon, color: it.color),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              it.label,
                              style: TextStyle(
                                  color: it.color,
                                  fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Icon(Icons.chevron_right,
                              size: 18, color: it.color),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OnlineEmployeesCard extends StatelessWidget {
  const _OnlineEmployeesCard({required this.d});
  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    final raw = (d['online_employees'] as List?) ?? const [];
    final emps = raw
        .whereType<Map>()
        .map((e) => (
              id: (e['id'] as num?)?.toInt() ?? 0,
              name: (e['full_name'] as String?) ?? '',
              role: (e['role'] as String?) ?? '',
            ))
        .toList();
    if (emps.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(Icons.circle, size: 10, color: Colors.grey),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Сейчас никого нет в системе',
                    style: AppText.muted(context)),
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.circle,
                    size: 10, color: AppColors.success),
                const SizedBox(width: 6),
                Text('Сейчас онлайн (${emps.length})',
                    style: AppText.h3),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in emps)
                  Chip(
                    avatar: CircleAvatar(
                      backgroundColor:
                          AppColors.success.withValues(alpha: 0.15),
                      child: Text(
                        e.name.isNotEmpty ? e.name[0] : '?',
                        style: const TextStyle(
                            color: AppColors.success,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                    label: Text('${e.name} · ${_roleLabel(e.role)}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'admin':
        return 'админ';
      case 'manager':
        return 'менеджер';
      case 'waiter':
        return 'официант';
      case 'cook':
        return 'повар';
      case 'bartender':
        return 'бармен';
      default:
        return role;
    }
  }
}
