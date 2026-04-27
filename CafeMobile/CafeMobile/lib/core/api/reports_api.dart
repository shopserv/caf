import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/employee.dart';

class ReportsApi {
  ReportsApi(this._api);
  final ApiClient _api;

  /// GET /api/report/my-sales — мини-отчёт текущего официанта.
  Future<MyWaiterSales> mySales({String? date}) async {
    final res = await _api.dio.get('/report/my-sales', queryParameters: {
      if (date != null) 'report_date': date,
    });
    return MyWaiterSales.fromJson(res.data as Map<String, dynamic>);
  }

  /// GET /api/report/dashboard — сводка для менеджера.
  Future<Map<String, dynamic>> dashboard({String? date}) async {
    final res = await _api.dio.get('/report/dashboard', queryParameters: {
      if (date != null) 'report_date': date,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// GET /api/report/day — отчёт за день (выручка/смена).
  Future<Map<String, dynamic>> day({String? date}) async {
    final res = await _api.dio.get('/report/day', queryParameters: {
      if (date != null) 'report_date': date,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// GET /api/finance/pnl — отчёт «прибыль/убыток».
  Future<Map<String, dynamic>> pnl({
    required String dateFrom,
    required String dateTo,
  }) async {
    final res = await _api.dio.get('/finance/pnl', queryParameters: {
      'date_from': dateFrom,
      'date_to': dateTo,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// GET /api/finance/cashflow — движение денежных средств.
  Future<Map<String, dynamic>> cashflow({
    required String dateFrom,
    required String dateTo,
  }) async {
    final res = await _api.dio.get('/finance/cashflow', queryParameters: {
      'date_from': dateFrom,
      'date_to': dateTo,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }
}

final reportsApiProvider =
    Provider<ReportsApi>((ref) => ReportsApi(ref.watch(apiClientProvider)));

final mySalesTodayProvider =
    FutureProvider.autoDispose<MyWaiterSales>((ref) async {
  return ref.watch(reportsApiProvider).mySales();
});

final dashboardProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  return ref.watch(reportsApiProvider).dashboard();
});
