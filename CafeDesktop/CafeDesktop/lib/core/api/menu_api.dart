import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

class MenuApi {
  MenuApi(this._api);
  final ApiClient _api;

  Future<List<MenuItem>> list({String? category, bool availableOnly = false}) async {
    final res = await _api.dio.get('/menu/', queryParameters: {
      if (category != null) 'category': category,
      if (availableOnly) 'available_only': true,
    });
    return ((res.data['items'] as List?) ?? const [])
        .map((e) => MenuItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<MenuItem> create({
    required String nameRu,
    required String category,
    required double price,
    String? nameTk,
    String? descriptionRu,
    String emoji = '🍽️',
    int sortOrder = 0,
    String? composition,
  }) async {
    final res = await _api.dio.post('/menu/', data: {
      'name_ru': nameRu,
      'name_tk': nameTk,
      'description_ru': descriptionRu,
      'category': category,
      'price': price,
      'emoji': emoji,
      'sort_order': sortOrder,
      if (composition != null) 'composition': composition,
    });
    return MenuItem.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<MenuItem> update(int id, {
    required String nameRu,
    required String category,
    required double price,
    String? nameTk,
    String? descriptionRu,
    String emoji = '🍽️',
    int sortOrder = 0,
    String? composition,
  }) async {
    final res = await _api.dio.put('/menu/$id', data: {
      'name_ru': nameRu,
      'name_tk': nameTk,
      'description_ru': descriptionRu,
      'category': category,
      'price': price,
      'emoji': emoji,
      'sort_order': sortOrder,
      if (composition != null) 'composition': composition,
    });
    return MenuItem.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  /// Получить состав блюда — приоритет: калькуляция → ручной текст.
  Future<MenuItemComposition> getComposition(int id) async {
    final res = await _api.dio.get('/menu/$id/composition');
    return MenuItemComposition.fromJson(
        Map<String, dynamic>.from(res.data as Map));
  }

  /// Сохранить ручной состав блюда (только если нет калькуляции).
  Future<void> setComposition(int id, String composition) async {
    await _api.dio
        .put('/menu/$id/composition', data: {'composition': composition});
  }

  Future<bool> toggle(int id) async {
    final res = await _api.dio.patch('/menu/$id/toggle');
    return (res.data['is_available'] as bool?) ?? false;
  }

  Future<void> delete(int id) async => _api.dio.delete('/menu/$id');

  Future<String> uploadImage(int id, String filePath) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath),
    });
    final res = await _api.dio.post('/menu/$id/upload-image', data: form);
    return (res.data['image_url'] as String?) ?? '';
  }
}

class CategoriesApi {
  CategoriesApi(this._api);
  final ApiClient _api;

  Future<List<MenuCategory>> list() async {
    final res = await _api.dio.get('/categories/');
    return ((res.data['categories'] as List?) ?? const [])
        .map((e) => MenuCategory.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> create(
      {required String key,
      required String name,
      String emoji = '🍽️',
      int sortOrder = 0}) async {
    await _api.dio.post('/categories/', data: {
      'key': key,
      'name': name,
      'emoji': emoji,
      'sort_order': sortOrder,
    });
  }

  Future<void> update(int id,
      {String? name, String? emoji, int? sortOrder}) async {
    await _api.dio.put('/categories/$id', data: {
      if (name != null) 'name': name,
      if (emoji != null) 'emoji': emoji,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  Future<void> delete(int id) async => _api.dio.delete('/categories/$id');

  Future<int> seedDefaults() async {
    final res = await _api.dio.post('/categories/seed-defaults');
    return (res.data['created'] as int?) ?? 0;
  }
}

class CalcApi {
  CalcApi(this._api);
  final ApiClient _api;

  /// Возвращает null если у блюда нет рецепта.
  Future<Recipe?> getRecipe(int menuItemId) async {
    final res = await _api.dio.get('/calc/menu/$menuItemId/recipe');
    final r = (res.data['recipe'] as Map?);
    if (r == null) return null;
    return Recipe.fromJson(Map<String, dynamic>.from(r));
  }

  Future<void> saveRecipe(
    int menuItemId, {
    required double markupPct,
    required List<Map<String, dynamic>> ingredients,
  }) async {
    await _api.dio.post('/calc/menu/$menuItemId/recipe', data: {
      'markup_pct': markupPct,
      'ingredients': ingredients,
    });
  }

  Future<void> deleteRecipe(int menuItemId) async =>
      _api.dio.delete('/calc/menu/$menuItemId/recipe');
}

final menuApiProvider = Provider<MenuApi>(
  (ref) => MenuApi(ref.watch(apiClientProvider)),
);

final categoriesApiProvider = Provider<CategoriesApi>(
  (ref) => CategoriesApi(ref.watch(apiClientProvider)),
);

final calcApiProvider = Provider<CalcApi>(
  (ref) => CalcApi(ref.watch(apiClientProvider)),
);
