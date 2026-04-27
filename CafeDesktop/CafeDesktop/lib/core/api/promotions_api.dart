import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

class PromotionsApi {
  PromotionsApi(this._api);
  final ApiClient _api;

  Future<List<Promotion>> list() async {
    final res = await _api.dio.get('/promotions/');
    return ((res.data['promotions'] as List?) ?? const [])
        .map((e) => Promotion.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Promotion> create(Map<String, dynamic> data) async {
    final res = await _api.dio.post('/promotions/', data: data);
    return Promotion.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<Promotion> update(int id, Map<String, dynamic> data) async {
    final res = await _api.dio.put('/promotions/$id', data: data);
    return Promotion.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<void> delete(int id) async => _api.dio.delete('/promotions/$id');
}

final promotionsApiProvider = Provider<PromotionsApi>(
  (ref) => PromotionsApi(ref.watch(apiClientProvider)),
);
