import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import '../l10n/ru.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/exit_app.dart';
import '../widgets/common.dart';
import 'cash_drawer_screen.dart';
import 'close_order_screen.dart';
import 'debts_screen.dart';
import 'expenses_screen.dart';
import 'finance_screen.dart';
import 'login_screen.dart';
import 'menu_mgmt_screen.dart';
import 'orders_screen.dart';
import 'pos_screen.dart';
import 'print_settings_screen.dart';
import 'report_screen.dart';
import 'staff_screen.dart';
import 'stock_screen.dart';
import 'tables_screen.dart';

/// Навигационный элемент.
class NavSpec {
  final String key;
  final String label;
  final IconData icon;
  final WidgetBuilder builder;
  final List<String> requiredPerms;
  const NavSpec({
    required this.key,
    required this.label,
    required this.icon,
    required this.builder,
    required this.requiredPerms,
  });
}

/// Список всех доступных разделов. Фильтрация по правам — в [MainShell].
final List<NavSpec> allNav = [
  NavSpec(
    key: 'menu',
    label: L.navMenu,
    icon: Icons.restaurant_menu,
    builder: (_) => const PosScreen(),
    requiredPerms: ['orders_create', 'menu'],
  ),
  NavSpec(
    key: 'orders',
    label: L.navOrders,
    icon: Icons.receipt_long,
    builder: (_) => const OrdersScreen(),
    requiredPerms: ['orders_view'],
  ),
  NavSpec(
    key: 'close_order',
    label: L.navCloseOrder,
    icon: Icons.check_circle_outline,
    builder: (_) => const CloseOrderScreen(),
    requiredPerms: ['orders_close'],
  ),
  NavSpec(
    key: 'cash_drawer',
    label: L.navCashDrawer,
    icon: Icons.point_of_sale,
    builder: (_) => const CashDrawerScreen(),
    requiredPerms: ['cashbox_open', 'cashbox_close'],
  ),
  NavSpec(
    key: 'tables',
    label: L.navTables,
    icon: Icons.table_restaurant,
    builder: (_) => const TablesScreen(),
    requiredPerms: ['tables'],
  ),
  NavSpec(
    key: 'debts',
    label: L.navDebts,
    icon: Icons.credit_score,
    builder: (_) => const DebtsScreen(),
    requiredPerms: ['debts'],
  ),
  NavSpec(
    key: 'menu_mgmt',
    label: L.navMenuMgmt,
    icon: Icons.local_dining,
    builder: (_) => const MenuMgmtScreen(),
    requiredPerms: ['menu'],
  ),
  NavSpec(
    key: 'stock',
    label: L.navStock,
    icon: Icons.inventory_2,
    builder: (_) => const StockScreen(),
    requiredPerms: ['stock', 'stock_view'],
  ),
  NavSpec(
    key: 'expenses',
    label: L.navExpenses,
    icon: Icons.money_off,
    builder: (_) => const ExpensesScreen(),
    requiredPerms: ['expenses', 'expenses_view'],
  ),
  NavSpec(
    key: 'finance',
    label: L.navFinance,
    icon: Icons.bar_chart,
    builder: (_) => const FinanceScreen(),
    requiredPerms: ['reports_full', 'report'],
  ),
  NavSpec(
    key: 'report',
    label: L.navReport,
    icon: Icons.analytics_outlined,
    builder: (_) => const ReportScreen(),
    requiredPerms: ['reports_day', 'report', 'reports_full'],
  ),
  NavSpec(
    key: 'staff',
    label: L.navStaff,
    icon: Icons.badge,
    builder: (_) => const StaffScreen(),
    requiredPerms: ['staff'],
  ),
  NavSpec(
    key: 'print_settings',
    label: 'Печать',
    icon: Icons.print_outlined,
    builder: (_) => const PrintSettingsScreen(),
    requiredPerms: ['menu', 'orders_create', 'staff'],
  ),
];

/// Основная оболочка: логотип / сотрудник / часы / WiFi / кнопка refresh.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  String _current = 'menu';
  Timer? _clock;
  DateTime _now = DateTime.now();
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(
        const Duration(seconds: 1), (_) => setState(() => _now = DateTime.now()));
    _poll = Timer.periodic(const Duration(seconds: 30), (_) {
      context.read<AppState>().refreshActiveOrders();
      context.read<AppState>().refreshCashbox();
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _poll?.cancel();
    super.dispose();
  }

  List<NavSpec> get _visibleNav {
    final app = context.watch<AppState>();
    if (app.user?.role == 'admin') {
      return allNav;
    }
    return allNav
        .where((n) => n.requiredPerms.any(app.hasPermission))
        .toList();
  }

  NavSpec get _currentSpec {
    final visible = _visibleNav;
    return visible.firstWhere((n) => n.key == _current, orElse: () => visible.first);
  }

  @override
  Widget build(BuildContext context) {
    // Подписываемся на смену темы — без этого при переключении
    // AppThemeController.set() обновляет AppColors.*, но MainShell
    // не перерисовывается, пока не сработает другой notifyListeners
    // (например, refresh). Теперь смена темы мгновенно перерисовывает
    // верхнюю панель, нижнюю навигацию и текущий экран.
    context.watch<AppThemeController>();

    final visible = _visibleNav;
    if (visible.isEmpty) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock, color: AppColors.gold, size: 48),
                const SizedBox(height: 12),
                Text(
                  'У вашей учётной записи нет прав ни на один раздел.\nОбратитесь к администратору.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.text, fontSize: 16),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  icon: const Icon(Icons.logout),
                  label: const Text(L.logout),
                  onPressed: () async {
                    await context.read<AppState>().logout();
                    if (!mounted) return;
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!visible.any((n) => n.key == _current)) {
      _current = visible.first.key;
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(child: _currentSpec.builder(context)),
            _buildBottomNav(visible),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final app = context.watch<AppState>();
    final dateStr = DateFormat('dd MMM yyyy', 'ru').format(_now);
    final timeStr = DateFormat('HH:mm').format(_now);
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border2)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.gold, width: 2),
              color: AppColors.surface2,
            ),
            child: const Icon(Icons.coffee, color: AppColors.gold, size: 22),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('CaféOS',
                  style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 18,
                      fontWeight: FontWeight.w700)),
              Text('POS Terminal',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
            ],
          ),
          const Spacer(),
          _TopPill(
            icon: Icons.calendar_today,
            text: dateStr,
          ),
          const SizedBox(width: 10),
          _TopPill(
            icon: Icons.access_time,
            text: timeStr,
            color: AppColors.gold,
          ),
          const SizedBox(width: 16),
          Icon(
            app.cashbox?.isOpen == true
                ? Icons.lock_open
                : Icons.lock_outline,
            color: app.cashbox?.isOpen == true
                ? AppColors.green
                : AppColors.red,
          ),
          const SizedBox(width: 4),
          Text(
            app.cashbox?.isOpen == true ? L.cashboxIsOpen : L.cashboxIsClosed,
            style: TextStyle(
              color: app.cashbox?.isOpen == true
                  ? AppColors.green
                  : AppColors.red,
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 14),
          IconButton(
            tooltip: L.refresh,
            onPressed: () => app.refreshAll(),
            icon: Icon(Icons.refresh, color: AppColors.text),
          ),
          // Переключатель темы — раньше был спрятан в «Настройка
          // печати → Внешний вид»; теперь иконка всегда видна в
          // верхней панели (Авто → Светлая → Тёмная → Авто).
          const _ThemeToggleButton(),
          // Кнопки управления окном — на сенсорном POS заголовка нет
          // (`titleBarStyle: hidden`), а закрыть/свернуть приложение
          // должно быть возможно без клавиатуры. Видны только на
          // десктопных платформах.
          const _WindowControls(),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: AppColors.text),
            color: AppColors.surface2,
            onSelected: (v) async {
              if (v == 'logout') {
                await app.logout();
                if (!mounted) return;
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text(
                  '${app.user?.fullName ?? ''} · ${_roleLabelFor(app.user)}',
                  style: TextStyle(color: AppColors.textDim),
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: AppColors.red, size: 18),
                    SizedBox(width: 10),
                    Text(L.logout, style: TextStyle(color: AppColors.text)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNav(List<NavSpec> visible) {
    final app = context.watch<AppState>();
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border2)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          PillButton(
            label: L.navAdmin,
            icon: Icons.person_outline,
            selected: false,
            activeColor: AppColors.gold,
            onTap: () {
              showDialog(
                context: context,
                builder: (_) => const _AccountDialog(),
              );
            },
          ),
          const SizedBox(width: 12),
          OnlineDot(online: true, label: '${L.online}: 1'),
          const Spacer(),
          Expanded(
            flex: 6,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final n in visible) ...[
                    PillButton(
                      label: n.label,
                      icon: n.icon,
                      selected: n.key == _current,
                      onTap: () => setState(() => _current = n.key),
                    ),
                    const SizedBox(width: 10),
                  ],
                ],
              ),
            ),
          ),
          const Spacer(),
          if (app.user != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surface2,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.border2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.person, size: 16, color: AppColors.gold),
                  const SizedBox(width: 6),
                  Text(
                    app.user!.fullName,
                    style: TextStyle(
                        color: AppColors.text, fontSize: 13),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _roleLabelFor(UserInfo? u) {
    if (u == null) return '';
    // Должность, назначенная админом в десктопе, — источник истины.
    // role-enum на сервере по умолчанию = 'waiter', из-за чего менеджер
    // без явно проставленной роли показывался как «Официант».
    final pos = u.positionName?.trim();
    if (pos != null && pos.isNotEmpty) return pos;
    switch (u.role) {
      case 'admin':
        return L.roleAdmin;
      case 'manager':
        return L.roleManager;
      case 'waiter':
        return L.roleWaiter;
      default:
        return '';
    }
  }
}

class _TopPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;
  const _TopPill({required this.icon, required this.text, this.color});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border2),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color ?? AppColors.textDim),
          const SizedBox(width: 6),
          Text(text,
              style: TextStyle(
                  color: color ?? AppColors.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _AccountDialog extends StatelessWidget {
  const _AccountDialog();
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final u = app.user;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text('Аккаунт', style: TextStyle(color: AppColors.gold)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _row('ФИО', u?.fullName ?? '-'),
          _row('Логин', u?.username ?? '-'),
          _row('Роль', _roleText(u)),
          const SizedBox(height: 8),
          Text(
            'Сервер: ${app.api.host}:${app.api.port}',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          Text(
            'Терминал: ${app.api.clientId}',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('Экранная клавиатура',
                style: TextStyle(color: AppColors.text, fontSize: 14)),
            subtitle: Text(
              'Выкл. — ввод через физическую клавиатуру',
              style: TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
            activeColor: AppColors.gold,
            value: app.virtualKeyboardEnabled,
            onChanged: (v) => app.setVirtualKeyboard(v),
          ),
          const SizedBox(height: 4),
          Text('Права:', style: TextStyle(color: AppColors.textDim)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in (u?.permissions ?? const []))
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surface2,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.border2),
                  ),
                  child: Text(p,
                      style: TextStyle(
                          color: AppColors.textDim, fontSize: 11)),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(L.close),
        ),
      ],
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            SizedBox(
              width: 80,
              child: Text(k,
                  style: TextStyle(color: AppColors.textMuted)),
            ),
            Expanded(
                child: Text(v, style: TextStyle(color: AppColors.text))),
          ],
        ),
      );

  String _roleText(UserInfo? u) {
    if (u == null) return '-';
    final pos = u.positionName?.trim();
    if (pos != null && pos.isNotEmpty) return pos;
    switch (u.role) {
      case 'admin':
        return L.roleAdmin;
      case 'manager':
        return L.roleManager;
      case 'waiter':
        return L.roleWaiter;
      default:
        return '-';
    }
  }
}


/// Кнопки управления окном POS-приложения: «Свернуть» и «Выйти из
/// программы». Видны только на десктопных платформах (Windows / Linux /
/// macOS). Используются вместо системного заголовка, который скрыт
/// при запуске в полноэкранном режиме (`titleBarStyle: hidden`).
class _WindowControls extends StatelessWidget {
  const _WindowControls();

  bool get _isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  Future<void> _confirmExit(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          "Выйти из приложения?",
          style: TextStyle(color: AppColors.gold),
        ),
        content: Text(
          "POS-программа будет полностью закрыта.",
          style: TextStyle(color: AppColors.text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text("Отмена"),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text("Выйти"),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await exitApp();
  }

  Future<void> _minimize() async {
    try {
      // Перед сворачиванием выходим из fullscreen — иначе на Windows
      // окно остаётся «поверх всех» и сворачивание не срабатывает.
      await windowManager.setFullScreen(false);
      await windowManager.minimize();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_isDesktop) return const SizedBox.shrink();
    return Row(
      children: [
        IconButton(
          tooltip: "Свернуть",
          onPressed: _minimize,
          icon: Icon(Icons.minimize, color: AppColors.text),
        ),
        IconButton(
          tooltip: "Выйти из приложения",
          onPressed: () => _confirmExit(context),
          icon: const Icon(Icons.power_settings_new, color: AppColors.danger),
        ),
      ],
    );
  }
}

/// Иконка переключения темы. Показывает текущий режим
/// (Авто / Светлая / Тёмная) и при нажатии переходит к следующему по
/// циклу. Используется в верхней панели MainShell, чтобы пользователь
/// мог поменять тему не заходя в Настройки.
class _ThemeToggleButton extends StatelessWidget {
  const _ThemeToggleButton();

  @override
  Widget build(BuildContext context) {
    final ctl = context.watch<AppThemeController>();
    final mode = ctl.mode;
    final (IconData icon, String label) = switch (mode) {
      ThemeMode.system => (Icons.brightness_auto, 'Тема: Авто'),
      ThemeMode.light => (Icons.light_mode, 'Тема: Светлая'),
      ThemeMode.dark => (Icons.dark_mode, 'Тема: Тёмная'),
    };
    return IconButton(
      tooltip: '$label (нажмите чтобы сменить)',
      onPressed: () {
        final next = switch (mode) {
          ThemeMode.system => ThemeMode.light,
          ThemeMode.light => ThemeMode.dark,
          ThemeMode.dark => ThemeMode.system,
        };
        ctl.set(next);
      },
      icon: Icon(icon, color: AppColors.text),
    );
  }
}
