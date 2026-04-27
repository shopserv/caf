import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth.dart';
import '../screens/login/login_screen.dart';
import '../screens/manager/manager_dashboard.dart';
import '../screens/manager/manager_orders.dart';
import '../screens/manager/manager_reports.dart';
import '../screens/manager/manager_shell.dart';
import '../screens/manager/manager_staff.dart';
import '../screens/manager/manager_settings.dart';
import '../screens/manager/manager_employee_detail.dart';
import '../screens/manager/manager_stock.dart';
import '../screens/waiter/waiter_home.dart';
import '../screens/waiter/waiter_new_order.dart';
import '../screens/waiter/waiter_orders.dart';
import '../screens/waiter/waiter_order_edit.dart';
import '../screens/waiter/waiter_report.dart';
import '../screens/waiter/waiter_shell.dart';
import '../screens/waiter/waiter_tables.dart';

class AppRoutes {
  static const login = '/login';

  // Waiter
  static const waiterHome = '/waiter';
  static const waiterTables = '/waiter/tables';
  static const waiterNewOrder = '/waiter/new-order';
  static const waiterOrders = '/waiter/orders';
  static const waiterOrderEdit = '/waiter/orders/:id/edit';
  static const waiterReport = '/waiter/report';

  // Manager
  static const managerDashboard = '/manager';
  static const managerOrders = '/manager/orders';
  static const managerReports = '/manager/reports';
  static const managerStaff = '/manager/staff';
  static const managerStaffDetail = '/manager/staff/:id';
  static const managerStock = '/manager/stock';
  static const managerSettings = '/manager/settings';
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final session = ref.watch(authSessionProvider);
  return GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: _AuthListenable(ref),
    redirect: (ctx, state) {
      final loggedIn = session.isAuthenticated;
      final goingToLogin = state.matchedLocation == AppRoutes.login;
      if (!loggedIn) {
        return goingToLogin ? null : AppRoutes.login;
      }
      // Уже залогинен — выбираем стартовую страницу по роли.
      if (goingToLogin) {
        return session.user!.isManagerOrAdmin
            ? AppRoutes.managerDashboard
            : AppRoutes.waiterHome;
      }
      // Если официант пытается зайти в менеджерскую секцию — редирект.
      final isManagerArea = state.matchedLocation.startsWith('/manager');
      if (isManagerArea && !session.user!.isManagerOrAdmin) {
        return AppRoutes.waiterHome;
      }
      // Если менеджер залез в waiter shell — пускаем (полезно проверять).
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (_, __) => const LoginScreen(),
      ),

      // ──────────── ОФИЦИАНТ ────────────
      ShellRoute(
        builder: (ctx, state, child) => WaiterShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.waiterHome,
            builder: (_, __) => const WaiterHomeScreen(),
          ),
          GoRoute(
            path: AppRoutes.waiterTables,
            builder: (_, __) => const WaiterTablesScreen(),
          ),
          GoRoute(
            path: AppRoutes.waiterNewOrder,
            builder: (ctx, state) {
              final tableId = int.tryParse(state.uri.queryParameters['table'] ?? '');
              return WaiterNewOrderScreen(initialTableId: tableId);
            },
          ),
          GoRoute(
            path: AppRoutes.waiterOrders,
            builder: (_, __) => const WaiterOrdersScreen(),
          ),
          GoRoute(
            path: AppRoutes.waiterOrderEdit,
            builder: (ctx, state) {
              final id = int.parse(state.pathParameters['id']!);
              return WaiterOrderEditScreen(orderId: id);
            },
          ),
          GoRoute(
            path: AppRoutes.waiterReport,
            builder: (_, __) => const WaiterReportScreen(),
          ),
        ],
      ),

      // ──────────── МЕНЕДЖЕР ────────────
      ShellRoute(
        builder: (ctx, state, child) => ManagerShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.managerDashboard,
            builder: (_, __) => const ManagerDashboardScreen(),
          ),
          GoRoute(
            path: AppRoutes.managerOrders,
            builder: (_, __) => const ManagerOrdersScreen(),
          ),
          GoRoute(
            path: AppRoutes.managerReports,
            builder: (_, __) => const ManagerReportsScreen(),
          ),
          GoRoute(
            path: AppRoutes.managerStaff,
            builder: (_, __) => const ManagerStaffScreen(),
          ),
          GoRoute(
            path: AppRoutes.managerStaffDetail,
            builder: (ctx, state) {
              final id = int.parse(state.pathParameters['id']!);
              return ManagerEmployeeDetailScreen(employeeId: id);
            },
          ),
          GoRoute(
            path: AppRoutes.managerStock,
            builder: (_, __) => const ManagerStockScreen(),
          ),
          GoRoute(
            path: AppRoutes.managerSettings,
            builder: (_, __) => const ManagerSettingsScreen(),
          ),
        ],
      ),
    ],
  );
});

/// Простой `Listenable`, который дёргает `notifyListeners()` каждый раз,
/// когда меняется AuthSession. Нужен для GoRouter.refreshListenable.
class _AuthListenable extends ChangeNotifier {
  _AuthListenable(this._ref) {
    _sub = _ref.listen<AuthSession>(authSessionProvider, (_, __) {
      notifyListeners();
    });
  }
  final Ref _ref;
  late final ProviderSubscription _sub;
  @override
  void dispose() {
    _sub.close();
    super.dispose();
  }
}
