// Модели данных, соответствующие серверным схемам CafeOS.
//
// Никаких динамических Map<String, dynamic> в UI — все поля типизированы.

double _d(Object? v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

int _i(Object? v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? 0;
}

String _s(Object? v) => v == null ? '' : v.toString();

DateTime? _dt(Object? v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

class UserInfo {
  final int id;
  final String username;
  final String fullName;
  final String role;
  final int? positionId;
  final String? positionName;
  final List<String> permissions;
  final String? avatarColor;

  UserInfo({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    this.positionId,
    this.positionName,
    this.permissions = const [],
    this.avatarColor,
  });

  factory UserInfo.fromJson(Map<String, dynamic> j) => UserInfo(
        id: _i(j['user_id'] ?? j['id']),
        username: _s(j['username']),
        fullName: _s(j['full_name']),
        role: _s(j['role']),
        positionId: j['position_id'] == null ? null : _i(j['position_id']),
        positionName: j['position_name']?.toString(),
        permissions:
            (j['permissions'] as List?)?.map((e) => e.toString()).toList() ?? [],
        avatarColor: j['avatar_color']?.toString(),
      );

  UserInfo copyWith({List<String>? permissions}) => UserInfo(
        id: id,
        username: username,
        fullName: fullName,
        role: role,
        positionId: positionId,
        positionName: positionName,
        permissions: permissions ?? this.permissions,
        avatarColor: avatarColor,
      );
}

class LoginResult {
  final String token;
  final DateTime expiresAt;
  final UserInfo user;

  LoginResult({required this.token, required this.expiresAt, required this.user});

  factory LoginResult.fromJson(Map<String, dynamic> j) => LoginResult(
        token: _s(j['token']),
        expiresAt: _dt(j['expires_at']) ?? DateTime.now().add(const Duration(hours: 12)),
        user: UserInfo.fromJson(j),
      );
}

class Category {
  final int id;
  final String key;
  final String name;
  final String emoji;
  final int sortOrder;

  Category({
    required this.id,
    required this.key,
    required this.name,
    required this.emoji,
    required this.sortOrder,
  });

  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: _i(j['id']),
        key: _s(j['key']),
        name: _s(j['name']),
        emoji: _s(j['emoji'].toString().isEmpty ? '🍽️' : j['emoji']),
        sortOrder: _i(j['sort_order']),
      );
}

class MenuItem {
  final int id;
  final String nameRu;
  final String? nameTk;
  final String? descriptionRu;
  final String category;
  final double price;
  final String emoji;
  final bool isAvailable;
  final String? imageUrl;
  final int sortOrder;

  MenuItem({
    required this.id,
    required this.nameRu,
    this.nameTk,
    this.descriptionRu,
    required this.category,
    required this.price,
    required this.emoji,
    required this.isAvailable,
    this.imageUrl,
    required this.sortOrder,
  });

  factory MenuItem.fromJson(Map<String, dynamic> j) => MenuItem(
        id: _i(j['id']),
        nameRu: _s(j['name_ru']),
        nameTk: j['name_tk']?.toString(),
        descriptionRu: j['description_ru']?.toString(),
        category: _s(j['category']),
        price: _d(j['price']),
        emoji: _s(j['emoji'].toString().isEmpty ? '🍽️' : j['emoji']),
        isAvailable: j['is_available'] == true || j['is_available'] == 1,
        imageUrl: j['image_url']?.toString(),
        sortOrder: _i(j['sort_order']),
      );
}

class TableInfo {
  final int id;
  final int number;
  final String? name;
  final int capacity;
  final String status;
  final int? hallId;
  final String? hallName;
  // ``hall``/``terrace``/``cabin`` — нужен, чтобы группировать
  // выбор стола: кабинки идут отдельной секцией внизу, а внутри
  // кабинки имя стола заменяется именем кабинки.
  final String? zoneType;
  final String? reservedFor;
  final int? activeOrderId;
  final double? activeOrderTotal;
  final int? activeOrderNumber;

  TableInfo({
    required this.id,
    required this.number,
    this.name,
    required this.capacity,
    required this.status,
    this.hallId,
    this.hallName,
    this.zoneType,
    this.reservedFor,
    this.activeOrderId,
    this.activeOrderTotal,
    this.activeOrderNumber,
  });

  bool get isCabin => (zoneType ?? '').toLowerCase() == 'cabin';

  factory TableInfo.fromJson(Map<String, dynamic> j) => TableInfo(
        id: _i(j['id']),
        number: _i(j['number']),
        name: j['name']?.toString(),
        capacity: _i(j['capacity']),
        status: _s(j['status']),
        hallId: j['hall_id'] == null ? null : _i(j['hall_id']),
        hallName: j['hall_name']?.toString(),
        zoneType: j['zone_type']?.toString(),
        reservedFor: j['reserved_for']?.toString(),
        activeOrderId:
            j['active_order_id'] == null ? null : _i(j['active_order_id']),
        activeOrderTotal: j['active_order_total'] == null
            ? null
            : _d(j['active_order_total']),
        activeOrderNumber: j['active_order_number'] == null
            ? null
            : _i(j['active_order_number']),
      );
}

class HallInfo {
  final int id;
  final String name;
  final String? description;
  final int tableCount;
  HallInfo({
    required this.id,
    required this.name,
    this.description,
    required this.tableCount,
  });
  factory HallInfo.fromJson(Map<String, dynamic> j) => HallInfo(
        id: _i(j['id']),
        name: _s(j['name']),
        description: j['description']?.toString(),
        tableCount: _i(j['table_count'] ?? j['tables_count'] ?? 0),
      );
}

class OrderItemInfo {
  final int id;
  final int menuItemId;
  final String name;
  final String category;
  final int quantity;
  final double price;
  final double subtotal;
  final String? comment;
  final bool isCancelled;

  OrderItemInfo({
    required this.id,
    required this.menuItemId,
    required this.name,
    required this.category,
    required this.quantity,
    required this.price,
    required this.subtotal,
    this.comment,
    required this.isCancelled,
  });

  factory OrderItemInfo.fromJson(Map<String, dynamic> j) => OrderItemInfo(
        id: _i(j['id']),
        menuItemId: _i(j['menu_item_id']),
        name: _s(j['name']),
        category: _s(j['category']),
        quantity: _i(j['quantity']),
        price: _d(j['price']),
        subtotal: _d(j['subtotal']),
        comment: j['comment']?.toString(),
        isCancelled: j['is_cancelled'] == true,
      );
}

class OrderInfo {
  final int id;
  final int orderNumber;
  final int? tableId;
  final int? tableNumber;
  final int? waiterId;
  final String? waiterName;
  final String orderType;
  final String status;
  final String? paymentMethod;
  final String? clientName;
  final double totalAmount;
  final double discountAmount;
  final String? comment;
  final DateTime? createdAt;
  final DateTime? closedAt;
  final String? terminalId;
  final List<OrderItemInfo> items;

  OrderInfo({
    required this.id,
    required this.orderNumber,
    this.tableId,
    this.tableNumber,
    this.waiterId,
    this.waiterName,
    required this.orderType,
    required this.status,
    this.paymentMethod,
    this.clientName,
    required this.totalAmount,
    required this.discountAmount,
    this.comment,
    this.createdAt,
    this.closedAt,
    this.terminalId,
    required this.items,
  });

  double get payable => totalAmount - discountAmount;

  factory OrderInfo.fromJson(Map<String, dynamic> j) {
    final tableRaw = j['table'];
    final waiterRaw = j['waiter'];
    return OrderInfo(
      id: _i(j['id']),
      orderNumber: _i(j['order_number']),
      tableId: tableRaw is Map ? _i(tableRaw['id']) : null,
      tableNumber: tableRaw is Map ? _i(tableRaw['number']) : null,
      waiterId: waiterRaw is Map ? _i(waiterRaw['id']) : null,
      waiterName: waiterRaw is Map ? _s(waiterRaw['full_name']) : null,
      orderType: _s(j['order_type']),
      status: _s(j['status']),
      paymentMethod: j['payment_method']?.toString(),
      clientName: j['client_name']?.toString(),
      totalAmount: _d(j['total_amount']),
      discountAmount: _d(j['discount_amount']),
      comment: j['comment']?.toString(),
      createdAt: _dt(j['created_at']),
      closedAt: _dt(j['closed_at']),
      terminalId: j['terminal_id']?.toString(),
      items: ((j['items'] as List?) ?? [])
          .map((e) => OrderItemInfo.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class Employee {
  final int id;
  final String? username;
  final String fullName;
  final String role;
  final String? phone;
  final String? avatarColor;
  final List<String> permissions;
  final bool isActive;
  final bool hasAccount;
  final int? positionId;
  final String? positionName;

  Employee({
    required this.id,
    this.username,
    required this.fullName,
    required this.role,
    this.phone,
    this.avatarColor,
    this.permissions = const [],
    this.isActive = true,
    this.hasAccount = true,
    this.positionId,
    this.positionName,
  });

  factory Employee.fromJson(Map<String, dynamic> j) => Employee(
        id: _i(j['id']),
        username: j['username']?.toString(),
        fullName: _s(j['full_name']),
        role: _s(j['role']),
        phone: j['phone']?.toString(),
        avatarColor: j['avatar_color']?.toString(),
        permissions:
            (j['permissions'] as List?)?.map((e) => e.toString()).toList() ?? [],
        isActive: j['is_active'] == true || j['is_active'] == 1,
        hasAccount: j['has_account'] == true || j['has_account'] == 1,
        positionId: j['position_id'] == null ? null : _i(j['position_id']),
        positionName: j['position_name']?.toString() ??
            (j['position'] is Map ? _s((j['position'] as Map)['name']) : null),
      );
}

class Position {
  final int id;
  final String name;
  Position({required this.id, required this.name});
  factory Position.fromJson(Map<String, dynamic> j) =>
      Position(id: _i(j['id']), name: _s(j['name']));
}

class DebtInfo {
  final int id;
  final String clientName;
  final String? clientPhone;
  final double amount;
  final double paidAmount;
  final double remaining;
  final int? orderId;

  DebtInfo({
    required this.id,
    required this.clientName,
    this.clientPhone,
    required this.amount,
    required this.paidAmount,
    required this.remaining,
    this.orderId,
  });

  factory DebtInfo.fromJson(Map<String, dynamic> j) => DebtInfo(
        id: _i(j['id']),
        clientName: _s(j['client_name']),
        clientPhone: j['client_phone']?.toString(),
        amount: _d(j['amount']),
        paidAmount: _d(j['paid_amount']),
        remaining: _d(j['remaining']),
        orderId: j['order_id'] == null ? null : _i(j['order_id']),
      );
}

class CashboxStatus {
  final bool isOpen;
  final int? shiftId;
  final String? openedBy;
  final DateTime? openedAt;
  final String dayDate;
  CashboxStatus({
    required this.isOpen,
    this.shiftId,
    this.openedBy,
    this.openedAt,
    required this.dayDate,
  });
  factory CashboxStatus.fromJson(Map<String, dynamic> j) => CashboxStatus(
        isOpen: j['is_open'] == true,
        shiftId: j['shift_id'] == null ? null : _i(j['shift_id']),
        openedBy: j['opened_by']?.toString(),
        openedAt: _dt(j['opened_at']),
        dayDate: _s(j['day_date']),
      );
}

class StockItemInfo {
  final int id;
  final String name;
  final String unit;
  final double quantity;
  final double pricePerKg;
  final double? minQuantity;
  StockItemInfo({
    required this.id,
    required this.name,
    required this.unit,
    required this.quantity,
    required this.pricePerKg,
    this.minQuantity,
  });
  factory StockItemInfo.fromJson(Map<String, dynamic> j) => StockItemInfo(
        id: _i(j['id']),
        name: _s(j['name']),
        unit: _s(j['unit']).isEmpty ? 'кг' : _s(j['unit']),
        quantity: _d(j['quantity']),
        pricePerKg: _d(j['price_per_kg']),
        minQuantity: j['min_quantity'] == null ? null : _d(j['min_quantity']),
      );
}

class ExpenseInfo {
  final int id;
  final String category;
  final String? title;
  final double amount;
  final String? comment;
  final DateTime? createdAt;
  final bool isDebt;

  ExpenseInfo({
    required this.id,
    required this.category,
    this.title,
    required this.amount,
    this.comment,
    this.createdAt,
    this.isDebt = false,
  });

  factory ExpenseInfo.fromJson(Map<String, dynamic> j) => ExpenseInfo(
        id: _i(j['id']),
        category: _s(j['category']),
        title: j['title']?.toString(),
        amount: _d(j['amount']),
        comment: j['comment']?.toString(),
        createdAt: _dt(j['created_at']),
        isDebt: j['is_debt'] == true,
      );
}

class PromotionInfo {
  final int id;
  final String name;
  final String type;
  final double value;
  final bool isActive;
  PromotionInfo({
    required this.id,
    required this.name,
    required this.type,
    required this.value,
    required this.isActive,
  });
  factory PromotionInfo.fromJson(Map<String, dynamic> j) => PromotionInfo(
        id: _i(j['id']),
        name: _s(j['name']),
        type: _s(j['type']),
        value: _d(j['value']),
        isActive: j['is_active'] == true,
      );
}
