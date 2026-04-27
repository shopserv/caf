/// Акция / скидка (`GET /api/promotions/`).
class Promotion {
  const Promotion({
    required this.id,
    required this.name,
    required this.promoType,
    required this.percent,
    required this.applyTo,
    required this.minAmount,
    required this.birthday,
    required this.orderFor,
    required this.isActive,
    required this.buyQty,
    this.typeName,
    this.days,
    this.daysNames = const [],
    this.dateFrom,
    this.dateTo,
    this.categoryKey,
    this.menuItemId,
    this.menuItemName,
    this.giftItemId,
    this.giftName,
  });

  final int id;
  final String name;
  final String promoType; // discount / amount_discount / buy_n_get
  final String? typeName;
  final double percent;
  final String? days; // CSV "0,1,2,3,4,5,6"
  final List<String> daysNames;
  final String? dateFrom;
  final String? dateTo;
  final String applyTo; // all / category / item
  final String? categoryKey;
  final int? menuItemId;
  final String? menuItemName;
  final double minAmount;
  final bool birthday;
  final String orderFor; // both / dine / takeaway
  final int buyQty;
  final int? giftItemId;
  final String? giftName;
  final bool isActive;

  factory Promotion.fromJson(Map<String, dynamic> j) => Promotion(
        id: j['id'] as int? ?? 0,
        name: j['name'] as String? ?? '',
        promoType: j['promo_type'] as String? ?? 'discount',
        typeName: j['type_name'] as String?,
        percent: (j['percent'] as num?)?.toDouble() ?? 0,
        days: j['days'] as String?,
        daysNames: ((j['days_names'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        dateFrom: j['date_from'] as String?,
        dateTo: j['date_to'] as String?,
        applyTo: j['apply_to'] as String? ?? 'all',
        categoryKey: j['category_key'] as String?,
        menuItemId: j['menu_item_id'] as int?,
        menuItemName: j['menu_item_name'] as String?,
        minAmount: (j['min_amount'] as num?)?.toDouble() ?? 0,
        birthday: j['birthday'] as bool? ?? false,
        orderFor: j['order_for'] as String? ?? 'both',
        buyQty: j['buy_qty'] as int? ?? 0,
        giftItemId: j['gift_item_id'] as int?,
        giftName: j['gift_name'] as String?,
        isActive: j['is_active'] as bool? ?? true,
      );
}
