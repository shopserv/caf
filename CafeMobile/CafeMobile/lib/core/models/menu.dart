/// Блюдо в меню (server: `GET /api/menu/`).
class MenuItem {
  const MenuItem({
    required this.id,
    required this.nameRu,
    this.nameTk,
    required this.category,
    required this.price,
    required this.emoji,
    required this.isAvailable,
    this.imageUrl,
    this.sortOrder = 0,
    this.composition,
    this.descriptionRu,
  });

  final int id;
  final String nameRu;
  final String? nameTk;
  final String category;
  final double price;
  final String emoji;
  final bool isAvailable;
  final String? imageUrl;
  final int sortOrder;
  final String? composition;
  final String? descriptionRu;

  factory MenuItem.fromJson(Map<String, dynamic> j) => MenuItem(
        id: j['id'] as int,
        nameRu: j['name_ru'] as String? ?? j['name'] as String? ?? '',
        nameTk: j['name_tk'] as String?,
        descriptionRu: j['description_ru'] as String?,
        category: j['category'] as String? ?? '',
        price: (j['price'] as num?)?.toDouble() ?? 0,
        emoji: j['emoji'] as String? ?? '🍽️',
        isAvailable: j['is_available'] as bool? ?? true,
        imageUrl: j['image_url'] as String?,
        sortOrder: j['sort_order'] as int? ?? 0,
        composition: j['composition'] as String?,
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

  factory MenuCategory.fromJson(Map<String, dynamic> j) => MenuCategory(
        id: j['id'] as int? ?? 0,
        key: j['key'] as String? ?? '',
        name: j['name'] as String? ?? '',
        emoji: j['emoji'] as String? ?? '🍽️',
        sortOrder: j['sort_order'] as int? ?? 0,
      );
}

/// Состав блюда (server: `GET /api/menu/{id}/composition`).
class MenuItemComposition {
  const MenuItemComposition({
    required this.source,
    required this.ingredients,
    required this.text,
  });

  final String source; // 'recipe' | 'manual' | 'empty'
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
