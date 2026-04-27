import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/finance_api.dart';
import '../models/models.dart';

/// Иммутабельный фильтр для P&L / cashflow — от даты до даты включительно.
class FinancePeriod {
  const FinancePeriod({required this.from, required this.to});
  final String from;
  final String to;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FinancePeriod && other.from == from && other.to == to);

  @override
  int get hashCode => Object.hash(from, to);
}

final pnlProvider =
    FutureProvider.autoDispose.family<PnlReport, FinancePeriod>((ref, p) {
  return ref.watch(financeApiProvider).pnl(dateFrom: p.from, dateTo: p.to);
});

final cashflowProvider =
    FutureProvider.autoDispose.family<CashflowReport, FinancePeriod>((ref, p) {
  return ref.watch(financeApiProvider).cashflow(dateFrom: p.from, dateTo: p.to);
});
