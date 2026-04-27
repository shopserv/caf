import 'money.dart';

/// Транзакция из `GET /finance/cashflow`.
class FinanceTransaction {
  const FinanceTransaction({
    required this.id,
    required this.type,
    required this.category,
    required this.amount,
    this.comment,
    this.details,
    this.createdAt,
    this.employeeName,
    this.supplier,
    this.invoiceNumber,
    this.clientName,
    this.orderNumber,
  });

  final int id;
  final String type; // income / expense
  final String category;
  final Money amount;
  final String? comment;
  final String? details;
  final DateTime? createdAt;
  final String? employeeName;
  final String? supplier;
  final String? invoiceNumber;
  final String? clientName;
  final int? orderNumber;

  bool get isIncome => type == 'income';

  factory FinanceTransaction.fromJson(Map<String, dynamic> j) =>
      FinanceTransaction(
        id: j['id'] as int? ?? 0,
        type: j['type'] as String? ?? 'expense',
        category: j['category'] as String? ?? '',
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        comment: j['comment'] as String?,
        details: j['details'] as String?,
        createdAt: _dt(j['created_at']),
        employeeName: j['employee_name'] as String?,
        supplier: j['supplier'] as String?,
        invoiceNumber: j['invoice_number'] as String?,
        clientName: j['client_name'] as String?,
        orderNumber: j['order_number'] as int?,
      );
}

class PnlReport {
  const PnlReport({
    required this.dateFrom,
    required this.dateTo,
    required this.grossRevenue,
    required this.discounts,
    required this.revenue,
    required this.debtRevenue,
    required this.totalRevenue,
    required this.cogs,
    required this.grossProfit,
    required this.opexExpenses,
    required this.salaryExpense,
    required this.supplierPayments,
    required this.opex,
    required this.netProfit,
    required this.ownerWithdrawals,
    required this.cash,
    required this.card,
    required this.transfer,
  });

  final String dateFrom;
  final String dateTo;
  final Money grossRevenue;
  final Money discounts;
  final Money revenue;
  final Money debtRevenue;
  final Money totalRevenue;
  final Money cogs;
  final Money grossProfit;
  final Money opexExpenses;
  final Money salaryExpense;
  final Money supplierPayments;
  final Money opex;
  final Money netProfit;
  final Money ownerWithdrawals;
  final Money cash;
  final Money card;
  final Money transfer;

  factory PnlReport.fromJson(Map<String, dynamic> j) {
    final period = (j['period'] as Map<String, dynamic>?) ?? const {};
    return PnlReport(
      dateFrom: period['from'] as String? ?? '',
      dateTo: period['to'] as String? ?? '',
      grossRevenue: (j['gross_revenue'] as num?)?.toDouble() ?? 0,
      discounts: (j['discounts'] as num?)?.toDouble() ?? 0,
      revenue: (j['revenue'] as num?)?.toDouble() ?? 0,
      debtRevenue: (j['debt_revenue'] as num?)?.toDouble() ?? 0,
      totalRevenue: (j['total_revenue'] as num?)?.toDouble() ?? 0,
      cogs: (j['cogs'] as num?)?.toDouble() ?? 0,
      grossProfit: (j['gross_profit'] as num?)?.toDouble() ?? 0,
      opexExpenses: (j['opex_expenses'] as num?)?.toDouble() ?? 0,
      salaryExpense: (j['salary_expense'] as num?)?.toDouble() ?? 0,
      supplierPayments: (j['supplier_payments'] as num?)?.toDouble() ?? 0,
      opex: (j['opex'] as num?)?.toDouble() ?? 0,
      netProfit: (j['net_profit'] as num?)?.toDouble() ?? 0,
      ownerWithdrawals: (j['owner_withdrawals'] as num?)?.toDouble() ?? 0,
      cash: (j['cash'] as num?)?.toDouble() ?? 0,
      card: (j['card'] as num?)?.toDouble() ?? 0,
      transfer: (j['transfer'] as num?)?.toDouble() ?? 0,
    );
  }
}

class CashflowReport {
  const CashflowReport({
    required this.dateFrom,
    required this.dateTo,
    required this.openingBalance,
    required this.totalIncome,
    required this.totalExpense,
    required this.netCashflow,
    required this.closingBalance,
    required this.incomeByCategory,
    required this.expenseByCategory,
    required this.transactions,
  });

  final String dateFrom;
  final String dateTo;
  final Money openingBalance;
  final Money totalIncome;
  final Money totalExpense;
  final Money netCashflow;
  final Money closingBalance;
  final Map<String, Money> incomeByCategory;
  final Map<String, Money> expenseByCategory;
  final List<FinanceTransaction> transactions;

  factory CashflowReport.fromJson(Map<String, dynamic> j) {
    final period = (j['period'] as Map<String, dynamic>?) ?? const {};
    Map<String, Money> asMap(Object? raw) {
      if (raw is! Map) return const {};
      return raw
          .map((k, v) => MapEntry(k.toString(), (v as num?)?.toDouble() ?? 0));
    }

    return CashflowReport(
      dateFrom: period['from'] as String? ?? '',
      dateTo: period['to'] as String? ?? '',
      openingBalance: (j['opening_balance'] as num?)?.toDouble() ?? 0,
      totalIncome: (j['total_income'] as num?)?.toDouble() ?? 0,
      totalExpense: (j['total_expense'] as num?)?.toDouble() ?? 0,
      netCashflow: (j['net_cashflow'] as num?)?.toDouble() ?? 0,
      closingBalance: (j['closing_balance'] as num?)?.toDouble() ?? 0,
      incomeByCategory: asMap(j['income_by_category']),
      expenseByCategory: asMap(j['expense_by_category']),
      transactions: ((j['transactions'] as List?) ?? const [])
          .map((e) => FinanceTransaction.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

DateTime? _dt(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  return DateTime.tryParse(raw);
}
