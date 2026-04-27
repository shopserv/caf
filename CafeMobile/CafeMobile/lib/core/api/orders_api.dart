import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/order.dart';

class OrdersApi {
  OrdersApi(this._api);
  final ApiClient _api;

  Future<List<OrderDTO>> list({
    OrderStatus? status,
    int? waiterId,
    String? dateFrom,
    String? dateTo,
  }) async {
    final res = await _api.dio.get('/orders/', queryParameters: {
      if (status != null) 'status': status.api,
      if (waiterId != null) 'waiter_id': waiterId,
      if (dateFrom != null) 'date_from': dateFrom,
      if (dateTo != null) 'date_to': dateTo,
    });
    final raw = res.data;
    final list = (raw is Map && raw['orders'] is List)
        ? (raw['orders'] as List)
        : (raw is List ? raw : const []);
    return list
        .map((e) => OrderDTO.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<OrderDTO>> active({int? waiterId}) async {
    final res = await _api.dio.get('/orders/active', queryParameters: {
      if (waiterId != null) 'waiter_id': waiterId,
    });
    final raw = res.data;
    final list = (raw is Map && raw['orders'] is List)
        ? (raw['orders'] as List)
        : (raw is List ? raw : const []);
    return list
        .map((e) => OrderDTO.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<OrderDTO> byId(int id) async {
    final res = await _api.dio.get('/orders/$id');
    return OrderDTO.fromJson(res.data as Map<String, dynamic>);
  }

  /// Создание заказа. Список items: `{menu_item_id, quantity, price, comment?}`.
  Future<OrderDTO> create({
    int? tableId,
    int? waiterId,
    required OrderType orderType,
    required List<Map<String, dynamic>> items,
    String? clientName,
    String? comment,
    bool isBirthday = false,
    String? terminalId,
  }) async {
    final res = await _api.dio.post('/orders/', data: {
      if (tableId != null) 'table_id': tableId,
      if (waiterId != null) 'waiter_id': waiterId,
      'order_type': orderType.api,
      'items': items,
      if (clientName != null) 'client_name': clientName,
      if (comment != null) 'comment': comment,
      'is_birthday': isBirthday,
      if (terminalId != null) 'terminal_id': terminalId,
    });
    return OrderDTO.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<void> updateItems(int id, List<Map<String, dynamic>> items) async {
    await _api.dio.put('/orders/$id/items', data: items);
  }

  /// Отмена позиции — официант имеет доступ (orders_edit/orders_create).
  Future<void> cancelItem(
    int orderId,
    int itemId, {
    required String action, // 'return' | 'spoilage'
    String? note,
  }) async {
    await _api.dio.post('/orders/$orderId/items/$itemId/cancel', data: {
      'action': action,
      if (note != null) 'reason_note': note,
    });
  }

  // ───── Только для менеджера/админа ─────

  Future<void> pay({
    required int id,
    required PaymentMethod method,
    String? clientName,
    String? clientPhone,
    String? comment,
  }) async {
    await _api.dio.post('/orders/$id/pay', data: {
      'payment_method': method.api,
      if (clientName != null) 'client_name': clientName,
      if (clientPhone != null) 'client_phone': clientPhone,
      if (comment != null) 'comment': comment,
    });
  }

  Future<void> cancelOrder(int id, {String? reason}) async {
    await _api.dio.delete('/orders/$id', queryParameters: {
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
  }

  Future<void> changeTable(int id, {int? tableId, OrderType? type}) async {
    await _api.dio.patch('/orders/$id/table', data: {
      if (tableId != null) 'table_id': tableId,
      if (type != null) 'order_type': type.api,
    });
  }
}

final ordersApiProvider =
    Provider<OrdersApi>((ref) => OrdersApi(ref.watch(apiClientProvider)));

final activeOrdersProvider =
    FutureProvider.autoDispose<List<OrderDTO>>((ref) {
  return ref.watch(ordersApiProvider).active();
});

final allOrdersProvider = FutureProvider.autoDispose<List<OrderDTO>>((ref) {
  return ref.watch(ordersApiProvider).list();
});
