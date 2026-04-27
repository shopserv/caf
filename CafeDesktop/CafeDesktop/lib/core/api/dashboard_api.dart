import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/models.dart';

/// Снимок дашборда: GET /api/report/dashboard.
/// Сервер за один запрос отдаёт KPI, активные заказы, столы+залы и долги.
class DashboardSnapshot {
  const DashboardSnapshot({
    required this.date,
    required this.ordersCount,
    required this.activeOrdersCount,
    required this.totalRevenue,
    required this.totalDebt,
    required this.totalDiscounts,
    required this.grandTotal,
    required this.avgCheck,
    required this.cash,
    required this.card,
    required this.transfer,
    required this.totalExpenses,
    required this.netProfit,
    required this.activeOrders,
    required this.tables,
    required this.halls,
    required this.clientDebtTotal,
    required this.supplierDebtTotal,
    required this.cashboxOpen,
    this.cashboxOpenedBy,
  });

  final String date;
  final int ordersCount;
  final int activeOrdersCount;
  final Money totalRevenue;
  final Money totalDebt;
  final Money totalDiscounts;
  final Money grandTotal;
  final Money avgCheck;
  final Money cash;
  final Money card;
  final Money transfer;
  final Money totalExpenses;
  final Money netProfit;
  final List<OrderDTO> activeOrders;
  final List<TableInfo> tables;
  final List<HallInfo> halls;
  final Money clientDebtTotal;
  final Money supplierDebtTotal;
  final bool cashboxOpen;
  final String? cashboxOpenedBy;

  factory DashboardSnapshot.fromJson(Map<String, dynamic> j) {
    final report = (j['report'] as Map?) ?? const {};
    final debts = (j['debts'] as Map?) ?? const {};
    final cashbox = (j['cashbox'] as Map?) ?? const {};

    Money money(Object? v) => (v as num?)?.toDouble() ?? 0;

    return DashboardSnapshot(
      date: report['date'] as String? ?? '',
      ordersCount: report['orders_count'] as int? ?? 0,
      activeOrdersCount: report['active_orders'] as int? ?? 0,
      totalRevenue: money(report['total_revenue']),
      totalDebt: money(report['total_debt']),
      totalDiscounts: money(report['total_discounts']),
      grandTotal: money(report['grand_total']),
      avgCheck: money(report['avg_check']),
      cash: money(report['cash']),
      card: money(report['card']),
      transfer: money(report['transfer']),
      totalExpenses: money(report['total_expenses']),
      netProfit: money(report['net_profit']),
      activeOrders: ((j['orders'] as List?) ?? const [])
          .map((e) => OrderDTO.fromJson(e as Map<String, dynamic>))
          .toList(),
      tables: ((j['tables'] as List?) ?? const [])
          .map((e) => TableInfo.fromJson(e as Map<String, dynamic>))
          .toList(),
      halls: ((j['halls'] as List?) ?? const [])
          .map((e) => HallInfo.fromJson(e as Map<String, dynamic>))
          .toList(),
      clientDebtTotal: money(debts['client_total']),
      supplierDebtTotal: money(debts['supplier_total']),
      cashboxOpen: cashbox['is_open'] as bool? ?? false,
      cashboxOpenedBy: cashbox['opened_by'] as String?,
    );
  }
}

class DashboardApi {
  DashboardApi(this._api);
  final ApiClient _api;

  Future<DashboardSnapshot> fetch() async {
    final res = await _api.dio.get('/report/dashboard');
    return DashboardSnapshot.fromJson(res.data as Map<String, dynamic>);
  }
}

final dashboardApiProvider = Provider<DashboardApi>(
  (ref) => DashboardApi(ref.watch(apiClientProvider)),
);
