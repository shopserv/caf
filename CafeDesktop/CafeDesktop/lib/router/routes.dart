/// Константы всех маршрутов. Используем строки, а не `go_router`-API,
/// чтобы можно было сравнивать и строить навигацию без импорта роутера.
class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String dashboard = '/';
  static const String pos = '/pos';
  static const String orders = '/orders';
  static const String tables = '/tables';
  static const String stock = '/stock';
  static const String debts = '/debts';
  static const String finance = '/finance';
  static const String report = '/report';
  static const String staff = '/staff';
  static const String expenses = '/expenses';
  static const String menuMgmt = '/menu-mgmt';
  static const String analytics = '/analytics';
  static const String calc = '/calc';
  static const String settings = '/settings';
}
