import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/menu_api.dart';
import '../models/models.dart';

final menuItemsProvider = FutureProvider.autoDispose<List<MenuItem>>((ref) {
  return ref.watch(menuApiProvider).list();
});

final menuCategoriesProvider =
    FutureProvider.autoDispose<List<MenuCategory>>((ref) {
  return ref.watch(categoriesApiProvider).list();
});

final recipeProvider =
    FutureProvider.autoDispose.family<Recipe?, int>((ref, menuItemId) {
  return ref.watch(calcApiProvider).getRecipe(menuItemId);
});
