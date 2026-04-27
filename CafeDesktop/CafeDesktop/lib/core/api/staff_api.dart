import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

class StaffApi {
  StaffApi(this._api);
  final ApiClient _api;

  Future<List<Employee>> listEmployees() async {
    final res = await _api.dio.get('/hr/employees');
    final list = (res.data as List?) ?? const [];
    return list
        .map((e) => Employee.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Employee> getEmployee(int id) async {
    final res = await _api.dio.get('/hr/employees/$id');
    return Employee.fromJson(res.data as Map<String, dynamic>);
  }

  Future<EmployeeDashboard> dashboard(int id,
      {required String dateFrom, required String dateTo}) async {
    final res = await _api.dio.get('/hr/employees/$id/dashboard',
        queryParameters: {'date_from': dateFrom, 'date_to': dateTo});
    return EmployeeDashboard.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<Position>> listPositions() async {
    final res = await _api.dio.get('/hr/positions');
    final list = (res.data as List?) ?? const [];
    return list
        .map((e) => Position.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Position> createPosition(String name) async {
    final res = await _api.dio.post('/hr/positions', data: {'name': name});
    return Position.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Employee> createEmployee(Map<String, dynamic> payload) async {
    final res = await _api.dio.post('/hr/employees', data: payload);
    return Employee.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Employee> updateEmployee(int id, Map<String, dynamic> payload) async {
    final res = await _api.dio.put('/hr/employees/$id', data: payload);
    return Employee.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deactivate(int id) async {
    await _api.dio.delete('/hr/employees/$id');
  }

  Future<void> giveAdvance(int id,
      {required double amount, String? comment}) async {
    await _api.dio.post('/hr/employees/$id/advance',
        data: {'amount': amount, if (comment != null) 'comment': comment});
  }

  Future<void> giveBonus(int id,
      {required double amount, String? comment}) async {
    await _api.dio.post('/hr/employees/$id/bonus',
        data: {'amount': amount, if (comment != null) 'comment': comment});
  }

  Future<void> givePenalty(int id,
      {required double amount, String? comment}) async {
    await _api.dio.post('/hr/employees/$id/penalty',
        data: {'amount': amount, if (comment != null) 'comment': comment});
  }

  /// Сброс пароля сотрудника администратором (без знания старого).
  /// Использует существующий эндпоинт обновления сотрудника: передаём только
  /// поле `password` — сервер перехэширует (см. routers/hr.py строка 482).
  Future<void> resetPassword(int userId, String newPassword) async {
    await _api.dio.put('/hr/employees/$userId',
        data: {'password': newPassword});
  }

  /// Ежедневный отчёт по сотруднику: столы, выручка, начисленные проценты.
  /// Сервер: `GET /api/staff/employees/{id}/daily_report`.
  Future<Map<String, dynamic>> dailyReport(int empId,
      {required String dateFrom, required String dateTo}) async {
    final res = await _api.dio.get('/hr/employees/$empId/daily_report',
        queryParameters: {'date_from': dateFrom, 'date_to': dateTo});
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> paySalary(int id,
      {required double amount,
      String? comment,
      String? periodFrom,
      String? periodTo}) async {
    await _api.dio.post('/hr/employees/$id/pay', data: {
      'amount': amount,
      if (comment != null) 'comment': comment,
      if (periodFrom != null) 'period_from': periodFrom,
      if (periodTo != null) 'period_to': periodTo,
    });
  }
}

final staffApiProvider =
    Provider<StaffApi>((ref) => StaffApi(ref.watch(apiClientProvider)));
