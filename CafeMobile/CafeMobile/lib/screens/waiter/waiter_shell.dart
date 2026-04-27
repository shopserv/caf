import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/auth_api.dart';
import '../../core/auth.dart';
import '../../core/theme.dart';
import '../../router/router.dart';
import '../../widgets/connection_banner.dart';

/// Каркас для всех экранов официанта.
///
/// На телефонах: нижний `BottomAppBar` + центральный круглый FAB
/// «Новый заказ» (как в основной кассе на десктопе — заметная точка
/// действия). На планшетах (>= 720dp ширины) — боковой `NavigationRail`.
class WaiterShell extends ConsumerWidget {
  const WaiterShell({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final user = session.user;
    final isWide = MediaQuery.sizeOf(context).width >= 720;

    final showWaiterReport = user?.hasPermission('waiter_report_view') ?? false;
    final canViewAllOrders = user?.hasPermission('orders_view_all') ?? false;

    // Дестинации для бокового NavigationRail (планшет): пять пунктов
    // включая «Новый заказ» в общем ряду — там центрировать не нужно.
    final railDestinations = <_NavItem>[
      _NavItem(
          icon: Icons.home_outlined,
          label: 'Главная',
          path: AppRoutes.waiterHome),
      _NavItem(
          icon: Icons.table_restaurant_outlined,
          label: 'Столы',
          path: AppRoutes.waiterTables),
      _NavItem(
          icon: Icons.add_box_outlined,
          label: 'Новый заказ',
          path: AppRoutes.waiterNewOrder),
      _NavItem(
          icon: Icons.list_alt_outlined,
          label: canViewAllOrders ? 'Заказы' : 'Мои заказы',
          path: AppRoutes.waiterOrders),
      if (showWaiterReport)
        _NavItem(
            icon: Icons.receipt_long_outlined,
            label: 'Отчёт',
            path: AppRoutes.waiterReport),
    ];

    // Для нижней панели на телефоне — без «Нового заказа» в баре,
    // т.к. он вынесен в центральный FAB.
    final phoneDestinations = <_NavItem>[
      _NavItem(
          icon: Icons.home_outlined,
          label: 'Главная',
          path: AppRoutes.waiterHome),
      _NavItem(
          icon: Icons.table_restaurant_outlined,
          label: 'Столы',
          path: AppRoutes.waiterTables),
      _NavItem(
          icon: Icons.list_alt_outlined,
          label: canViewAllOrders ? 'Заказы' : 'Мои заказы',
          path: AppRoutes.waiterOrders),
      if (showWaiterReport)
        _NavItem(
            icon: Icons.receipt_long_outlined,
            label: 'Отчёт',
            path: AppRoutes.waiterReport),
    ];

    final body = Column(
      children: [
        const ConnectionBanner(),
        Expanded(child: child),
      ],
    );

    if (isWide) {
      final selected = _selectedIndex(GoRouterState.of(context).matchedLocation,
          railDestinations.map((e) => e.path).toList());
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: selected,
                onDestinationSelected: (idx) {
                  final p = railDestinations[idx].path;
                  if (p != GoRouterState.of(context).matchedLocation) {
                    context.go(p);
                  }
                },
                labelType: NavigationRailLabelType.all,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      const Icon(Icons.local_cafe, color: AppColors.primary),
                      const SizedBox(height: 4),
                      Text(user?.fullName ?? '—',
                          textAlign: TextAlign.center,
                          style: AppText.caption),
                    ],
                  ),
                ),
                trailing: _LogoutButton(),
                destinations: [
                  for (final d in railDestinations)
                    NavigationRailDestination(
                      icon: Icon(d.icon),
                      label: Text(d.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: body),
            ],
          ),
        ),
      );
    }

    final phoneSelected = _selectedPhoneIndex(
      GoRouterState.of(context).matchedLocation,
      phoneDestinations.map((e) => e.path).toList(),
    );
    final isOnNewOrder = GoRouterState.of(context).matchedLocation
        .startsWith(AppRoutes.waiterNewOrder);

    return Scaffold(
      body: SafeArea(child: body),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          if (!isOnNewOrder) context.go(AppRoutes.waiterNewOrder);
        },
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 4,
        tooltip: 'Новый заказ',
        shape: const CircleBorder(),
        child: const Icon(Icons.add, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        notchMargin: 8,
        height: 64,
        padding: EdgeInsets.zero,
        shape: const CircularNotchedRectangle(),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: _buildPhoneItems(
            context,
            phoneDestinations,
            phoneSelected,
          ),
        ),
      ),
    );
  }

  // Раскладка кнопок нижней панели вокруг центрального FAB:
  // делим на левую и правую половины, в середине — gap 56 px под FAB.
  // Если пунктов нечётное число (например, без права «Мини-отчёт» их 3),
  // добавляем пустой Expanded на сторону с меньшим количеством, чтобы
  // FAB оставался ровно по центру и не наезжал на крайнюю слева/справа
  // вкладку. Без этого «Столы» влезали под кнопку «+».
  List<Widget> _buildPhoneItems(
    BuildContext context,
    List<_NavItem> items,
    int selected,
  ) {
    final n = items.length;
    final leftCount = n ~/ 2;
    final rightCount = n - leftCount;
    final left = items.take(leftCount).toList();
    final right = items.skip(leftCount).toList();

    Widget tab(_NavItem d, int globalIdx) {
      final isSelected = globalIdx == selected;
      final color = isSelected
          ? AppColors.primary
          : AppColors.textSecondaryOf(context);
      return Expanded(
        child: InkResponse(
          onTap: () {
            final loc = GoRouterState.of(context).matchedLocation;
            if (d.path != loc) context.go(d.path);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(d.icon, color: color, size: 22),
                const SizedBox(height: 2),
                Text(d.label,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: color),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1),
              ],
            ),
          ),
        ),
      );
    }

    return [
      // Если левая часть короче (нечётное число пунктов) — балансируем
      // пустым Expanded слева, чтобы общая ширина одинакова была с обеих
      // сторон от gap-а под FAB.
      if (leftCount < rightCount)
        const Expanded(child: SizedBox.shrink()),
      for (var i = 0; i < left.length; i++) tab(left[i], i),
      // Gap ровно под FAB notch, чтобы текст не лез под кнопку «+».
      const SizedBox(width: 56),
      for (var i = 0; i < right.length; i++) tab(right[i], left.length + i),
      if (rightCount < leftCount)
        const Expanded(child: SizedBox.shrink()),
    ];
  }

  int _selectedIndex(String location, List<String> paths) {
    for (var i = 0; i < paths.length; i++) {
      if (location == paths[i] || location.startsWith('${paths[i]}/')) return i;
    }
    return 0;
  }

  /// Для телефонной раскладки: «Новый заказ» в FAB не считается выбранным
  /// пунктом нижней панели. Если открыт экран нового заказа — снимаем
  /// подсветку со всех пунктов.
  int _selectedPhoneIndex(String location, List<String> paths) {
    if (location.startsWith(AppRoutes.waiterNewOrder)) return -1;
    return _selectedIndex(location, paths);
  }
}

class _NavItem {
  const _NavItem({required this.icon, required this.label, required this.path});
  final IconData icon;
  final String label;
  final String path;
}

class _LogoutButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: IconButton(
        icon: const Icon(Icons.logout),
        tooltip: 'Выйти',
        onPressed: () async {
          await ref.read(authApiProvider).logout();
          await ref.read(authSessionProvider.notifier).logout();
        },
      ),
    );
  }
}
