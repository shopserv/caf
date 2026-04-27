import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/debts_api.dart';
import '../models/models.dart';
import '../ws.dart';
import 'live_refresh.dart';

void _bindDebts(Ref ref) {
  bindLiveRefresh(
    ref,
    events: {WsEvents.debtsChanged, WsEvents.orderPaid},
    onEvent: (_) => ref.invalidateSelf(),
  );
}

final debtsSummaryProvider = FutureProvider.autoDispose<DebtsSummary>((ref) {
  _bindDebts(ref);
  return ref.watch(debtsApiProvider).summary();
});

/// Количество клиентов, у которых есть непогашенный долг.
/// Используется в левом навигационном меню для бейджа «Долги».
final clientsWithDebtCountProvider =
    FutureProvider.autoDispose<int>((ref) async {
  _bindDebts(ref);
  final list = await ref.watch(debtsApiProvider).listClients(includePaid: false);
  return list.where((c) => c.remaining > 0).length;
});

final clientDebtsProvider =
    FutureProvider.autoDispose.family<List<ClientDebtAgg>, bool>(
  (ref, includePaid) {
    _bindDebts(ref);
    return ref.watch(debtsApiProvider).listClients(includePaid: includePaid);
  },
);

final clientCardProvider =
    FutureProvider.autoDispose.family<ClientCard, int>((ref, id) {
  _bindDebts(ref);
  return ref.watch(debtsApiProvider).clientCard(id);
});

final supplierDebtsProvider =
    FutureProvider.autoDispose.family<List<SupplierDebtAgg>, bool>(
  (ref, includePaid) {
    _bindDebts(ref);
    return ref.watch(debtsApiProvider).listSuppliers(includePaid: includePaid);
  },
);

final supplierCardProvider =
    FutureProvider.autoDispose.family<SupplierCard, int>((ref, id) {
  _bindDebts(ref);
  return ref.watch(debtsApiProvider).supplierCard(id);
});

final expenseDebtsProvider =
    FutureProvider.autoDispose<List<ExpenseDebt>>((ref) {
  _bindDebts(ref);
  return ref.watch(debtsApiProvider).listExpenseDebts();
});
