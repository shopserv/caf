import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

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
    final list = (res.data['orders'] as List?) ?? const [];
    return list
        .map((e) => OrderDTO.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<OrderDTO>> active() async {
    final res = await _api.dio.get('/orders/active');
    final list = (res.data['orders'] as List?) ?? const [];
    return list
        .map((e) => OrderDTO.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Создать новый заказ. Возвращает созданный заказ.
  /// `items` — список позиций `{menu_item_id, quantity, price, comment?}`.
  Future<OrderDTO> create({
    int? tableId,
    int? waiterId,
    required OrderType orderType,
    required List<Map<String, dynamic>> items,
    String? clientName,
    String? clientPhone,
    String? comment,
    List<int>? promotionIds,
    bool isBirthday = false,
    String? terminalId,
  }) async {
    final res = await _api.dio.post('/orders/', data: {
      if (tableId != null) 'table_id': tableId,
      if (waiterId != null) 'waiter_id': waiterId,
      'order_type': orderType.api,
      'items': items,
      if (clientName != null) 'client_name': clientName,
      if (clientPhone != null) 'client_phone': clientPhone,
      if (comment != null) 'comment': comment,
      if (promotionIds != null && promotionIds.isNotEmpty)
        'promotion_ids': promotionIds,
      'is_birthday': isBirthday,
      if (terminalId != null) 'terminal_id': terminalId,
    });
    return OrderDTO.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<OrderDTO> byId(int id) async {
    final res = await _api.dio.get('/orders/$id');
    return OrderDTO.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> updateStatus(int id, OrderStatus status) async {
    await _api.dio.patch('/orders/$id/status', data: {'status': status.api});
  }

  Future<void> pay({
    required int id,
    required PaymentMethod method,
    String? clientName,
    String? clientPhone,
    String? comment,
    double? discountAmount,
    double? discountPercent,
  }) async {
    await _api.dio.post('/orders/$id/pay', data: {
      'payment_method': method.api,
      if (clientName != null) 'client_name': clientName,
      if (clientPhone != null) 'client_phone': clientPhone,
      if (comment != null) 'comment': comment,
      if (discountAmount != null) 'discount_amount': discountAmount,
      if (discountPercent != null) 'discount_percent': discountPercent,
    });
  }

  Future<void> cancel(int id) async {
    await _api.dio.delete('/orders/$id');
  }

  Future<void> changeTable(int id, {int? tableId, OrderType? type}) async {
    await _api.dio.patch('/orders/$id/table', data: {
      if (tableId != null) 'table_id': tableId,
      if (type != null) 'order_type': type.api,
    });
  }

  /// Полная замена позиций заказа.
  Future<void> updateItems(
    int id,
    List<Map<String, dynamic>> items,
  ) async {
    await _api.dio.put('/orders/$id/items', data: items);
  }

  /// Отмена одной позиции. `action`: `return` (вернуть ингредиенты на склад)
  /// или `spoilage` (списать в порчу).
  Future<void> cancelItem(
    int orderId,
    int itemId, {
    required String action,
    String? note,
  }) async {
    await _api.dio.post('/orders/$orderId/items/$itemId/cancel', data: {
      'action': action,
      if (note != null) 'reason_note': note,
    });
  }
}

final ordersApiProvider = Provider<OrdersApi>(
  (ref) => OrdersApi(ref.watch(apiClientProvider)),
);
