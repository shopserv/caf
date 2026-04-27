import 'money.dart';

class WaiterStats {
  const WaiterStats({
    required this.name,
    required this.orders,
    required this.revenue,
  });
  final String name;
  final int orders;
  final Money revenue;

  factory WaiterStats.fromJson(Map<String, dynamic> j) => WaiterStats(
        name: j['name'] as String? ?? '—',
        orders: j['orders'] as int? ?? 0,
        revenue: (j['revenue'] as num?)?.toDouble() ?? 0,
      );
}

class TopDish {
  const TopDish({
    required this.name,
    required this.category,
    required this.count,
  });
  final String name;
  final String category;
  final double count;

  factory TopDish.fromJson(Map<String, dynamic> j) => TopDish(
        name: j['name'] as String? ?? '—',
        category: j['category'] as String? ?? '',
        count: (j['count'] as num?)?.toDouble() ?? 0,
      );
}

class DayReport {
  const DayReport({
    required this.date,
    required this.ordersCount,
    required this.totalOrders,
    required this.activeOrders,
    required this.dineCount,
    required this.takeawayCount,
    required this.totalRevenue,
    required this.grossRevenue,
    required this.serviceFeeTotal,
    required this.totalDebt,
    required this.totalFree,
    required this.totalDiscounts,
    required this.grandTotal,
    required this.avgCheck,
    required this.cash,
    required this.card,
    required this.transfer,
    required this.totalExpenses,
    required this.netProfit,
    required this.byWaiter,
    required this.topDishes,
  });

  final String date;
  final int ordersCount;
  final int totalOrders;
  final int activeOrders;
  final int dineCount;
  final int takeawayCount;
  final Money totalRevenue;
  final Money grossRevenue;
  final Money serviceFeeTotal;
  final Money totalDebt;
  final Money totalFree;
  final Money totalDiscounts;
  final Money grandTotal;
  final Money avgCheck;
  final Money cash;
  final Money card;
  final Money transfer;
  final Money totalExpenses;
  final Money netProfit;
  final List<WaiterStats> byWaiter;
  final List<TopDish> topDishes;

  factory DayReport.fromJson(Map<String, dynamic> j) => DayReport(
        date: j['date'] as String? ?? '',
        ordersCount: j['orders_count'] as int? ?? 0,
        totalOrders: j['total_orders'] as int? ?? 0,
        activeOrders: j['active_orders'] as int? ?? 0,
        dineCount: j['dine_count'] as int? ?? 0,
        takeawayCount: j['takeaway_count'] as int? ?? 0,
        totalRevenue: (j['total_revenue'] as num?)?.toDouble() ?? 0,
        grossRevenue: (j['gross_revenue'] as num?)?.toDouble() ?? 0,
        serviceFeeTotal: (j['service_fee_total'] as num?)?.toDouble() ?? 0,
        totalDebt: (j['total_debt'] as num?)?.toDouble() ?? 0,
        totalFree: (j['total_free'] as num?)?.toDouble() ?? 0,
        totalDiscounts: (j['total_discounts'] as num?)?.toDouble() ?? 0,
        grandTotal: (j['grand_total'] as num?)?.toDouble() ?? 0,
        avgCheck: (j['avg_check'] as num?)?.toDouble() ?? 0,
        cash: (j['cash'] as num?)?.toDouble() ?? 0,
        card: (j['card'] as num?)?.toDouble() ?? 0,
        transfer: (j['transfer'] as num?)?.toDouble() ?? 0,
        totalExpenses: (j['total_expenses'] as num?)?.toDouble() ?? 0,
        netProfit: (j['net_profit'] as num?)?.toDouble() ?? 0,
        byWaiter: ((j['by_waiter'] as List?) ?? const [])
            .map((e) => WaiterStats.fromJson(e as Map<String, dynamic>))
            .toList(),
        topDishes: ((j['top_dishes'] as List?) ?? const [])
            .map((e) => TopDish.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class ExpensesReport {
  const ExpensesReport({
    required this.totalExpense,
    required this.salary,
    required this.advance,
    required this.bonus,
    required this.penalty,
  });

  final Money totalExpense;
  final Money salary;
  final Money advance;
  final Money bonus;
  final Money penalty;

  factory ExpensesReport.fromJson(Map<String, dynamic> j) => ExpensesReport(
        totalExpense: (j['total_expense'] as num?)?.toDouble() ?? 0,
        salary: (j['salary'] as num?)?.toDouble() ?? 0,
        advance: (j['advance'] as num?)?.toDouble() ?? 0,
        bonus: (j['bonus'] as num?)?.toDouble() ?? 0,
        penalty: (j['penalty'] as num?)?.toDouble() ?? 0,
      );
}

class EmployeeSummary {
  const EmployeeSummary({
    required this.employeeId,
    required this.name,
    required this.ordersCount,
    required this.tablesServed,
    required this.revenue,
    required this.earned,
    required this.advance,
    required this.paid,
    required this.balance,
  });

  final int employeeId;
  final String name;
  final int ordersCount;
  final int tablesServed;
  final Money revenue;
  final Money earned;
  final Money advance;
  final Money paid;
  final Money balance;

  factory EmployeeSummary.fromJson(Map<String, dynamic> j) => EmployeeSummary(
        employeeId: j['employee_id'] as int? ?? 0,
        name: j['name'] as String? ?? '',
        ordersCount: j['orders_count'] as int? ?? 0,
        tablesServed: j['tables_served'] as int? ?? 0,
        revenue: (j['revenue'] as num?)?.toDouble() ?? 0,
        earned: (j['earned'] as num?)?.toDouble() ?? 0,
        advance: (j['advance'] as num?)?.toDouble() ?? 0,
        paid: (j['paid'] as num?)?.toDouble() ?? 0,
        balance: (j['balance'] as num?)?.toDouble() ?? 0,
      );
}
