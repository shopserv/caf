import 'money.dart';

/// Снимок позиции чека (хранится сервером в `Receipt.items_json`).
class ReceiptItem {
  const ReceiptItem({
    required this.name,
    required this.quantity,
    required this.price,
    required this.subtotal,
  });

  final String name;
  final double quantity;
  final Money price;
  final Money subtotal;

  factory ReceiptItem.fromJson(Map<String, dynamic> j) => ReceiptItem(
        name: j['name'] as String? ?? '',
        quantity: (j['quantity'] as num?)?.toDouble() ?? 0,
        price: (j['price'] as num?)?.toDouble() ?? 0,
        subtotal: (j['subtotal'] as num?)?.toDouble() ?? 0,
      );
}

/// Чек оплаченного заказа (`GET /api/receipts/{id}`).
class Receipt {
  const Receipt({
    required this.id,
    required this.orderId,
    required this.receiptNumber,
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.serviceFee,
    required this.total,
    required this.paymentMethod,
    required this.dayDate,
    this.waiterId,
    this.waiterName,
    this.clientName,
    this.createdAt,
  });

  final int id;
  final int orderId;
  final String receiptNumber;
  final List<ReceiptItem> items;
  final Money subtotal;
  final Money discount;
  final Money serviceFee;
  final Money total;
  final String paymentMethod;
  final String dayDate;
  final int? waiterId;
  final String? waiterName;
  final String? clientName;
  final DateTime? createdAt;

  factory Receipt.fromJson(Map<String, dynamic> j) => Receipt(
        id: j['id'] as int? ?? 0,
        orderId: j['order_id'] as int? ?? 0,
        receiptNumber: j['receipt_number'] as String? ?? '',
        items: ((j['items'] as List?) ?? const [])
            .map((e) => ReceiptItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        subtotal: (j['subtotal'] as num?)?.toDouble() ?? 0,
        discount: (j['discount'] as num?)?.toDouble() ?? 0,
        serviceFee: (j['service_fee'] as num?)?.toDouble() ?? 0,
        total: (j['total'] as num?)?.toDouble() ?? 0,
        paymentMethod: j['payment_method'] as String? ?? '',
        dayDate: j['day_date'] as String? ?? '',
        waiterId: j['waiter_id'] as int?,
        waiterName: j['waiter_name'] as String?,
        clientName: j['client_name'] as String?,
        createdAt: (j['created_at'] as String?) != null
            ? DateTime.tryParse(j['created_at'] as String)
            : null,
      );
}

/// Итоговая сводка при листинге чеков.
class ReceiptsList {
  const ReceiptsList({
    required this.receipts,
    required this.count,
    required this.totalSum,
    required this.totalDiscount,
  });

  final List<Receipt> receipts;
  final int count;
  final Money totalSum;
  final Money totalDiscount;

  factory ReceiptsList.fromJson(Map<String, dynamic> j) => ReceiptsList(
        receipts: ((j['receipts'] as List?) ?? const [])
            .map((e) => Receipt.fromJson(e as Map<String, dynamic>))
            .toList(),
        count: j['count'] as int? ?? 0,
        totalSum: (j['total_sum'] as num?)?.toDouble() ?? 0,
        totalDiscount: (j['total_discount'] as num?)?.toDouble() ?? 0,
      );
}
