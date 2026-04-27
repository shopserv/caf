import 'money.dart';

enum OrderStatus {
  newOrder('new'),
  cooking('cooking'),
  ready('ready'),
  paid('paid'),
  debt('debt'),
  free('free'),
  cancelled('cancelled');

  const OrderStatus(this.api);
  final String api;

  static OrderStatus parse(String? raw) {
    for (final s in OrderStatus.values) {
      if (s.api == raw) return s;
    }
    return OrderStatus.newOrder;
  }

  bool get isActive =>
      this == OrderStatus.newOrder ||
      this == OrderStatus.cooking ||
      this == OrderStatus.ready;
  bool get isClosed =>
      this == OrderStatus.paid ||
      this == OrderStatus.debt ||
      this == OrderStatus.free;
}

enum OrderType {
  dine('dine'),
  takeaway('takeaway');

  const OrderType(this.api);
  final String api;

  static OrderType parse(String? raw) =>
      OrderType.values.firstWhere((e) => e.api == raw, orElse: () => OrderType.dine);
}

enum PaymentMethod {
  cash('cash'),
  card('card'),
  transfer('transfer'),
  debt('debt'),
  split('split'),
  free('free');

  const PaymentMethod(this.api);
  final String api;

  static PaymentMethod? parse(String? raw) {
    if (raw == null) return null;
    for (final m in PaymentMethod.values) {
      if (m.api == raw) return m;
    }
    return null;
  }
}

class OrderTableRef {
  const OrderTableRef({
    required this.id,
    required this.number,
    this.hallName,
    this.zoneType,
  });

  final int id;
  final int number;
  final String? hallName;
  /// `hall` / `terrace` / `cabin`. Для кабинок [displayLabel] возвращает
  /// просто имя кабинки (например, «Кабинка 2»), без «Стол №N».
  final String? zoneType;

  bool get isCabin => (zoneType ?? '').toLowerCase() == 'cabin';

  /// Подпись для карточки заказа / списка / чека.
  /// — Для кабинки: имя кабинки целиком («Кабинка 2»). Если у кабинки
  ///   несколько столов, добавляется номер: «Кабинка 2 · стол 1».
  /// — Для зала / террасы: «Стол №N» (имя зала отображается отдельно).
  String get displayLabel {
    if (isCabin) {
      final h = (hallName ?? '').trim();
      if (h.isEmpty) return 'Кабинка';
      // Эвристика: в кабинке обычно один стол, нумерация не нужна.
      // Если же столов несколько, лучше явно указать номер, чтобы
      // официант не путал.
      return h;
    }
    return 'Стол №$number';
  }

  factory OrderTableRef.fromJson(Map<String, dynamic> j) => OrderTableRef(
        id: j['id'] as int,
        number: j['number'] as int? ?? 0,
        hallName: j['hall_name'] as String?,
        zoneType: j['zone_type'] as String?,
      );
}

class OrderWaiterRef {
  const OrderWaiterRef({
    required this.id,
    required this.fullName,
    this.avatarColor,
  });

  final int id;
  final String fullName;
  final String? avatarColor;

  factory OrderWaiterRef.fromJson(Map<String, dynamic> j) => OrderWaiterRef(
        id: j['id'] as int,
        fullName: j['full_name'] as String? ?? '',
        avatarColor: j['avatar_color'] as String?,
      );
}

class OrderItemDTO {
  const OrderItemDTO({
    required this.id,
    required this.menuItemId,
    required this.name,
    required this.quantity,
    required this.price,
    this.category = '',
    this.comment,
    this.isCancelled = false,
  });

  final int id;
  final int menuItemId;
  final String name;
  final String category;
  final double quantity;
  final Money price;
  final String? comment;
  final bool isCancelled;

  Money get subtotal => price * quantity;

  factory OrderItemDTO.fromJson(Map<String, dynamic> j) => OrderItemDTO(
        id: j['id'] as int,
        menuItemId: j['menu_item_id'] as int? ?? 0,
        name: j['name'] as String? ?? '',
        category: j['category'] as String? ?? '',
        quantity: (j['quantity'] as num?)?.toDouble() ?? 1.0,
        price: (j['price'] as num?)?.toDouble() ?? 0,
        comment: j['comment'] as String?,
        isCancelled: j['is_cancelled'] as bool? ?? false,
      );
}

class OrderDTO {
  const OrderDTO({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.type,
    required this.totalAmount,
    required this.discountAmount,
    required this.createdAt,
    this.table,
    this.waiter,
    this.paymentMethod,
    this.clientName,
    this.comment,
    this.closedAt,
    this.terminalId,
    this.items = const [],
    this.appliedPromotionIds = const [],
  });

  final int id;
  final int orderNumber;
  final OrderStatus status;
  final OrderType type;
  final Money totalAmount;
  final Money discountAmount;
  final DateTime createdAt;

  final OrderTableRef? table;
  final OrderWaiterRef? waiter;
  final PaymentMethod? paymentMethod;
  final String? clientName;
  final String? comment;
  final DateTime? closedAt;
  final String? terminalId;
  final List<OrderItemDTO> items;
  final List<int> appliedPromotionIds;

  Money get finalAmount => totalAmount - discountAmount;

  factory OrderDTO.fromJson(Map<String, dynamic> j) => OrderDTO(
        id: j['id'] as int,
        orderNumber: j['order_number'] as int? ?? 0,
        status: OrderStatus.parse(j['status'] as String?),
        type: OrderType.parse(j['order_type'] as String?),
        totalAmount: (j['total_amount'] as num?)?.toDouble() ?? 0,
        discountAmount: (j['discount_amount'] as num?)?.toDouble() ?? 0,
        createdAt: DateTime.tryParse(j['created_at'] as String? ?? '') ??
            DateTime.now(),
        table: j['table'] is Map<String, dynamic>
            ? OrderTableRef.fromJson(j['table'] as Map<String, dynamic>)
            : null,
        waiter: j['waiter'] is Map<String, dynamic>
            ? OrderWaiterRef.fromJson(j['waiter'] as Map<String, dynamic>)
            : null,
        paymentMethod: PaymentMethod.parse(j['payment_method'] as String?),
        clientName: j['client_name'] as String?,
        comment: j['comment'] as String?,
        closedAt: (j['closed_at'] as String?) != null
            ? DateTime.tryParse(j['closed_at'] as String)
            : null,
        terminalId: j['terminal_id'] as String?,
        items: ((j['items'] as List?) ?? const [])
            .map((e) => OrderItemDTO.fromJson(e as Map<String, dynamic>))
            .toList(),
        appliedPromotionIds: ((j['applied_promotion_ids'] as List?) ?? const [])
            .whereType<int>()
            .toList(),
      );
}
