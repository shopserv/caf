import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/staff_api.dart';
import '../models/models.dart';

final employeesProvider =
    FutureProvider.autoDispose<List<Employee>>((ref) {
  return ref.watch(staffApiProvider).listEmployees();
});

final positionsProvider = FutureProvider.autoDispose<List<Position>>((ref) {
  return ref.watch(staffApiProvider).listPositions();
});

class EmployeeDashboardQuery {
  const EmployeeDashboardQuery({
    required this.empId,
    required this.from,
    required this.to,
  });
  final int empId;
  final String from;
  final String to;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EmployeeDashboardQuery &&
          empId == other.empId &&
          from == other.from &&
          to == other.to);

  @override
  int get hashCode => Object.hash(empId, from, to);
}

final employeeDashboardProvider = FutureProvider.autoDispose
    .family<EmployeeDashboard, EmployeeDashboardQuery>((ref, q) {
  return ref
      .watch(staffApiProvider)
      .dashboard(q.empId, dateFrom: q.from, dateTo: q.to);
});
