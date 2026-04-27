import 'money.dart';

/// Расход (server: `GET /api/expenses/`).
class Expense {
  const Expense({
    required this.id,
    required this.title,
    required this.amount,
    required this.category,
    required this.categoryName,
    required this.dayDate,
    required this.createdAt,
    this.supplier,
    this.note,
    this.ownerWithdrawal = false,
    this.isDebt = false,
    this.debtPaid = false,
    this.costType = 'variable',
    this.costAllocation = 'indirect',
  });

  final int id;
  final String title;
  final Money amount;
  final String category;
  final String categoryName;
  final String dayDate;
  final DateTime createdAt;
  final String? supplier;
  final String? note;
  final bool ownerWithdrawal;
  final bool isDebt;
  final bool debtPaid;
  final String costType;
  final String costAllocation;

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
        id: json['id'] as int,
        title: json['title'] as String? ?? '',
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        category: json['category'] as String? ?? 'other',
        categoryName:
            json['category_name'] as String? ?? json['category'] as String? ?? '',
        dayDate: json['day_date'] as String? ?? '',
        createdAt: DateTime.parse(
          json['created_at'] as String? ?? DateTime.now().toIso8601String(),
        ),
        supplier: json['supplier'] as String?,
        note: json['note'] as String?,
        ownerWithdrawal: json['owner_withdrawal'] as bool? ?? false,
        isDebt: json['is_debt'] as bool? ?? false,
        debtPaid: json['debt_paid'] as bool? ?? false,
        costType: json['cost_type'] as String? ?? 'variable',
        costAllocation: json['cost_allocation'] as String? ?? 'indirect',
      );
}

/// Категория расхода (ключ + отображаемое имя).
class ExpenseCategory {
  const ExpenseCategory({required this.key, required this.name});
  final String key;
  final String name;

  factory ExpenseCategory.fromJson(Map<String, dynamic> j) => ExpenseCategory(
        key: j['key'] as String,
        name: j['name'] as String,
      );
}
