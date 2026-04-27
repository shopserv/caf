import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth.dart';
import '../screens/analytics/analytics_screen.dart';
import '../screens/calc/calc_screen.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/debts/debts_screen.dart';
import '../screens/expenses/expenses_screen.dart';
import '../screens/finance/finance_screen.dart';
import '../screens/login/login_screen.dart';
import '../screens/menu_mgmt/menu_mgmt_screen.dart';
import '../screens/orders/orders_screen.dart';
import '../screens/pos/pos_screen.dart';
import '../screens/report/report_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/shell/main_shell.dart';
import '../screens/staff/staff_screen.dart';
import '../screens/stock/stock_screen.dart';
import '../screens/tables/tables_screen.dart';
import 'routes.dart';

/// Преобразует StateNotifier в Listenable для go_router refresh.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Ref ref) {
    ref.listen(authSessionProvider, (_, __) => notifyListeners());
  }
}

/// Ключ навигатора оболочки (ShellRoute). Нужен, чтобы при переключении
/// вкладок в боковом меню сбрасывать любые императивно push'нутые
/// поверх экраны (например, карточка клиента из списка долгов).
/// Без этого после Navigator.push на внутренний навигатор клик по другой
/// вкладке менял URL у go_router, но визуально оставался push'нутый
/// экран — пользователь видел «зависание» интерфейса.
final shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

/// Плавный фейд при переключении вкладок в shell — вместо резкого
/// `NoTransitionPage`, который даёт белую «вспышку» между экранами.
CustomTransitionPage<T> _fadePage<T>(Widget child) {
  return CustomTransitionPage<T>(
    child: child,
    transitionDuration: const Duration(milliseconds: 180),
    reverseTransitionDuration: const Duration(milliseconds: 120),
    transitionsBuilder: (_, animation, __, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    ),
  );
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh(ref);

  return GoRouter(
    initialLocation: AppRoutes.dashboard,
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(authSessionProvider);
      final loggingIn = state.matchedLocation == AppRoutes.login;

      if (!session.isAuthenticated) {
        return loggingIn ? null : AppRoutes.login;
      }
      if (loggingIn) return AppRoutes.dashboard;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        pageBuilder: (_, __) =>
            const NoTransitionPage(child: LoginScreen()),
      ),
      ShellRoute(
        navigatorKey: shellNavigatorKey,
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.dashboard,
            pageBuilder: (_, __) => _fadePage(const DashboardScreen()),
          ),
          GoRoute(
            path: AppRoutes.pos,
            pageBuilder: (_, __) => _fadePage(const PosScreen()),
          ),
          GoRoute(
            path: AppRoutes.orders,
            pageBuilder: (_, __) => _fadePage(const OrdersScreen()),
          ),
          GoRoute(
            path: AppRoutes.tables,
            pageBuilder: (_, __) => _fadePage(const TablesScreen()),
          ),
          GoRoute(
            path: AppRoutes.stock,
            pageBuilder: (_, __) => _fadePage(const StockScreen()),
          ),
          GoRoute(
            path: AppRoutes.debts,
            pageBuilder: (_, __) => _fadePage(const DebtsScreen()),
          ),
          GoRoute(
            path: AppRoutes.finance,
            pageBuilder: (_, __) => _fadePage(const FinanceScreen()),
          ),
          GoRoute(
            path: AppRoutes.report,
            pageBuilder: (_, __) => _fadePage(const ReportScreen()),
          ),
          GoRoute(
            path: AppRoutes.staff,
            pageBuilder: (_, __) => _fadePage(const StaffScreen()),
          ),
          GoRoute(
            path: AppRoutes.expenses,
            pageBuilder: (_, __) => _fadePage(const ExpensesScreen()),
          ),
          GoRoute(
            path: AppRoutes.menuMgmt,
            pageBuilder: (_, __) => _fadePage(const MenuMgmtScreen()),
          ),
          GoRoute(
            path: AppRoutes.analytics,
            pageBuilder: (_, __) => _fadePage(const AnalyticsScreen()),
          ),
          GoRoute(
            path: AppRoutes.calc,
            pageBuilder: (_, __) => _fadePage(const CalcScreen()),
          ),
          GoRoute(
            path: AppRoutes.settings,
            pageBuilder: (_, __) => _fadePage(const SettingsScreen()),
          ),
        ],
      ),
    ],
  );
});
