import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/menu.dart';

class MenuApi {
  MenuApi(this._api);
  final ApiClient _api;

  Future<List<MenuItem>> list({String? category, bool onlyAvailable = true}) async {
    final res = await _api.dio.get('/menu/', queryParameters: {
      if (category != null) 'category': category,
      'only_available': onlyAvailable,
    });
    final raw = res.data;
    final list = (raw is Map && raw['items'] is List)
        ? (raw['items'] as List)
        : (raw is List ? raw : const []);
    return list
        .map((e) => MenuItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<MenuItemComposition> composition(int id) async {
    final res = await _api.dio.get('/menu/$id/composition');
    return MenuItemComposition.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<MenuCategory>> categories() async {
    final res = await _api.dio.get('/categories/');
    final raw = res.data;
    final list = (raw is Map && raw['categories'] is List)
        ? (raw['categories'] as List)
        : (raw is List ? raw : const []);
    return list
        .map((e) => MenuCategory.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

final menuApiProvider =
    Provider<MenuApi>((ref) => MenuApi(ref.watch(apiClientProvider)));

final menuItemsProvider = FutureProvider.autoDispose<List<MenuItem>>((ref) {
  return ref.watch(menuApiProvider).list();
});

final menuCategoriesProvider =
    FutureProvider.autoDispose<List<MenuCategory>>((ref) {
  return ref.watch(menuApiProvider).categories();
});
