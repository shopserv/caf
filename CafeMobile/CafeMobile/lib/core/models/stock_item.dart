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
  final double pricePerKg;

  /// Дефицит: остаток меньше или равен порогу.
  bool get isLow => quantity <= minQuantity && minQuantity > 0;

  /// Заканчивается: остаток больше порога, но в пределах +20%.
  bool get isWarning =>
      !isLow && minQuantity > 0 && quantity <= minQuantity * 1.2;

  factory StockItem.fromJson(Map<String, dynamic> j) => StockItem(
        id: j['id'] as int,
        name: j['name'] as String? ?? '',
        unit: j['unit'] as String? ?? '',
        quantity: (j['quantity'] as num?)?.toDouble() ?? 0,
        minQuantity: (j['min_quantity'] as num?)?.toDouble() ?? 0,
        pricePerKg: (j['price_per_kg'] as num?)?.toDouble() ?? 0,
      );
}
