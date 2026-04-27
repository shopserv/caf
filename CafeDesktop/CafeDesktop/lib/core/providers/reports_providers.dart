import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/reports_api.dart';
import '../models/models.dart';

final dayReportProvider =
    FutureProvider.autoDispose.family<DayReport, String>((ref, day) {
  return ref.watch(reportsApiProvider).day(date: day);
});

class ReportPeriod {
  const ReportPeriod({required this.from, required this.to});
  final String from;
  final String to;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReportPeriod && other.from == from && other.to == to);

  @override
  int get hashCode => Object.hash(from, to);
}

final expensesReportProvider = FutureProvider.autoDispose
    .family<ExpensesReport, ReportPeriod>((ref, p) {
  return ref
      .watch(reportsApiProvider)
      .expenses(dateFrom: p.from, dateTo: p.to);
});

final employeesSummaryProvider = FutureProvider.autoDispose
    .family<List<EmployeeSummary>, ReportPeriod>((ref, p) {
  return ref
      .watch(reportsApiProvider)
      .employees(dateFrom: p.from, dateTo: p.to);
});
