import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

class DebtsApi {
  DebtsApi(this._api);
  final ApiClient _api;

  Future<DebtsSummary> summary() async {
    final res = await _api.dio.get('/debts/summary');
    return DebtsSummary.fromJson(res.data as Map<String, dynamic>);
  }

  // ── Клиенты ────────────────────────────────────────────────────────────
  Future<List<ClientDebtAgg>> listClients({bool includePaid = false}) async {
    final res = await _api.dio
        .get('/debts/clients', queryParameters: {'include_paid': includePaid});
    final data = res.data as Map<String, dynamic>;
    return ((data['clients'] as List?) ?? const [])
        .map((e) => ClientDebtAgg.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ClientCard> clientCard(int clientId) async {
    final res = await _api.dio.get('/debts/clients/$clientId');
    return ClientCard.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> payClientDebt(
    int debtId, {
    required double amount,
    String method = 'cash',
    String? note,
  }) async {
    final res = await _api.dio.post('/debts/clients/$debtId/pay', data: {
      'amount': amount,
      'method': method,
      'note': note,
    });
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> payClientTotalFifo(
    int clientId, {
    required double amount,
    String method = 'cash',
    String? note,
  }) async {
    final res = await _api.dio
        .post('/debts/clients/by-client/$clientId/pay', data: {
      'amount': amount,
      'method': method,
      'note': note,
    });
    return res.data as Map<String, dynamic>;
  }

  // ── Поставщики ─────────────────────────────────────────────────────────
  Future<List<SupplierDebtAgg>> listSuppliers({bool includePaid = false}) async {
    final res = await _api.dio.get('/debts/suppliers',
        queryParameters: {'include_paid': includePaid});
    final data = res.data as Map<String, dynamic>;
    return ((data['suppliers'] as List?) ?? const [])
        .map((e) => SupplierDebtAgg.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SupplierCard> supplierCard(int supplierId) async {
    final res = await _api.dio.get('/debts/suppliers/$supplierId');
    return SupplierCard.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> paySupplierInvoice(
    int invoiceId, {
    required double amount,
    String method = 'cash',
    String? note,
  }) async {
    final res =
        await _api.dio.post('/debts/suppliers/$invoiceId/pay', data: {
      'amount': amount,
      'method': method,
      'note': note,
    });
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> paySupplierTotalFifo(
    int supplierId, {
    required double amount,
    String method = 'cash',
    String? note,
  }) async {
    final res = await _api.dio
        .post('/debts/suppliers/by-supplier/$supplierId/pay', data: {
      'amount': amount,
      'method': method,
      'note': note,
    });
    return res.data as Map<String, dynamic>;
  }

  // ── Долги-расходы ──────────────────────────────────────────────────────
  Future<List<ExpenseDebt>> listExpenseDebts() async {
    final res = await _api.dio.get('/debts/expenses');
    final data = res.data as Map<String, dynamic>;
    return ((data['expenses'] as List?) ?? const [])
        .map((e) => ExpenseDebt.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> payExpenseDebt(
    int expenseId, {
    required double amount,
    String method = 'cash',
    String? note,
  }) async {
    final res =
        await _api.dio.post('/debts/expenses/$expenseId/pay', data: {
      'amount': amount,
      'method': method,
      'note': note,
    });
    return res.data as Map<String, dynamic>;
  }
}

final debtsApiProvider =
    Provider<DebtsApi>((ref) => DebtsApi(ref.watch(apiClientProvider)));
