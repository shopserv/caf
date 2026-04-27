import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

class FinanceApi {
  FinanceApi(this._api);
  final ApiClient _api;

  Future<PnlReport> pnl({required String dateFrom, required String dateTo}) async {
    final res = await _api.dio.get('/finance/pnl',
        queryParameters: {'date_from': dateFrom, 'date_to': dateTo});
    return PnlReport.fromJson(res.data as Map<String, dynamic>);
  }

  Future<CashflowReport> cashflow(
      {required String dateFrom, required String dateTo}) async {
    final res = await _api.dio.get('/finance/cashflow',
        queryParameters: {'date_from': dateFrom, 'date_to': dateTo});
    return CashflowReport.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> recalculate({String? fromDate}) async {
    await _api.dio.post('/finance/cashflow/recalculate',
        queryParameters: {if (fromDate != null) 'from_date': fromDate});
  }

  Future<void> setOpeningBalance(
      {required String day, required double amount}) async {
    await _api.dio.post('/finance/cashflow/set-opening',
        data: {'day': day, 'amount': amount});
  }
}

final financeApiProvider =
    Provider<FinanceApi>((ref) => FinanceApi(ref.watch(apiClientProvider)));
