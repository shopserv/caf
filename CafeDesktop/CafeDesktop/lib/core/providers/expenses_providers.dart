import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/expenses_api.dart';
import '../models/models.dart';

class ExpensesFilter {
  const ExpensesFilter({this.day, this.category, this.ownerWithdrawal});
  final String? day;
  final String? category;
  final bool? ownerWithdrawal;

  @override
  bool operator ==(Object other) =>
      other is ExpensesFilter &&
      other.day == day &&
      other.category == category &&
      other.ownerWithdrawal == ownerWithdrawal;

  @override
  int get hashCode => Object.hash(day, category, ownerWithdrawal);
}

final expenseCategoriesProvider =
    FutureProvider.autoDispose<List<ExpenseCategory>>((ref) {
  return ref.watch(expensesApiProvider).categories();
});

final expensesProvider = FutureProvider.autoDispose
    .family<List<Expense>, ExpensesFilter>((ref, filter) {
  return ref.watch(expensesApiProvider).list(
        day: filter.day,
        category: filter.category,
        ownerWithdrawal: filter.ownerWithdrawal,
      );
});

final expensesSummaryProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String?>(
  (ref, day) => ref.watch(expensesApiProvider).summary(day: day),
);
