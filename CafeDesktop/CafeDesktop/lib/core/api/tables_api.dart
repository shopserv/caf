import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

class TablesApi {
  TablesApi(this._api);
  final ApiClient _api;

  Future<List<TableInfo>> list() async {
    final res = await _api.dio.get('/tables/');
    final list = (res.data['tables'] as List?) ?? const [];
    return list
        .map((e) => TableInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> reserve(
    int id, {
    required String name,
    String? phone,
    String? at,
  }) async {
    await _api.dio.patch('/tables/$id/reserve', data: {
      'reserved_for': name,
      if (phone != null && phone.isNotEmpty) 'reserved_phone': phone,
      if (at != null && at.isNotEmpty) 'reserved_at': at,
    });
  }

  Future<void> free(int id) async {
    await _api.dio.patch('/tables/$id/free');
  }

  Future<void> create({
    required int number,
    String? name,
    int capacity = 4,
  }) async {
    await _api.dio.post('/tables/', data: {
      'number': number,
      if (name != null) 'name': name,
      'capacity': capacity,
    });
  }

  Future<void> delete(int id) async => _api.dio.delete('/tables/$id');
}

final tablesApiProvider = Provider<TablesApi>(
  (ref) => TablesApi(ref.watch(apiClientProvider)),
);
