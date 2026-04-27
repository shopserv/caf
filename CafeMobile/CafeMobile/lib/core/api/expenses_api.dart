import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';

/// Мобильный клиент `/api/expenses`. Минимальный по сравнению с
/// десктопом: достаточно перечисления категорий и создания расхода —
/// просмотр расходов мобильный администратор делает через отчёты.
class ExpenseCategory {
  ExpenseCategory({required this.key, required this.name});
  final String key;
  final String name;

  factory ExpenseCategory.fromJson(Map<String, dynamic> j) => ExpenseCategory(
        key: (j['key'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
      );
}

class ExpensesApi {
  ExpensesApi(this._api);
  final ApiClient _api;

  Future<List<ExpenseCategory>> categories() async {
    final res = await _api.dio.get('/expenses/categories');
    final raw = res.data;
    final list = (raw is Map && raw['categories'] is List)
        ? (raw['categories'] as List)
        : (raw is List ? raw : const []);
    return list
        .map((e) => ExpenseCategory.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> create({
    required String title,
    required double amount,
    required String category,
    String? note,
    String? supplier,
    String? dayDate,
    bool ownerWithdrawal = false,
  }) async {
    await _api.dio.post('/expenses/', data: {
      'title': title,
      'amount': amount,
      'category': category,
      'note': note,
      'supplier': supplier,
      'day_date': dayDate,
      'cost_type': 'variable',
      'cost_allocation': 'indirect',
      'owner_withdrawal': ownerWithdrawal,
      'is_debt': false,
    });
  }
}

final expensesApiProvider =
    Provider<ExpensesApi>((ref) => ExpensesApi(ref.watch(apiClientProvider)));

final expenseCategoriesProvider =
    FutureProvider.autoDispose<List<ExpenseCategory>>((ref) {
  return ref.watch(expensesApiProvider).categories();
});
