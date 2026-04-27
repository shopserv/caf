import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/ws_client.dart';
import '../models/models.dart' as m;
import '../models/models.dart' show UserInfo, CashboxStatus, OrderInfo, TableInfo, MenuItem, Employee;

/// Центральное состояние приложения: авторизация, сервер, realtime.
///
/// Связь с UI — через [ChangeNotifier] (Provider).
class AppState extends ChangeNotifier {
  final ApiClient api = ApiClient();
  WsClient? _ws;

  /// Таймер heartbeat'а — каждые 30 с шлём POST /auth/heartbeat.
  /// Без этого backend считает POS терминал офлайн (нет last_seen),
  /// и админ-плитка «Сотрудников онлайн» показывает 0.
  Timer? _heartbeatTimer;

  UserInfo? user;
  bool _loading = false;
  String? _error;

  /// Показывать ли виртуальную клавиатуру при тапе по полям ввода.
  /// Если на машине есть физическая клавиатура — пользователь может выключить.
  bool virtualKeyboardEnabled = true;

  // Кэш — обновляется через [refreshAll] и WS-события.
  CashboxStatus? cashbox;
  List<OrderInfo> activeOrders = [];
  List<TableInfo> tables = [];
  List<m.Category> categories = [];
  List<MenuItem> menu = [];
  List<Employee> employees = [];

  String? get error => _error;
  bool get loading => _loading;
  bool get isAuthed => user != null && api.token != null;
  List<String> get permissions => user?.permissions ?? const [];

  Stream<Map<String, dynamic>> get events =>
      _ws?.events ?? const Stream<Map<String, dynamic>>.empty();

  /// Проверка прав доступа к разделу/действию.
  ///
  /// Админ всегда видит всё. Для остальных учитываются зависимости,
  /// которые уже раскрыты сервером в `permissions`.
  bool hasPermission(String perm) {
    if (user == null) return false;
    if (user!.role == 'admin') return true;
    const aliases = {
      'orders': ['orders_view'],
      'pos': ['orders_create'],
      'expenses': ['expenses_view'],
      'finance': ['reports_full', 'report'],
    };
    final needed = [perm, ...(aliases[perm] ?? const [])];
    return needed.any(permissions.contains);
  }

  // ---------------- Инициализация / настройки ----------------

  Future<void> loadSettings() async {
    final p = await SharedPreferences.getInstance();
    api.host = p.getString('server_host') ?? 'localhost';
    api.port = p.getInt('server_port') ?? 8000;
    api.clientId = p.getString('client_id') ?? 'pos_terminal_1';
    virtualKeyboardEnabled = p.getBool('virtual_kb_enabled') ?? true;
    notifyListeners();
  }

  Future<void> saveServer(
      {required String host, required int port, required String clientId}) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('server_host', host);
    await p.setInt('server_port', port);
    await p.setString('client_id', clientId);
    api.host = host;
    api.port = port;
    api.clientId = clientId;
    notifyListeners();
  }

  Future<void> setVirtualKeyboard(bool enabled) async {
    virtualKeyboardEnabled = enabled;
    final p = await SharedPreferences.getInstance();
    await p.setBool('virtual_kb_enabled', enabled);
    notifyListeners();
  }

  // ---------------- AUTH ----------------

  Future<void> login(String username, String password) async {
    _setLoading(true);
    try {
      final r = await api.login(username, password);
      user = r.user;

      // Для неадминов берём "сырой" список прав из карточки сотрудника —
      // то, что явно выбрал админ при создании. Сервер в ответе login
      // раскрывает зависимости, из-за чего меню «разрастается».
      // Если сотрудник не может получить свою карточку (нет staff-доступа),
      // оставляем эффективные права из ответа login.
      if (r.user.role != 'admin') {
        try {
          final emp = await api.getEmployee(r.user.id);
          final raw = emp.permissions;
          if (raw.isNotEmpty) {
            user = r.user.copyWith(permissions: raw);
          }
        } catch (_) {
          // fallback to effective permissions from login response
        }
      }

      _ws = WsClient(
        host: api.host,
        port: api.port,
        clientId: api.clientId,
        userName: r.user.fullName,
        role: r.user.role,
      );
      _ws!.start();
      _ws!.events.listen(_onWsEvent);
      _startHeartbeat();
      _error = null;
      await refreshAll();
    } on ApiException catch (e) {
      _error = e.message;
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> logout() async {
    _stopHeartbeat();
    try {
      await api.logout();
    } catch (_) {}
    await _ws?.stop();
    _ws = null;
    user = null;
    activeOrders = [];
    tables = [];
    menu = [];
    categories = [];
    employees = [];
    notifyListeners();
  }

  /// Запускает периодический POST /auth/heartbeat.
  /// Раньше POS этого не делал — из-за чего в админке (мобильной и
  /// десктопной) плитка «Сотрудников онлайн» всегда показывала 0,
  /// даже если работали два терминала.
  void _startHeartbeat() {
    _stopHeartbeat();
    // Сразу дёрнем, чтобы last_seen выставился без задержки.
    unawaited(_beat());
    _heartbeatTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _beat(),
    );
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  Future<void> _beat() async {
    if (user == null || api.token == null) return;
    try {
      await api.heartbeat();
    } catch (_) {
      // сетевые сбои молча игнорируем — WS-клиент уже отвечает за
      // статус соединения.
    }
  }

  // ---------------- Данные ----------------

  Future<void> refreshAll() async {
    final futures = <Future<void>>[
      refreshCashbox(),
      refreshCategories(),
      refreshMenu(),
      refreshTables(),
      refreshActiveOrders(),
    ];
    await Future.wait(futures, eagerError: false);
  }

  Future<void> refreshCashbox() async {
    try {
      cashbox = await api.cashboxStatus();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshCategories() async {
    try {
      categories = await api.getCategories();
      if (categories.isEmpty) {
        try {
          await api.seedDefaultCategories();
          categories = await api.getCategories();
        } catch (_) {}
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshMenu() async {
    try {
      menu = await api.getMenu(availableOnly: false);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshTables() async {
    try {
      tables = await api.getTables();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshActiveOrders() async {
    try {
      activeOrders = await api.getActiveOrders();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshEmployees() async {
    try {
      employees = await api.getEmployees();
      notifyListeners();
    } catch (_) {}
  }

  // ---------------- Realtime ----------------

  void _onWsEvent(Map<String, dynamic> e) {
    final event = e['event']?.toString() ?? '';
    switch (event) {
      case 'order_created':
      case 'order_status_changed':
      case 'order_updated':
      case 'order_paid':
      case 'order_item_cancelled':
        refreshActiveOrders();
        break;
      case 'table_status_changed':
        refreshTables();
        break;
    }
  }

  void _setLoading(bool v) {
    _loading = v;
    notifyListeners();
  }
}
