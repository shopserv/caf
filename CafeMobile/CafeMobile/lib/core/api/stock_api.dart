import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/stock_item.dart';

class StockApi {
  StockApi(this._api);
  final ApiClient _api;

  /// GET /api/stock/ — все позиции склада.
  Future<List<StockItem>> list({String? search}) async {
    final res = await _api.dio.get('/stock/', queryParameters: {
      if (search != null && search.isNotEmpty) 'search': search,
    });
    final raw = res.data;
    final list = raw is List
        ? raw
        : (raw is Map ? (raw['items'] as List? ?? const []) : const []);
    return list
        .map((e) => StockItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// GET /api/stock/low — позиции, у которых остаток <= min_quantity.
  Future<List<StockItem>> low() async {
    final res = await _api.dio.get('/stock/low');
    final raw = res.data;
    final list = raw is List
        ? raw
        : (raw is Map ? (raw['items'] as List? ?? const []) : const []);
    return list
        .map((e) => StockItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

final stockApiProvider =
    Provider<StockApi>((ref) => StockApi(ref.watch(apiClientProvider)));

final stockListProvider =
    FutureProvider.autoDispose<List<StockItem>>((ref) {
  return ref.watch(stockApiProvider).list();
});

final stockLowProvider =
    FutureProvider.autoDispose<List<StockItem>>((ref) {
  return ref.watch(stockApiProvider).low();
});
