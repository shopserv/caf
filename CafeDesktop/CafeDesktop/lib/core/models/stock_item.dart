import 'money.dart';

/// Позиция склада (server: `GET /api/stock/` → items[]).
class StockItem {
  const StockItem({
    required this.id,
    required this.name,
    required this.unit,
    required this.quantity,
    required this.minQuantity,
    required this.pricePerKg,
  });

  final int id;
  final String name;
  final String unit;
  final double quantity;
  final double minQuantity;
  final Money pricePerKg;

  bool get isLow => quantity <= minQuantity;

  factory StockItem.fromJson(Map<String, dynamic> json) => StockItem(
        id: json['id'] as int,
        name: json['name'] as String? ?? '',
        unit: json['unit'] as String? ?? 'г',
        quantity: (json['quantity'] as num?)?.toDouble() ?? 0,
        minQuantity: (json['min_quantity'] as num?)?.toDouble() ?? 0,
        pricePerKg: (json['price_per_kg'] as num?)?.toDouble() ?? 0,
      );
}
