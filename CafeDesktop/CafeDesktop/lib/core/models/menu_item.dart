import 'money.dart';

/// Блюдо в меню (server: `GET /api/menu/` → items[]).
class MenuItem {
  const MenuItem({
    required this.id,
    required this.nameRu,
    this.nameTk,
    this.descriptionRu,
    required this.category,
    required this.price,
    required this.emoji,
    required this.isAvailable,
    this.imageUrl,
    this.sortOrder = 0,
    this.composition,
  });

  final int id;
  final String nameRu;
  final String? nameTk;
  final String? descriptionRu;
  final String category; // ключ категории (food/drinks/…)
  final Money price;
  final String emoji;
  final bool isAvailable;
  final String? imageUrl;
  final int sortOrder;
  // Состав блюда, заполненный вручную (если калькуляция не ведётся).
  // Может приходить из `GET /api/menu/`. Не используется напрямую в форме
  // заказа — там запрашивается `GET /api/menu/{id}/composition`,
  // которая объединяет данные из калькуляции и этого поля.
  final String? composition;

  String get name => nameRu;

  factory MenuItem.fromJson(Map<String, dynamic> json) => MenuItem(
        id: json['id'] as int,
        nameRu: json['name_ru'] as String? ?? json['name'] as String? ?? '',
        nameTk: json['name_tk'] as String?,
        descriptionRu: json['description_ru'] as String?,
        category: json['category'] as String? ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        emoji: json['emoji'] as String? ?? '🍽️',
        isAvailable: json['is_available'] as bool? ?? true,
        imageUrl: json['image_url'] as String?,
        sortOrder: json['sort_order'] as int? ?? 0,
        composition: json['composition'] as String?,
      );
}

/// Состав блюда (`GET /api/menu/{id}/composition`).
/// `source` = 'recipe' (взят из калькуляции), 'manual' (введён вручную)
/// или 'empty' (нет данных).
class MenuItemComposition {
  const MenuItemComposition({
    required this.source,
    required this.ingredients,
    required this.text,
  });

  final String source;
  final List<String> ingredients;
  final String text;

  bool get isEmpty => ingredients.isEmpty && text.trim().isEmpty;

  factory MenuItemComposition.fromJson(Map<String, dynamic> j) =>
      MenuItemComposition(
        source: j['source'] as String? ?? 'empty',
        ingredients: ((j['ingredients'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        text: j['text'] as String? ?? '',
      );
}

/// Категория меню (server: `GET /api/categories/`).
class MenuCategory {
  const MenuCategory({
    required this.id,
    required this.key,
    required this.name,
    this.emoji = '🍽️',
    this.sortOrder = 0,
  });

  final int id;
  final String key;
  final String name;
  final String emoji;
  final int sortOrder;

  factory MenuCategory.fromJson(Map<String, dynamic> json) => MenuCategory(
        id: json['id'] as int? ?? 0,
        key: json['key'] as String? ?? '',
        name: json['name'] as String? ?? '',
        emoji: json['emoji'] as String? ?? '🍽️',
        sortOrder: json['sort_order'] as int? ?? 0,
      );
}

/// Рецепт блюда (server: `GET /api/calc/menu/{id}/recipe`).
class Recipe {
  const Recipe({
    required this.id,
    required this.markupPct,
    required this.cost,
    required this.ingredients,
  });

  final int id;
  final double markupPct;
  final Money cost;
  final List<RecipeIngredient> ingredients;

  factory Recipe.fromJson(Map<String, dynamic> j) => Recipe(
        id: j['id'] as int? ?? 0,
        markupPct: (j['markup_pct'] as num?)?.toDouble() ?? 0,
        cost: (j['cost'] as num?)?.toDouble() ?? 0,
        ingredients: ((j['ingredients'] as List?) ?? const [])
            .map((e) => RecipeIngredient.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class RecipeIngredient {
  const RecipeIngredient({
    required this.stockItemId,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.pricePerKg,
    required this.cost,
  });

  final int stockItemId;
  final String name;
  final double quantity;
  final String unit;
  final double pricePerKg;
  final double cost;

  factory RecipeIngredient.fromJson(Map<String, dynamic> j) => RecipeIngredient(
        stockItemId: j['stock_item_id'] as int? ?? 0,
        name: j['name'] as String? ?? '',
        quantity: (j['quantity'] as num?)?.toDouble() ?? 0,
        unit: j['unit'] as String? ?? 'г',
        pricePerKg: (j['price_per_kg'] as num?)?.toDouble() ?? 0,
        cost: (j['cost'] as num?)?.toDouble() ?? 0,
      );
}
