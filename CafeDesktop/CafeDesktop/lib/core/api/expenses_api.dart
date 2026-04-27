import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

class ExpensesApi {
  ExpensesApi(this._api);
  final ApiClient _api;

  Future<List<ExpenseCategory>> categories() async {
    final res = await _api.dio.get('/expenses/categories');
    return ((res.data['categories'] as List?) ?? const [])
        .map((e) => ExpenseCategory.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Expense>> list({
    String? day,
    String? category,
    bool? ownerWithdrawal,
  }) async {
    final res = await _api.dio.get('/expenses/', queryParameters: {
      if (day != null) 'day': day,
      if (category != null) 'category': category,
      if (ownerWithdrawal != null) 'owner_withdrawal': ownerWithdrawal,
    });
    return ((res.data['expenses'] as List?) ?? const [])
        .map((e) => Expense.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> summary({String? day}) async {
    final res = await _api.dio.get('/expenses/summary',
        queryParameters: {if (day != null) 'day': day});
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> create({
    required String title,
    required double amount,
    required String category,
    String? note,
    String? supplier,
    String? dayDate,
    String costType = 'variable',
    String costAllocation = 'indirect',
    bool ownerWithdrawal = false,
  }) async {
    await _api.dio.post('/expenses/', data: {
      'title': title,
      'amount': amount,
      'category': category,
      'note': note,
      'supplier': supplier,
      'day_date': dayDate,
      'cost_type': costType,
      'cost_allocation': costAllocation,
      'owner_withdrawal': ownerWithdrawal,
      'is_debt': false,
    });
  }

  Future<void> update(int id, Map<String, dynamic> patch) async =>
      _api.dio.put('/expenses/$id', data: patch);

  Future<void> delete(int id) async => _api.dio.delete('/expenses/$id');
}

final expensesApiProvider = Provider<ExpensesApi>(
  (ref) => ExpensesApi(ref.watch(apiClientProvider)),
);
