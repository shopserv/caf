import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/models.dart';

/// HTTP клиент для серверного API CafeOS.
///
/// Работает с FastAPI-бэкендом: авторизация по JWT, все эндпоинты `/api/...`.
class ApiException implements Exception {
  final int? statusCode;
  final String message;
  ApiException(this.message, {this.statusCode});
  @override
  String toString() => message;
}

class ApiClient {
  String host = 'localhost';
  int port = 8000;
  String clientId = 'pos_terminal_1';
  String? token;
  Duration timeout = const Duration(seconds: 15);

  /// URL пользователя/картинки без `/api` префикса.
  String get rootUrl => 'http://$host:$port';
  String get baseUrl => 'http://$host:$port/api';

  /// Абсолютный URL для картинки/ресурса с сервера.
  String? absoluteUrl(String? path) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    if (path.startsWith('/')) return '$rootUrl$path';
    return '$rootUrl/$path';
  }

  Map<String, String> _headers({bool json = true}) {
    final h = <String, String>{};
    if (json) h['Content-Type'] = 'application/json';
    if (token != null && token!.isNotEmpty) {
      h['Authorization'] = 'Bearer $token';
    }
    return h;
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v == null) return;
      q[k] = v.toString();
    });
    return Uri.parse('$baseUrl$path').replace(
      queryParameters: q.isEmpty ? null : q,
    );
  }

  Future<dynamic> _handle(Future<http.Response> fut) async {
    http.Response r;
    try {
      r = await fut.timeout(timeout);
    } on TimeoutException {
      throw ApiException('Превышено время ожидания сервера');
    } catch (e) {
      throw ApiException('Нет подключения к серверу: $e');
    }
    final status = r.statusCode;
    final body = utf8.decode(r.bodyBytes);
    dynamic decoded;
    try {
      decoded = body.isEmpty ? null : jsonDecode(body);
    } catch (_) {
      decoded = null;
    }
    if (status >= 400) {
      String msg = 'Ошибка $status';
      if (decoded is Map && decoded['detail'] != null) {
        msg = decoded['detail'].toString();
      } else if (body.isNotEmpty) {
        msg = body;
      }
      throw ApiException(msg, statusCode: status);
    }
    return decoded;
  }

  Future<dynamic> _get(String path, [Map<String, dynamic>? query]) =>
      _handle(http.get(_uri(path, query), headers: _headers()));

  Future<dynamic> _post(String path, [Object? body]) => _handle(
        http.post(_uri(path), headers: _headers(), body: jsonEncode(body ?? {})),
      );

  Future<dynamic> _put(String path, [Object? body]) => _handle(
        http.put(_uri(path), headers: _headers(), body: jsonEncode(body ?? {})),
      );

  Future<dynamic> _patch(String path, [Object? body]) => _handle(
        http.patch(_uri(path), headers: _headers(), body: jsonEncode(body ?? {})),
      );

  Future<dynamic> _delete(String path) =>
      _handle(http.delete(_uri(path), headers: _headers()));

  // ---------------- AUTH ----------------
  Future<LoginResult> login(String username, String password) async {
    final data = await _post('/auth/login', {
      'username': username,
      'password': password,
      'client_id': clientId,
    });
    final r = LoginResult.fromJson(Map<String, dynamic>.from(data as Map));
    token = r.token;
    return r;
  }

  Future<void> logout() async {
    try {
      await _post('/auth/logout');
    } catch (_) {}
    token = null;
  }

  /// POST /auth/heartbeat — обновляет last_seen сессии. Используется
  /// админом, чтобы видеть реально-онлайн терминалы.
  Future<void> heartbeat() async {
    await _post('/auth/heartbeat');
  }

  Future<UserInfo> me() async {
    final data = await _get('/auth/me');
    return UserInfo.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<List<Map<String, dynamic>>> activeSessions() async {
    final data = await _get('/auth/active-sessions');
    final list = ((data as Map)['sessions'] as List?) ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> changePassword(String oldPassword, String newPassword) async {
    await _post('/auth/change-password',
        {'old_password': oldPassword, 'new_password': newPassword});
  }

  Future<List<Map<String, dynamic>>> onlineClients() async {
    final r = await _handle(
      http.get(Uri.parse('$baseUrl/online-clients'), headers: _headers()),
    );
    final list = ((r as Map)['clients'] as List?) ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  // ---------------- CATEGORIES ----------------
  Future<List<Category>> getCategories() async {
    final data = await _get('/categories/');
    final list = ((data as Map)['categories'] as List?) ?? [];
    return list
        .map((e) => Category.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> seedDefaultCategories() async {
    await _post('/categories/seed-defaults');
  }

  // ---------------- MENU ----------------
  Future<List<MenuItem>> getMenu(
      {String? category, bool availableOnly = false}) async {
    final data = await _get('/menu/', {
      if (category != null && category.isNotEmpty) 'category': category,
      if (availableOnly) 'available_only': 'true',
    });
    final list = ((data as Map)['items'] as List?) ?? [];
    return list
        .map((e) => MenuItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<MenuItem> createMenuItem(Map<String, dynamic> data) async {
    final r = await _post('/menu/', data);
    return MenuItem.fromJson(Map<String, dynamic>.from(r as Map));
  }

  Future<MenuItem> updateMenuItem(int id, Map<String, dynamic> data) async {
    final r = await _put('/menu/$id', data);
    return MenuItem.fromJson(Map<String, dynamic>.from(r as Map));
  }

  Future<void> toggleMenuItem(int id) async => _patch('/menu/$id/toggle');
  Future<void> deleteMenuItem(int id) async => _delete('/menu/$id');

  // ---------------- TABLES ----------------
  Future<List<TableInfo>> getTables() async {
    final data = await _get('/tables/');
    final list = ((data as Map)['tables'] as List?) ?? [];
    return list
        .map((e) => TableInfo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> reserveTable(int id, String name) async =>
      _patch('/tables/$id/reserve', {'reserved_for': name});

  Future<void> freeTable(int id) async => _patch('/tables/$id/free');

  // ---------------- HALLS ----------------
  Future<List<HallInfo>> getHalls() async {
    final data = await _get('/halls/');
    final list = ((data as Map)['halls'] as List?) ?? [];
    return list
        .map((e) => HallInfo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  // ---------------- ORDERS ----------------
  Future<List<OrderInfo>> getActiveOrders() async {
    final data = await _get('/orders/active');
    final list = ((data as Map)['orders'] as List?) ?? [];
    return list
        .map((e) => OrderInfo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<OrderInfo>> getOrders({
    String? status,
    String? dateFrom,
    String? dateTo,
  }) async {
    final data = await _get('/orders/', {
      if (status != null) 'status': status,
      if (dateFrom != null) 'date_from': dateFrom,
      if (dateTo != null) 'date_to': dateTo,
    });
    final list = ((data as Map)['orders'] as List?) ?? [];
    return list
        .map((e) => OrderInfo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<OrderInfo> getOrder(int id) async {
    final r = await _get('/orders/$id');
    return OrderInfo.fromJson(Map<String, dynamic>.from(r as Map));
  }

  Future<OrderInfo> createOrder({
    int? tableId,
    int? waiterId,
    required String orderType,
    required List<Map<String, dynamic>> items,
    String? clientName,
    String? clientPhone,
    String? comment,
    List<int>? promotionIds,
    bool isBirthday = false,
  }) async {
    final payload = <String, dynamic>{
      'table_id': tableId,
      'waiter_id': waiterId,
      'order_type': orderType,
      'items': items,
      'client_name': clientName,
      'client_phone': clientPhone,
      'comment': comment,
      'terminal_id': clientId,
      'is_birthday': isBirthday,
      if (promotionIds != null) 'promotion_ids': promotionIds,
    };
    final r = await _post('/orders/', payload);
    return OrderInfo.fromJson(Map<String, dynamic>.from(r as Map));
  }

  Future<void> updateOrderStatus(int id, String status) async =>
      _patch('/orders/$id/status', {'status': status});

  Future<void> payOrder(
    int id,
    String paymentMethod, {
    String? clientName,
    String? clientPhone,
    double? discountAmount,
    double? discountPercent,
    String? comment,
  }) async =>
      _post('/orders/$id/pay', {
        'payment_method': paymentMethod,
        if (clientName != null) 'client_name': clientName,
        if (clientPhone != null) 'client_phone': clientPhone,
        if (discountAmount != null) 'discount_amount': discountAmount,
        if (discountPercent != null) 'discount_percent': discountPercent,
        if (comment != null) 'comment': comment,
      });

  Future<void> updateOrderItems(int id, List<Map<String, dynamic>> items) async =>
      _put('/orders/$id/items', items);

  Future<void> cancelOrder(int id) async => _delete('/orders/$id');

  Future<void> changeOrderTable(int id, int? tableId) async =>
      _patch('/orders/$id/table', {'table_id': tableId});

  // ---------------- STAFF / HR ----------------
  Future<List<Employee>> getEmployees() async {
    final data = await _get('/hr/employees');
    final list = data is List
        ? data
        : ((data as Map?)?['employees'] as List? ?? []);
    return list
        .map((e) => Employee.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<Employee> getEmployee(int id) async {
    final r = await _get('/hr/employees/$id');
    return Employee.fromJson(Map<String, dynamic>.from(r as Map));
  }

  Future<Employee> createEmployee(Map<String, dynamic> data) async {
    final r = await _post('/hr/employees', data);
    return Employee.fromJson(Map<String, dynamic>.from(r as Map));
  }

  Future<Employee> updateEmployee(int id, Map<String, dynamic> data) async {
    final r = await _put('/hr/employees/$id', data);
    return Employee.fromJson(Map<String, dynamic>.from(r as Map));
  }

  Future<void> deleteEmployee(int id) async => _delete('/hr/employees/$id');

  Future<List<Position>> getPositions() async {
    final data = await _get('/hr/positions');
    final list = data is List ? data : [];
    return list
        .map((e) => Position.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<Position> createPosition(String name) async {
    final r = await _post('/hr/positions', {'name': name});
    return Position.fromJson(Map<String, dynamic>.from(r as Map));
  }

  // ---------------- DEBTS ----------------
  Future<List<DebtInfo>> getClientDebts() async {
    final data = await _get('/debts/clients');
    final list = ((data as Map)['debts'] as List?) ?? [];
    return list
        .map((e) => DebtInfo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<Map<String, dynamic>> payClientDebt(int id, double amount,
      {String method = 'cash'}) async {
    final r = await _handle(
      http.post(
        Uri.parse('$baseUrl/debts/clients/$id/pay')
            .replace(queryParameters: {
          'amount': amount.toString(),
          'method': method,
        }),
        headers: _headers(),
      ),
    );
    return Map<String, dynamic>.from(r as Map);
  }

  // ---------------- CASHBOX / REPORT ----------------
  Future<CashboxStatus> cashboxStatus() async {
    final r = await _get('/report/cashbox/status');
    return CashboxStatus.fromJson(Map<String, dynamic>.from(r as Map));
  }

  Future<void> cashboxOpen(double openingCash, {String? note}) async =>
      _post('/report/cashbox/open',
          {'opening_cash': openingCash, 'note': note});

  Future<void> cashboxClose(double closingCash, {String? note}) async =>
      _post('/report/cashbox/close',
          {'closing_cash': closingCash, 'note': note});

  Future<Map<String, dynamic>> getDayReport({String? date}) async {
    final r = await _get('/report/day', {if (date != null) 'report_date': date});
    return Map<String, dynamic>.from(r as Map);
  }

  Future<Map<String, dynamic>> getDashboard() async {
    final r = await _get('/report/dashboard');
    return Map<String, dynamic>.from(r as Map);
  }

  // ---------------- STOCK ----------------
  Future<List<StockItemInfo>> getStock() async {
    final data = await _get('/stock/');
    final list = ((data as Map)['items'] as List?) ?? [];
    return list
        .map((e) =>
            StockItemInfo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<StockItemInfo> createStockItem(Map<String, dynamic> data) async {
    final r = await _post('/stock/', data);
    return StockItemInfo.fromJson(Map<String, dynamic>.from(r as Map));
  }

  Future<void> deleteStockItem(int id) async => _delete('/stock/$id');

  // ---------------- EXPENSES ----------------
  Future<List<ExpenseInfo>> getExpenses() async {
    final data = await _get('/expenses/');
    final list = data is List
        ? data
        : ((data as Map?)?['expenses'] as List? ?? []);
    return list
        .map((e) => ExpenseInfo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<ExpenseInfo> createExpense(Map<String, dynamic> data) async {
    final r = await _post('/expenses/', data);
    return ExpenseInfo.fromJson(Map<String, dynamic>.from(r as Map));
  }

  Future<void> deleteExpense(int id) async => _delete('/expenses/$id');

  // ---------------- PROMOTIONS ----------------
  Future<List<PromotionInfo>> getActivePromotions() async {
    final data = await _get('/promotions/active-today');
    final list = data is List
        ? data
        : ((data as Map?)?['promotions'] as List? ?? []);
    return list
        .map((e) =>
            PromotionInfo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<Map<String, dynamic>> calculatePromotions(
      Map<String, dynamic> payload) async {
    final r = await _post('/promotions/calculate', payload);
    return Map<String, dynamic>.from(r as Map);
  }

  // ---------------- FINANCE / REPORTS ----------------
  Future<Map<String, dynamic>> getPnl(
      {String? dateFrom, String? dateTo}) async {
    final r = await _get('/finance/pnl', {
      if (dateFrom != null) 'date_from': dateFrom,
      if (dateTo != null) 'date_to': dateTo,
    });
    return Map<String, dynamic>.from(r as Map);
  }
}
