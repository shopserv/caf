import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

class ReceiptsApi {
  ReceiptsApi(this._api);
  final ApiClient _api;

  Future<ReceiptsList> list({
    String? day,
    String? dateFrom,
    String? dateTo,
    int? waiterId,
    int limit = 500,
  }) async {
    final res = await _api.dio.get('/receipts/', queryParameters: {
      if (day != null) 'day': day,
      if (dateFrom != null) 'date_from': dateFrom,
      if (dateTo != null) 'date_to': dateTo,
      if (waiterId != null) 'waiter_id': waiterId,
      'limit': limit,
    });
    return ReceiptsList.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Receipt?> byOrder(int orderId) async {
    try {
      final res = await _api.dio.get('/receipts/by-order/$orderId');
      return Receipt.fromJson(res.data as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<Receipt> byId(int id) async {
    final res = await _api.dio.get('/receipts/$id');
    return Receipt.fromJson(res.data as Map<String, dynamic>);
  }
}

final receiptsApiProvider =
    Provider<ReceiptsApi>((ref) => ReceiptsApi(ref.watch(apiClientProvider)));
