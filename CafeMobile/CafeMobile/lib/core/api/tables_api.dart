import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/table.dart';

class TablesApi {
  TablesApi(this._api);
  final ApiClient _api;

  Future<List<TableInfo>> list({int? hallId}) async {
    final res = await _api.dio.get('/tables/', queryParameters: {
      if (hallId != null) 'hall_id': hallId,
    });
    final raw = res.data;
    final list = (raw is Map && raw['tables'] is List)
        ? (raw['tables'] as List)
        : (raw is List ? raw : const []);
    return list
        .map((e) => TableInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Hall>> halls() async {
    final res = await _api.dio.get('/halls/');
    final raw = res.data;
    final list = (raw is Map && raw['halls'] is List)
        ? (raw['halls'] as List)
        : (raw is List ? raw : const []);
    return list.map((e) => Hall.fromJson(e as Map<String, dynamic>)).toList();
  }
}

final tablesApiProvider =
    Provider<TablesApi>((ref) => TablesApi(ref.watch(apiClientProvider)));

final tablesProvider = FutureProvider.autoDispose<List<TableInfo>>((ref) {
  return ref.watch(tablesApiProvider).list();
});

final hallsProvider = FutureProvider.autoDispose<List<Hall>>((ref) {
  return ref.watch(tablesApiProvider).halls();
});
