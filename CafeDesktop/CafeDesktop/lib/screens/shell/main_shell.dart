import 'dart:io' show Platform, exit;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:window_manager/window_manager.dart';

import '../../core/api/settings_api.dart';
import '../../core/auth.dart';
import '../../core/heartbeat.dart';
import '../../core/layout.dart';
import '../../core/providers/debts_providers.dart';
import '../../core/providers/orders_providers.dart';
import '../../core/providers/stock_providers.dart';
import '../../core/theme.dart';
import '../../router/app_router.dart' show shellNavigatorKey;
import '../../router/routes.dart';

/// Корректное закрытие приложения.
///
/// На web ничего не делаем (вкладку за нас закрыть нельзя).
/// На мобильных — `SystemNavigator.pop()`.
/// На десктопе — каскад: выходим из fullscreen → снимаем preventClose
/// → аккуратно закрываем окно (`close`). Если через 700 мс процесс
/// всё ещё жив — жёстко завершаем через `exit(0)`. Это даёт чистый
/// выход в нормальных условиях и гарантированно закрывает программу
/// даже если window_manager на каком-то WM ведёт себя нестабильно
/// (раньше `destroy()` на Windows в fullscreen ломал рендер и
/// приложение падало вместо корректного выхода).
Future<void> exitApp() async {
  if (kIsWeb) return;
  try {
    if (Platform.isAndroid || Platform.isIOS) {
      await SystemNavigator.pop();
      return;
    }
  } catch (_) {/* ignore */}
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    // Плановое закрытие: сначала выходим из fullscreen, затем close().
    // Каждый шаг в своём try/catch — один провалившийся вызов
    // не должен мешать остальным.
    try {
      await windowManager.setFullScreen(false);
    } catch (_) {/* ignore */}
    try {
      await windowManager.setPreventClose(false);
    } catch (_) {/* ignore */}
    try {
      await windowManager.close();
    } catch (_) {/* ignore */}
    // Страховка: если окно не закрылось за 700 мс — жёсткий выход.
    // Для киоска/POS это допустимое поведение.
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }
  // Финальный фоллбек: всегда гарантируем выход процесса.
  // Без этого на некоторых WM кнопка «Выйти» выглядела как «краш»
  // (окно оставалось в fullscreen с чёрным экраном).
  try {
    exit(0);
  } catch (_) {/* ignore */}
}

/// Показываем подтверждение перед выходом: пользователь мог случайно
/// нажать на кнопку X в сайдбаре/шапке.
Future<void> confirmAndExit(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Закрыть программу?'),
      content: const Text(
          'Все несохранённые действия будут потеряны. '
          'Убедитесь, что касса и заказы в нужном состоянии.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Выйти'),
        ),
      ],
    ),
  );
  if (ok == true) await exitApp();
}

/// Главный каркас приложения. Адаптивный:
/// * compact (<700) — только AppBar с гамбургером, меню в Drawer.
/// * medium (700–1100) — свёрнутый NavigationRail (только иконки) + контент.
/// * expanded (>1100) — NavigationRail с подписями + контент.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).uri.path;
    final user = ref.watch(authSessionProvider).user;
    // Подхватываем валюту из серверных настроек (side-effect).
    ref.watch(currencySyncProvider);
    // Подхватываем настройки принтера → PdfExport (чтобы отчёты тоже
    // шли на выбранный принтер напрямую, без системного диалога).
    ref.watch(printingDefaultsSyncProvider);
    // Heartbeat для честного списка онлайн-терминалов.
    ref.watch(heartbeatProvider);
    final bp = AppBreakpoints.of(context);

    // Фильтруем пункты меню по правам пользователя. Админ видит всё.
    final items = _navItems
        .where((it) => _canAccess(user, it.permissionKey))
        .toList(growable: false);
    final selectedIndex = items.indexWhere(
      (e) => location == e.path || location.startsWith('${e.path}/'),
    );
    final idx = selectedIndex < 0 ? 0 : selectedIndex;

    final userName = user?.fullName.isNotEmpty == true
        ? user!.fullName
        : user?.username ?? '';
    final role = user?.role ?? '';

    final lowStockCount =
        ref.watch(lowStockProvider).valueOrNull?.length ?? 0;
    final clientsWithDebt =
        ref.watch(clientsWithDebtCountProvider).valueOrNull ?? 0;
    final activeOrdersCount = ref.watch(activeOrdersCountProvider);

    final badges = <String, String>{
      if (activeOrdersCount > 0) AppRoutes.orders: '$activeOrdersCount',
      if (lowStockCount > 0) AppRoutes.stock: '$lowStockCount',
      if (clientsWithDebt > 0) AppRoutes.debts: '$clientsWithDebt',
    };

    Future<void> logout() async {
      await ref.read(authSessionProvider.notifier).logout();
    }

    void go(int i) {
      // Сбрасываем любые императивно push'нутые экраны поверх shell-навигатора
      // (например, карточка клиента из списка долгов), иначе после
      // Navigator.push такой экран остаётся видимым и блокирует переключение
      // вкладок — внешне это выглядит как «зависание интерфейса».
      final shellNav = shellNavigatorKey.currentState;
      if (shellNav != null && shellNav.canPop()) {
        shellNav.popUntil((route) => route.isFirst);
      }
      context.go(items[i].path);
      if (bp.isCompact) Navigator.of(context).maybePop();
    }

    if (bp.isCompact) {
      return Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              const Icon(Icons.coffee, color: AppColors.primary, size: 22),
              const SizedBox(width: 8),
              Text(items[idx].label),
            ],
          ),
          // Кнопки «свернуть» и «закрыть программу» вынесены в
          // нижний блок пользователя в боковом меню (Drawer →
          // _UserBlock) — раньше они были в AppBar, но мешали
          // содержимому экранов и плохо читались на маленьких
          // диагоналях.
          actions: const [],
        ),
        drawer: Drawer(
          child: _DrawerNav(
            items: items,
            selectedIndex: idx,
            onTap: go,
            userName: userName,
            role: role,
            onLogout: logout,
            badges: badges,
          ),
        ),
        body: child,
      );
    }

    // Программа стартует в fullscreen, системного заголовка нет.
    // Кнопки «свернуть» и «закрыть программу» теперь живут в
    // нижнем блоке пользователя на боковой панели (см. _UserBlock).
    // Раньше они висели как Positioned-overlay в правом верхнем
    // углу и перекрывали верхний ряд элементов на дашборде, отчётах
    // и в карточках — поэтому overlay убран.
    return Scaffold(
      body: Row(
        children: [
          _Rail(
            items: items,
            selectedIndex: idx,
            expanded: bp.isAtLeastExpanded,
            userName: userName,
            role: role,
            onTap: go,
            onLogout: logout,
            badges: badges,
          ),
          const VerticalDivider(width: 1),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.path,
    required this.label,
    required this.icon,
    required this.permissionKey,
  });

  final String path;
  final String label;
  final IconData icon;

  /// Ключ правила доступа (совместимо с api_client.has_permission в PyQt).
  /// Пустая строка = всегда доступно (например, «Настройки»).
  final String permissionKey;
}

const _navItems = <_NavItem>[
  _NavItem(path: AppRoutes.dashboard, label: 'Дашборд',
      icon: Icons.dashboard_outlined, permissionKey: 'dashboard'),
  // Вкладка «Касса» убрана из навигации по запросу. Маршрут /pos остался —
  // на нём теперь рендерится экран «Создать заказ» (см. pos_screen.dart),
  // который открывается из FAB Дашборда / Заказов / диалога стола.
  _NavItem(path: AppRoutes.orders, label: 'Заказы',
      icon: Icons.receipt_long_outlined, permissionKey: 'orders'),
  _NavItem(path: AppRoutes.tables, label: 'Столы',
      icon: Icons.table_restaurant_outlined, permissionKey: 'tables'),
  _NavItem(path: AppRoutes.stock, label: 'Склад',
      icon: Icons.inventory_2_outlined, permissionKey: 'stock'),
  _NavItem(path: AppRoutes.debts, label: 'Долги',
      icon: Icons.credit_card_off_outlined, permissionKey: 'debts'),
  _NavItem(path: AppRoutes.finance, label: 'Финансы',
      icon: Icons.account_balance_outlined, permissionKey: 'finance'),
  _NavItem(path: AppRoutes.report, label: 'Отчёты',
      icon: Icons.bar_chart_outlined, permissionKey: 'report'),
  _NavItem(path: AppRoutes.staff, label: 'Сотрудники',
      icon: Icons.badge_outlined, permissionKey: 'staff'),
  _NavItem(path: AppRoutes.expenses, label: 'Расходы',
      icon: Icons.payments_outlined, permissionKey: 'expenses'),
  _NavItem(path: AppRoutes.menuMgmt, label: 'Меню',
      icon: Icons.restaurant_menu_outlined, permissionKey: 'menu'),
  _NavItem(path: AppRoutes.analytics, label: 'Аналитика',
      icon: Icons.analytics_outlined, permissionKey: 'analytics'),
  _NavItem(path: AppRoutes.calc, label: 'Калькуляция',
      icon: Icons.calculate_outlined, permissionKey: 'calc'),
  _NavItem(path: AppRoutes.settings, label: 'Настройки',
      icon: Icons.settings_outlined, permissionKey: 'settings'),
];

/// Проверка прав доступа: админ видит всё; иначе сверяем с
/// `user.permissions` с учётом псевдонимов (legacy-маппинг вида
/// `pos → orders_create`, `orders → orders_view`, `finance → reports_full`).
/// Пустой ключ = нет проверки (дефолт для маршрутов без ограничений).
bool _canAccess(AuthUser? user, String key) {
  if (key.isEmpty) return true;
  if (user == null) return false;
  return user.canAccess(key);
}

class _Rail extends StatelessWidget {
  const _Rail({
    required this.items,
    required this.selectedIndex,
    required this.expanded,
    required this.userName,
    required this.role,
    required this.onTap,
    required this.onLogout,
    required this.badges,
  });

  final List<_NavItem> items;
  final int selectedIndex;
  final bool expanded;
  final String userName;
  final String role;
  final ValueChanged<int> onTap;
  final VoidCallback onLogout;
  final Map<String, String> badges;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: expanded ? 220 : 72,
      color: cs.surface,
      child: Column(
        children: [
          _Brand(expanded: expanded),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: items.length,
              itemBuilder: (_, i) => _RailTile(
                item: items[i],
                selected: i == selectedIndex,
                expanded: expanded,
                onTap: () => onTap(i),
                badge: badges[items[i].path],
              ),
            ),
          ),
          const Divider(height: 1),
          _UserBlock(
            expanded: expanded,
            userName: userName,
            role: role,
            onLogout: onLogout,
          ),
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.expanded});
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: 24, horizontal: expanded ? 16 : 0,
      ),
      child: Row(
        mainAxisAlignment:
            expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
        children: [
          const Icon(Icons.coffee, color: AppColors.primary, size: 24),
          if (expanded) ...[
            const SizedBox(width: 8),
            Text('CaféOS',
                style:
                    AppTextStyles.h3.copyWith(color: AppColors.primary)),
          ],
        ],
      ),
    );
  }
}

class _RailTile extends StatelessWidget {
  const _RailTile({
    required this.item,
    required this.selected,
    required this.expanded,
    required this.onTap,
    this.badge,
  });

  final _NavItem item;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = selected ? cs.primary : cs.onSurfaceVariant;
    final icon = _BadgedIcon(icon: item.icon, color: color, badge: badge);
    final tile = Container(
      padding: EdgeInsets.symmetric(
        horizontal: expanded ? 16 : 0, vertical: 12,
      ),
      color:
          selected ? cs.primary.withValues(alpha: 0.10) : null,
      child: expanded
          ? Row(
              children: [
                icon,
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? cs.primary : cs.onSurface,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            )
          : Center(child: icon),
    );
    return InkWell(
      onTap: onTap,
      child: expanded
          ? tile
          : Tooltip(message: item.label, waitDuration: const Duration(milliseconds: 400), child: tile),
    );
  }
}

class _UserBlock extends StatelessWidget {
  const _UserBlock({
    required this.expanded,
    required this.userName,
    required this.role,
    required this.onLogout,
  });

  final bool expanded;
  final String userName;
  final String role;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final avatar = CircleAvatar(
      radius: 16,
      backgroundColor: AppColors.primary,
      child: Text(
        userName.isNotEmpty ? userName[0].toUpperCase() : '?',
        style: const TextStyle(color: Colors.white, fontSize: 14),
      ),
    );
    final isDesktop = !kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS);
    Future<void> minimize() async {
      try {
        await windowManager.setFullScreen(false);
      } catch (_) {/* ignore */}
      try {
        await windowManager.minimize();
      } catch (_) {/* ignore */}
    }

    if (!expanded) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Tooltip(
              message: userName.isEmpty ? 'Пользователь' : userName,
              child: avatar,
            ),
            const SizedBox(height: 4),
            IconButton(
              icon: const Icon(Icons.logout, size: 18),
              tooltip: 'Сменить пользователя',
              onPressed: onLogout,
            ),
            if (isDesktop)
              IconButton(
                icon: const Icon(Icons.minimize, size: 18),
                tooltip: 'Свернуть',
                onPressed: minimize,
              ),
            IconButton(
              icon: const Icon(Icons.power_settings_new,
                  size: 18, color: AppColors.danger),
              tooltip: 'Закрыть программу',
              onPressed: () => confirmAndExit(context),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          avatar,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(userName,
                    style: AppTextStyles.body,
                    overflow: TextOverflow.ellipsis),
                if (role.isNotEmpty)
                  Text(role,
                      style: AppTextStyles.caption,
                      overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout, size: 18),
            tooltip: 'Сменить пользователя',
            onPressed: onLogout,
          ),
          if (isDesktop)
            IconButton(
              icon: const Icon(Icons.minimize, size: 18),
              tooltip: 'Свернуть',
              onPressed: minimize,
            ),
          IconButton(
            icon: const Icon(Icons.power_settings_new,
                size: 18, color: AppColors.danger),
            tooltip: 'Закрыть программу',
            onPressed: () => confirmAndExit(context),
          ),
        ],
      ),
    );
  }
}

class _DrawerNav extends StatelessWidget {
  const _DrawerNav({
    required this.items,
    required this.selectedIndex,
    required this.onTap,
    required this.userName,
    required this.role,
    required this.onLogout,
    required this.badges,
  });

  final List<_NavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onTap;
  final String userName;
  final String role;
  final VoidCallback onLogout;
  final Map<String, String> badges;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          const _Brand(expanded: true),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: items.length,
              itemBuilder: (_, i) => _RailTile(
                item: items[i],
                selected: i == selectedIndex,
                expanded: true,
                onTap: () => onTap(i),
                badge: badges[items[i].path],
              ),
            ),
          ),
          const Divider(height: 1),
          _UserBlock(
            expanded: true,
            userName: userName,
            role: role,
            onLogout: onLogout,
          ),
        ],
      ),
    );
  }
}

class _BadgedIcon extends StatelessWidget {
  const _BadgedIcon({
    required this.icon,
    required this.color,
    this.badge,
  });

  final IconData icon;
  final Color color;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(icon, size: 22, color: color);
    if (badge == null || badge!.isEmpty) return iconWidget;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        iconWidget,
        Positioned(
          right: -6,
          top: -4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: AppColors.danger,
              borderRadius: BorderRadius.circular(8),
            ),
            constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
            child: Text(
              badge!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                height: 1.3,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
