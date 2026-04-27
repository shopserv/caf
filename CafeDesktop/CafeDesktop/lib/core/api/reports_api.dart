import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

class ReportsApi {
  ReportsApi(this._api);
  final ApiClient _api;

  Future<DayReport> day({String? date}) async {
    final res = await _api.dio.get('/report/day',
        queryParameters: {if (date != null) 'report_date': date});
    return DayReport.fromJson(res.data as Map<String, dynamic>);
  }

  Future<ExpensesReport> expenses(
      {required String dateFrom, required String dateTo}) async {
    final res = await _api.dio.get('/reports/expenses',
        queryParameters: {'date_from': dateFrom, 'date_to': dateTo});
    return ExpensesReport.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<EmployeeSummary>> employees(
      {required String dateFrom, required String dateTo}) async {
    final res = await _api.dio.get('/reports/employees',
        queryParameters: {'date_from': dateFrom, 'date_to': dateTo});
    final list = (res.data as List?) ?? const [];
    return list
        .map((e) => EmployeeSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> employeeDetail(
    int empId, {
    required String dateFrom,
    required String dateTo,
  }) async {
    final res = await _api.dio.get('/reports/employees/$empId',
        queryParameters: {'date_from': dateFrom, 'date_to': dateTo});
    return res.data as Map<String, dynamic>;
  }
}

final reportsApiProvider =
    Provider<ReportsApi>((ref) => ReportsApi(ref.watch(apiClientProvider)));
