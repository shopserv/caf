import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

class StockApi {
  StockApi(this._api);
  final ApiClient _api;

  Future<List<StockItem>> list() async {
    final res = await _api.dio.get('/stock/');
    final data = res.data as Map<String, dynamic>;
    return ((data['items'] as List?) ?? const [])
        .map((e) => StockItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<StockItem>> listLow() async {
    final res = await _api.dio.get('/stock/low');
    final data = res.data as Map<String, dynamic>;
    return ((data['items'] as List?) ?? const [])
        .map((e) => StockItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> create({
    required String name,
    String unit = 'г',
    double quantity = 0,
    double minQuantity = 0,
    double pricePerKg = 0,
  }) async {
    await _api.dio.post('/stock/', data: {
      'name': name,
      'unit': unit,
      'quantity': quantity,
      'min_quantity': minQuantity,
      'price_per_kg': pricePerKg,
    });
  }

  Future<void> update(
    int id, {
    String? name,
    String? unit,
    double? quantity,
    double? minQuantity,
    double? pricePerKg,
  }) async {
    final body = <String, dynamic>{
      if (name != null) 'name': name,
      if (unit != null) 'unit': unit,
      if (quantity != null) 'quantity': quantity,
      if (minQuantity != null) 'min_quantity': minQuantity,
      if (pricePerKg != null) 'price_per_kg': pricePerKg,
    };
    await _api.dio.put('/stock/$id', data: body);
  }

  Future<void> delete(int id) async => _api.dio.delete('/stock/$id');

  Future<void> addReceipt({
    required int stockItemId,
    required double quantity,
    double? pricePerUnit,
    String? supplier,
    String? invoiceNumber,
    String? note,
    bool isDebt = false,
  }) async {
    await _api.dio.post('/stock/receipt', data: {
      'stock_item_id': stockItemId,
      'quantity': quantity,
      'price_per_unit': pricePerUnit,
      'supplier': supplier,
      'invoice_number': invoiceNumber,
      'note': note,
      'is_debt': isDebt,
    });
  }

  Future<void> writeOff({
    required int stockItemId,
    required double quantity,
    String? reason,
  }) async {
    await _api.dio.post('/stock/write-off', data: {
      'stock_item_id': stockItemId,
      'quantity': quantity,
      'reason': reason,
    });
  }
}

final stockApiProvider = Provider<StockApi>(
  (ref) => StockApi(ref.watch(apiClientProvider)),
);
