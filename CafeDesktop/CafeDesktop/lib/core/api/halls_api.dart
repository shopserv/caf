import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

class HallsApi {
  HallsApi(this._api);
  final ApiClient _api;

  Future<List<HallInfo>> list() async {
    final res = await _api.dio.get('/halls/');
    final list = (res.data['halls'] as List?) ?? const [];
    return list
        .map((e) => HallInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> create({
    required String name,
    String? description,
    String zoneType = 'hall',
    int tablesCount = 0,
    int tablesCapacity = 4,
    int sortOrder = 0,
  }) async {
    await _api.dio.post('/halls/', data: {
      'name': name,
      if (description != null) 'description': description,
      'zone_type': zoneType,
      'tables_count': tablesCount,
      'tables_capacity': tablesCapacity,
      'sort_order': sortOrder,
    });
  }

  /// Массовое создание кабинок (каждая — отдельный зал
  /// с ``zone_type='cabin'``).
  Future<void> createCabinsBulk({
    String namePrefix = 'Кабинка',
    int count = 1,
    int tablesPerCabin = 1,
    int tablesCapacity = 4,
  }) async {
    await _api.dio.post('/halls/cabins/bulk', data: {
      'name_prefix': namePrefix,
      'count': count,
      'tables_per_cabin': tablesPerCabin,
      'tables_capacity': tablesCapacity,
    });
  }

  Future<void> update(
    int id, {
    String? name,
    String? description,
    String? zoneType,
    int? sortOrder,
  }) async {
    await _api.dio.put('/halls/$id', data: {
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (zoneType != null) 'zone_type': zoneType,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  Future<void> delete(int id) async => _api.dio.delete('/halls/$id');

  Future<void> addTables(int hallId,
      {required int count, int capacity = 4}) async {
    await _api.dio
        .post('/halls/$hallId/add-tables', queryParameters: {
      'count': count,
      'capacity': capacity,
    });
  }
}

final hallsApiProvider = Provider<HallsApi>(
  (ref) => HallsApi(ref.watch(apiClientProvider)),
);
