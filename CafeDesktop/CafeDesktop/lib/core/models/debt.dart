import 'money.dart';

/// Агрегат по клиенту из `GET /debts/clients`.
class ClientDebtAgg {
  const ClientDebtAgg({
    this.clientId,
    required this.name,
    this.phone,
    required this.totalAmount,
    required this.totalPaid,
    required this.remaining,
    required this.debtsCount,
    required this.hasUnpaid,
    this.lastDebtAt,
  });

  final int? clientId;
  final String name;
  final String? phone;
  final Money totalAmount;
  final Money totalPaid;
  final Money remaining;
  final int debtsCount;
  final bool hasUnpaid;
  final DateTime? lastDebtAt;

  factory ClientDebtAgg.fromJson(Map<String, dynamic> j) => ClientDebtAgg(
        clientId: j['client_id'] as int?,
        name: j['name'] as String? ?? 'Неизвестный',
        phone: j['phone'] as String?,
        totalAmount: (j['total_amount'] as num?)?.toDouble() ?? 0,
        totalPaid: (j['total_paid'] as num?)?.toDouble() ?? 0,
        remaining: (j['remaining'] as num?)?.toDouble() ?? 0,
        debtsCount: j['debts_count'] as int? ?? 0,
        hasUnpaid: j['has_unpaid'] as bool? ?? false,
        lastDebtAt: _dt(j['last_debt_at']),
      );
}

/// Одна строка-долг клиента (чек) из карточки клиента.
class ClientDebt {
  const ClientDebt({
    required this.id,
    this.clientId,
    required this.clientName,
    this.clientPhone,
    required this.amount,
    required this.paidAmount,
    required this.remaining,
    required this.isPaid,
    this.orderId,
    this.createdAt,
    this.paidAt,
    this.note,
    this.orderNumber,
  });

  final int id;
  final int? clientId;
  final String clientName;
  final String? clientPhone;
  final Money amount;
  final Money paidAmount;
  final Money remaining;
  final bool isPaid;
  final int? orderId;
  final DateTime? createdAt;
  final DateTime? paidAt;
  final String? note;
  final int? orderNumber;

  factory ClientDebt.fromJson(Map<String, dynamic> j) {
    final order = j['order'] as Map<String, dynamic>?;
    return ClientDebt(
      id: j['id'] as int,
      clientId: j['client_id'] as int?,
      clientName: j['client_name'] as String? ?? '',
      clientPhone: j['client_phone'] as String?,
      amount: (j['amount'] as num?)?.toDouble() ?? 0,
      paidAmount: (j['paid_amount'] as num?)?.toDouble() ?? 0,
      remaining: (j['remaining'] as num?)?.toDouble() ?? 0,
      isPaid: j['is_paid'] as bool? ?? false,
      orderId: j['order_id'] as int?,
      createdAt: _dt(j['created_at']),
      paidAt: _dt(j['paid_at']),
      note: j['note'] as String?,
      orderNumber: order?['order_number'] as int?,
    );
  }
}

/// Платёж в журнале (клиент или поставщик — поля общие).
class DebtPayment {
  const DebtPayment({
    required this.id,
    required this.amount,
    required this.method,
    this.note,
    this.paidBy,
    this.createdAt,
  });

  final int id;
  final Money amount;
  final String method;
  final String? note;
  final String? paidBy;
  final DateTime? createdAt;

  factory DebtPayment.fromJson(Map<String, dynamic> j) => DebtPayment(
        id: j['id'] as int,
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        method: j['method'] as String? ?? 'cash',
        note: j['note'] as String?,
        paidBy: j['paid_by'] as String?,
        createdAt: _dt(j['created_at']),
      );
}

/// Карточка клиента: контрагент + summary + долги + история платежей.
class ClientCard {
  const ClientCard({
    required this.id,
    required this.name,
    this.phone,
    this.note,
    required this.totalAmount,
    required this.totalPaid,
    required this.remaining,
    required this.debtsCount,
    required this.unpaidCount,
    required this.debts,
    required this.payments,
  });

  final int id;
  final String name;
  final String? phone;
  final String? note;
  final Money totalAmount;
  final Money totalPaid;
  final Money remaining;
  final int debtsCount;
  final int unpaidCount;
  final List<ClientDebt> debts;
  final List<DebtPayment> payments;

  factory ClientCard.fromJson(Map<String, dynamic> j) {
    final client = j['client'] as Map<String, dynamic>;
    final summary = j['summary'] as Map<String, dynamic>;
    return ClientCard(
      id: client['id'] as int,
      name: client['name'] as String? ?? '',
      phone: client['phone'] as String?,
      note: client['note'] as String?,
      totalAmount: (summary['total_amount'] as num?)?.toDouble() ?? 0,
      totalPaid: (summary['total_paid'] as num?)?.toDouble() ?? 0,
      remaining: (summary['remaining'] as num?)?.toDouble() ?? 0,
      debtsCount: summary['debts_count'] as int? ?? 0,
      unpaidCount: summary['unpaid_count'] as int? ?? 0,
      debts: ((j['debts'] as List?) ?? const [])
          .map((e) => ClientDebt.fromJson(e as Map<String, dynamic>))
          .toList(),
      payments: ((j['payments'] as List?) ?? const [])
          .map((e) => DebtPayment.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Агрегат по поставщику из `GET /debts/suppliers`.
class SupplierDebtAgg {
  const SupplierDebtAgg({
    this.supplierId,
    required this.name,
    this.phone,
    required this.totalAmount,
    required this.totalPaid,
    required this.remaining,
    required this.invoicesCount,
    required this.hasUnpaid,
    this.lastInvoiceAt,
  });

  final int? supplierId;
  final String name;
  final String? phone;
  final Money totalAmount;
  final Money totalPaid;
  final Money remaining;
  final int invoicesCount;
  final bool hasUnpaid;
  final DateTime? lastInvoiceAt;

  factory SupplierDebtAgg.fromJson(Map<String, dynamic> j) => SupplierDebtAgg(
        supplierId: j['supplier_id'] as int?,
        name: j['name'] as String? ?? '—',
        phone: j['phone'] as String?,
        totalAmount: (j['total_amount'] as num?)?.toDouble() ?? 0,
        totalPaid: (j['total_paid'] as num?)?.toDouble() ?? 0,
        remaining: (j['remaining'] as num?)?.toDouble() ?? 0,
        invoicesCount: j['invoices_count'] as int? ?? 0,
        hasUnpaid: j['has_unpaid'] as bool? ?? false,
        lastInvoiceAt: _dt(j['last_invoice_at']),
      );
}

/// Позиция поступления товара на склад в рамках счёта поставщика.
class InvoiceReceiptItem {
  const InvoiceReceiptItem({
    required this.id,
    required this.stockItemId,
    required this.stockItemName,
    required this.quantity,
    required this.pricePerUnit,
    this.createdAt,
  });

  final int id;
  final int stockItemId;
  final String stockItemName;
  final double quantity;
  final double pricePerUnit;
  final DateTime? createdAt;

  double get total => quantity * pricePerUnit;

  factory InvoiceReceiptItem.fromJson(Map<String, dynamic> j) =>
      InvoiceReceiptItem(
        id: j['id'] as int? ?? 0,
        stockItemId: j['stock_item_id'] as int? ?? 0,
        stockItemName: j['stock_item_name'] as String? ?? '—',
        quantity: (j['quantity'] as num?)?.toDouble() ?? 0,
        pricePerUnit: (j['price_per_unit'] as num?)?.toDouble() ?? 0,
        createdAt: _dt(j['created_at']),
      );
}

/// Счёт поставщика.
class SupplierInvoice {
  const SupplierInvoice({
    required this.id,
    this.supplierId,
    required this.supplier,
    this.invoiceNumber,
    required this.amount,
    required this.paidAmount,
    required this.remaining,
    required this.isPaid,
    this.createdAt,
    this.paidAt,
    this.note,
    this.receipts = const [],
  });

  final int id;
  final int? supplierId;
  final String supplier;
  final String? invoiceNumber;
  final Money amount;
  final Money paidAmount;
  final Money remaining;
  final bool isPaid;
  final DateTime? createdAt;
  final DateTime? paidAt;
  final String? note;

  /// Состав счёта: позиции поступлений на склад.
  /// Приходит при запросе `GET /debts/suppliers/{id}` (with_receipts=True).
  final List<InvoiceReceiptItem> receipts;

  factory SupplierInvoice.fromJson(Map<String, dynamic> j) => SupplierInvoice(
        id: j['id'] as int,
        supplierId: j['supplier_id'] as int?,
        supplier: j['supplier'] as String? ?? '—',
        invoiceNumber: j['invoice_number'] as String?,
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        paidAmount: (j['paid_amount'] as num?)?.toDouble() ?? 0,
        remaining: (j['remaining'] as num?)?.toDouble() ?? 0,
        isPaid: j['is_paid'] as bool? ?? false,
        createdAt: _dt(j['created_at']),
        paidAt: _dt(j['paid_at']),
        note: j['note'] as String?,
        receipts: ((j['receipts'] as List?) ?? const [])
            .map((e) =>
                InvoiceReceiptItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class SupplierCard {
  const SupplierCard({
    required this.id,
    required this.name,
    this.phone,
    this.note,
    required this.totalAmount,
    required this.totalPaid,
    required this.remaining,
    required this.invoicesCount,
    required this.unpaidCount,
    required this.invoices,
    required this.payments,
  });

  final int id;
  final String name;
  final String? phone;
  final String? note;
  final Money totalAmount;
  final Money totalPaid;
  final Money remaining;
  final int invoicesCount;
  final int unpaidCount;
  final List<SupplierInvoice> invoices;
  final List<DebtPayment> payments;

  factory SupplierCard.fromJson(Map<String, dynamic> j) {
    final supplier = j['supplier'] as Map<String, dynamic>;
    final summary = j['summary'] as Map<String, dynamic>;
    return SupplierCard(
      id: supplier['id'] as int,
      name: supplier['name'] as String? ?? '',
      phone: supplier['phone'] as String?,
      note: supplier['note'] as String?,
      totalAmount: (summary['total_amount'] as num?)?.toDouble() ?? 0,
      totalPaid: (summary['total_paid'] as num?)?.toDouble() ?? 0,
      remaining: (summary['remaining'] as num?)?.toDouble() ?? 0,
      invoicesCount: summary['invoices_count'] as int? ?? 0,
      unpaidCount: summary['unpaid_count'] as int? ?? 0,
      invoices: ((j['invoices'] as List?) ?? const [])
          .map((e) => SupplierInvoice.fromJson(e as Map<String, dynamic>))
          .toList(),
      payments: ((j['payments'] as List?) ?? const [])
          .map((e) => DebtPayment.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Долг-расход (operational expense, оплачиваемый в долг).
class ExpenseDebt {
  const ExpenseDebt({
    required this.id,
    required this.title,
    required this.amount,
    required this.paidAmount,
    required this.remaining,
    this.supplier,
    this.note,
    this.dayDate,
  });

  final int id;
  final String title;
  final Money amount;
  final Money paidAmount;
  final Money remaining;
  final String? supplier;
  final String? note;
  final String? dayDate;

  factory ExpenseDebt.fromJson(Map<String, dynamic> j) => ExpenseDebt(
        id: j['id'] as int,
        title: j['title'] as String? ?? '',
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        paidAmount: (j['paid_amount'] as num?)?.toDouble() ?? 0,
        remaining: (j['remaining'] as num?)?.toDouble() ?? 0,
        supplier: j['supplier'] as String?,
        note: j['note'] as String?,
        dayDate: j['day_date'] as String?,
      );
}

/// Сводка по долгам.
class DebtsSummary {
  const DebtsSummary({
    required this.clientDebts,
    required this.supplierDebts,
    required this.expenseDebts,
    required this.ourDebts,
  });

  final Money clientDebts;
  final Money supplierDebts;
  final Money expenseDebts;
  final Money ourDebts;

  factory DebtsSummary.fromJson(Map<String, dynamic> j) => DebtsSummary(
        clientDebts: (j['client_debts'] as num?)?.toDouble() ?? 0,
        supplierDebts: (j['supplier_debts'] as num?)?.toDouble() ?? 0,
        expenseDebts: (j['expense_debts'] as num?)?.toDouble() ?? 0,
        ourDebts: (j['our_debts'] as num?)?.toDouble() ?? 0,
      );
}

DateTime? _dt(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  return DateTime.tryParse(raw);
}
