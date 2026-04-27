class EmployeeShort {
  const EmployeeShort({
    required this.id,
    required this.fullName,
    required this.role,
    this.positionName,
    this.isActive = true,
  });

  final int id;
  final String fullName;
  final String role;
  final String? positionName;
  final bool isActive;

  factory EmployeeShort.fromJson(Map<String, dynamic> j) => EmployeeShort(
        id: j['id'] as int,
        fullName: j['full_name'] as String? ?? '',
        role: j['role'] as String? ?? '',
        positionName: j['position_name'] as String?,
        isActive: j['is_active'] as bool? ?? true,
      );
}

class EmployeeSummaryRow {
  const EmployeeSummaryRow({
    required this.id,
    required this.fullName,
    required this.balance,
    required this.earned,
    required this.paid,
    this.positionName,
    this.role,
    this.phone,
    this.isActive = true,
    this.isOnline = false,
  });

  final int id;
  final String fullName;
  final double balance;
  final double earned;
  final double paid;
  final String? positionName;
  final String? role;
  final String? phone;
  final bool isActive;
  final bool isOnline;

  factory EmployeeSummaryRow.fromJson(Map<String, dynamic> j) =>
      EmployeeSummaryRow(
        id: j['id'] as int,
        fullName: j['full_name'] as String? ?? '',
        balance: (j['balance'] as num?)?.toDouble() ?? 0,
        earned: (j['earned'] as num?)?.toDouble() ?? 0,
        paid: (j['paid'] as num?)?.toDouble() ?? 0,
        positionName: j['position_name'] as String?,
        role: j['role'] as String?,
        phone: j['phone'] as String?,
        isActive: j['is_active'] as bool? ?? true,
        isOnline: j['is_online'] as bool? ?? false,
      );
}

class WaiterDailyReport {
  const WaiterDailyReport({
    required this.date,
    required this.tablesCount,
    required this.totalSales,
    required this.earnedSalesPercent,
    required this.earnedServicePercent,
    required this.orders,
  });

  final String date;
  final int tablesCount;
  final double totalSales;
  final double earnedSalesPercent;
  final double earnedServicePercent;
  final List<WaiterDailyOrder> orders;

  factory WaiterDailyReport.fromJson(Map<String, dynamic> j) =>
      WaiterDailyReport(
        date: j['date'] as String? ?? '',
        tablesCount: j['tables_count'] as int? ?? 0,
        totalSales: (j['total_sales'] as num?)?.toDouble() ?? 0,
        earnedSalesPercent:
            (j['earned_sales_percent'] as num?)?.toDouble() ?? 0,
        earnedServicePercent:
            (j['earned_service_percent'] as num?)?.toDouble() ?? 0,
        orders: ((j['orders'] as List?) ?? const [])
            .map((e) => WaiterDailyOrder.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class WaiterDailyOrder {
  const WaiterDailyOrder({
    required this.orderNumber,
    required this.total,
    this.table,
  });

  final int orderNumber;
  final int? table;
  final double total;

  factory WaiterDailyOrder.fromJson(Map<String, dynamic> j) =>
      WaiterDailyOrder(
        orderNumber: j['order_number'] as int? ?? 0,
        table: j['table'] as int?,
        total: (j['total'] as num?)?.toDouble() ?? 0,
      );
}

class MyWaiterSales {
  const MyWaiterSales({
    required this.date,
    required this.waiter,
    required this.closedOrders,
    required this.activeOrders,
    required this.revenue,
    required this.debtTotal,
    required this.tablesServed,
    required this.totalItems,
  });

  final String date;
  final String waiter;
  final int closedOrders;
  final int activeOrders;
  final double revenue;
  final double debtTotal;
  final int tablesServed;
  final int totalItems;

  factory MyWaiterSales.fromJson(Map<String, dynamic> j) => MyWaiterSales(
        date: j['date'] as String? ?? '',
        waiter: j['waiter'] as String? ?? '',
        closedOrders: j['closed_orders'] as int? ?? 0,
        activeOrders: j['active_orders'] as int? ?? 0,
        revenue: (j['revenue'] as num?)?.toDouble() ?? 0,
        debtTotal: (j['debt_total'] as num?)?.toDouble() ?? 0,
        tablesServed: j['tables_served'] as int? ?? 0,
        totalItems: j['total_items'] as int? ?? 0,
      );
}
