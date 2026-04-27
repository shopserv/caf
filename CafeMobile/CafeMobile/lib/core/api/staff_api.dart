import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/employee.dart';

class StaffApi {
  StaffApi(this._api);
  final ApiClient _api;

  /// GET /api/hr/  — короткий список сотрудников (для POS/менеджера).
  Future<List<EmployeeShort>> staffShortList({bool onlyActive = true}) async {
    final res = await _api.dio.get('/hr/', queryParameters: {
      'only_active': onlyActive,
    });
    final list = res.data is List ? (res.data as List) : const [];
    return list
        .map((e) => EmployeeShort.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<EmployeeSummaryRow>> employeesSummary({
    String? dateFrom,
    String? dateTo,
  }) async {
    // Бэкенд требует диапазон дат (или принимает пустой, беря текущий
    // месяц). Чтобы не ловить 422 на старых серверах — всегда передаём
    // «с 1-го числа по сегодня».
    final now = DateTime.now();
    final from = dateFrom ??
        '${now.year.toString().padLeft(4, '0')}-'
            '${now.month.toString().padLeft(2, '0')}-01';
    final to = dateTo ??
        '${now.year.toString().padLeft(4, '0')}-'
            '${now.month.toString().padLeft(2, '0')}-'
            '${now.day.toString().padLeft(2, '0')}';
    final res = await _api.dio.get('/hr/employees/summary',
        queryParameters: {'date_from': from, 'date_to': to});
    final list = res.data is List ? (res.data as List) : const [];
    return list
        .map((e) => EmployeeSummaryRow.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// GET /api/hr/employees/{id}/daily_report
  Future<List<WaiterDailyReport>> dailyReport({
    required int employeeId,
    required String dateFrom,
    required String dateTo,
  }) async {
    final res = await _api.dio.get(
      '/hr/employees/$employeeId/daily_report',
      queryParameters: {'date_from': dateFrom, 'date_to': dateTo},
    );
    final daily = (res.data['daily'] as List?) ?? const [];
    return daily
        .map((e) => WaiterDailyReport.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// GET /api/hr/employees/{id}/salary — расчёт ЗП за период.
  /// Возвращает «как есть» — десктопная программа использует тот же словарь.
  Future<Map<String, dynamic>> salary({
    required int employeeId,
    required String dateFrom,
    required String dateTo,
  }) async {
    final res = await _api.dio.get(
      '/hr/employees/$employeeId/salary',
      queryParameters: {'date_from': dateFrom, 'date_to': dateTo},
    );
    return (res.data as Map).cast<String, dynamic>();
  }

  /// POST /api/hr/employees/{id}/advance — выдать аванс.
  Future<void> giveAdvance({
    required int employeeId,
    required double amount,
    String? comment,
  }) async {
    await _api.dio.post(
      '/hr/employees/$employeeId/advance',
      data: {'amount': amount, if (comment != null) 'comment': comment},
    );
  }

  /// POST /api/hr/employees/{id}/pay — выплатить ЗП (с допуском
  /// частичной/авансовой выплаты — `allow_partial=true` по умолчанию).
  Future<Map<String, dynamic>> paySalary({
    required int employeeId,
    required double amount,
    String? comment,
    String? periodFrom,
    String? periodTo,
    bool allowPartial = true,
  }) async {
    final res = await _api.dio.post(
      '/hr/employees/$employeeId/pay',
      data: {
        'amount': amount,
        if (comment != null) 'comment': comment,
        if (periodFrom != null) 'period_from': periodFrom,
        if (periodTo != null) 'period_to': periodTo,
        'allow_partial': allowPartial,
      },
    );
    return (res.data as Map).cast<String, dynamic>();
  }

  /// POST /api/hr/employees/{id}/bonus — премия.
  Future<void> bonus({
    required int employeeId,
    required double amount,
    String? comment,
  }) async {
    await _api.dio.post(
      '/hr/employees/$employeeId/bonus',
      data: {'amount': amount, if (comment != null) 'comment': comment},
    );
  }

  /// POST /api/hr/employees/{id}/penalty — штраф.
  Future<void> penalty({
    required int employeeId,
    required double amount,
    String? comment,
  }) async {
    await _api.dio.post(
      '/hr/employees/$employeeId/penalty',
      data: {'amount': amount, if (comment != null) 'comment': comment},
    );
  }
}

final staffApiProvider =
    Provider<StaffApi>((ref) => StaffApi(ref.watch(apiClientProvider)));

final staffShortProvider =
    FutureProvider.autoDispose<List<EmployeeShort>>((ref) {
  return ref.watch(staffApiProvider).staffShortList();
});

final employeesSummaryProvider =
    FutureProvider.autoDispose<List<EmployeeSummaryRow>>((ref) {
  return ref.watch(staffApiProvider).employeesSummary();
});

/// Текущий месяц по сотруднику: расчёт ЗП и баланса.
final employeeSalaryProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>((ref, employeeId) {
  final now = DateTime.now();
  final from = '${now.year.toString().padLeft(4, "0")}-'
      '${now.month.toString().padLeft(2, "0")}-01';
  final to = '${now.year.toString().padLeft(4, "0")}-'
      '${now.month.toString().padLeft(2, "0")}-'
      '${now.day.toString().padLeft(2, "0")}';
  return ref.watch(staffApiProvider).salary(
        employeeId: employeeId,
        dateFrom: from,
        dateTo: to,
      );
});
