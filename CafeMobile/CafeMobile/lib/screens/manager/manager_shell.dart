import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/auth_api.dart';
import '../../core/auth.dart';
import '../../core/theme.dart';
import '../../router/router.dart';
import '../../widgets/connection_banner.dart';

class ManagerShell extends ConsumerWidget {
  const ManagerShell({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authSessionProvider).user;
    final isWide = MediaQuery.sizeOf(context).width >= 720;

    final destinations = <_NavItem>[
      _NavItem(
          icon: Icons.dashboard_outlined,
          label: 'Главная',
          path: AppRoutes.managerDashboard),
      _NavItem(
          icon: Icons.list_alt_outlined,
          label: 'Заказы',
          path: AppRoutes.managerOrders),
      _NavItem(
          icon: Icons.bar_chart,
          label: 'Отчёты',
          path: AppRoutes.managerReports),
      _NavItem(
          icon: Icons.people_outline,
          label: 'Сотрудники',
          path: AppRoutes.managerStaff),
      _NavItem(
          icon: Icons.settings_outlined,
          label: 'Настройки',
          path: AppRoutes.managerSettings),
    ];

    final selected = _selectedIndex(GoRouterState.of(context).matchedLocation,
        destinations.map((e) => e.path).toList());

    void onTap(int idx) {
      final p = destinations[idx].path;
      if (p != GoRouterState.of(context).matchedLocation) context.go(p);
    }

    final body = Column(
      children: [
        const ConnectionBanner(),
        Expanded(child: child),
      ],
    );

    if (isWide) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: selected,
                onDestinationSelected: onTap,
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
                trailing: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: IconButton(
                    icon: const Icon(Icons.logout),
                    tooltip: 'Выйти',
                    onPressed: () async {
                      await ref.read(authApiProvider).logout();
                      await ref.read(authSessionProvider.notifier).logout();
                    },
                  ),
                ),
                destinations: [
                  for (final d in destinations)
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

    return Scaffold(
      body: SafeArea(child: body),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: onTap,
        destinations: [
          for (final d in destinations)
            NavigationDestination(icon: Icon(d.icon), label: d.label),
        ],
      ),
    );
  }

  int _selectedIndex(String location, List<String> paths) {
    for (var i = 0; i < paths.length; i++) {
      if (location == paths[i] || location.startsWith('${paths[i]}/')) return i;
    }
    return 0;
  }
}

class _NavItem {
  const _NavItem({required this.icon, required this.label, required this.path});
  final IconData icon;
  final String label;
  final String path;
}
