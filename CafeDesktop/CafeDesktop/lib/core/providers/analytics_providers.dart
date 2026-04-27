import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../api/reports_api.dart';
import '../models/models.dart';

/// Результат агрегации ежедневных отчётов за период.
class AnalyticsBundle {
  const AnalyticsBundle({
    required this.days,
    required this.totalRevenue,
    required this.totalNetProfit,
    required this.totalOrders,
    required this.totalDebt,
    required this.topDishes,
    required this.topWaiters,
  });

  final List<DayReport> days;
  final double totalRevenue;
  final double totalNetProfit;
  final int totalOrders;
  final double totalDebt;
  final List<MapEntry<String, double>> topDishes;
  final List<MapEntry<String, double>> topWaiters;
}

final analyticsBundleProvider = FutureProvider.autoDispose
    .family<AnalyticsBundle, int>((ref, days) async {
  return _buildBundle(ref, days: days, offsetDays: 0);
});

/// Произвольный диапазон для раздела аналитики. Ключ — (fromIso, toIso).
class AnalyticsRange {
  const AnalyticsRange({required this.from, required this.to});
  final DateTime from;
  final DateTime to;

  int get inclusiveDays =>
      to.difference(from).inDays.abs() + 1;

  @override
  bool operator ==(Object other) =>
      other is AnalyticsRange &&
      other.from.year == from.year &&
      other.from.month == from.month &&
      other.from.day == from.day &&
      other.to.year == to.year &&
      other.to.month == to.month &&
      other.to.day == to.day;

  @override
  int get hashCode => Object.hash(
      from.year, from.month, from.day, to.year, to.month, to.day);
}

final analyticsRangeBundleProvider = FutureProvider.autoDispose
    .family<AnalyticsBundle, AnalyticsRange>((ref, range) async {
  return _buildBundleForRange(ref, from: range.from, to: range.to);
});

Future<AnalyticsBundle> _buildBundleForRange(Ref ref,
    {required DateTime from, required DateTime to}) async {
  final api = ref.watch(reportsApiProvider);
  final fmt = DateFormat('yyyy-MM-dd');
  var cur = DateTime(from.year, from.month, from.day);
  final end = DateTime(to.year, to.month, to.day);
  final futures = <Future<DayReport>>[];
  while (!cur.isAfter(end)) {
    futures.add(api.day(date: fmt.format(cur)));
    cur = cur.add(const Duration(days: 1));
  }
  final reports = await Future.wait(futures);

  double revenue = 0, profit = 0, debt = 0;
  int orders = 0;
  final dishes = <String, double>{};
  final waiters = <String, double>{};
  for (final r in reports) {
    revenue += r.totalRevenue;
    profit += r.netProfit;
    debt += r.totalDebt;
    orders += r.ordersCount;
    for (final d in r.topDishes) {
      dishes[d.name] = (dishes[d.name] ?? 0) + d.count;
    }
    for (final w in r.byWaiter) {
      waiters[w.name] = (waiters[w.name] ?? 0) + w.revenue;
    }
  }

  final topDishes = dishes.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final topWaiters = waiters.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  return AnalyticsBundle(
    days: reports,
    totalRevenue: revenue,
    totalNetProfit: profit,
    totalOrders: orders,
    totalDebt: debt,
    topDishes: topDishes,
    topWaiters: topWaiters,
  );
}

/// То же, но за «предыдущий» период такой же длины.
/// (days=14 и offset=14 → бери 14 дней, заканчивая 14 дней назад)
final analyticsPreviousBundleProvider = FutureProvider.autoDispose
    .family<AnalyticsBundle, int>((ref, days) async {
  return _buildBundle(ref, days: days, offsetDays: days);
});

Future<AnalyticsBundle> _buildBundle(Ref ref,
    {required int days, required int offsetDays}) async {
  final api = ref.watch(reportsApiProvider);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day)
      .subtract(Duration(days: offsetDays));
  final fmt = DateFormat('yyyy-MM-dd');

  final futures = <Future<DayReport>>[];
  for (var i = days - 1; i >= 0; i--) {
    final d = today.subtract(Duration(days: i));
    futures.add(api.day(date: fmt.format(d)));
  }
  final reports = await Future.wait(futures);

  double revenue = 0, profit = 0, debt = 0;
  int orders = 0;
  final dishes = <String, double>{};
  final waiters = <String, double>{};
  for (final r in reports) {
    revenue += r.totalRevenue;
    profit += r.netProfit;
    debt += r.totalDebt;
    orders += r.ordersCount;
    for (final d in r.topDishes) {
      dishes[d.name] = (dishes[d.name] ?? 0) + d.count;
    }
    for (final w in r.byWaiter) {
      waiters[w.name] = (waiters[w.name] ?? 0) + w.revenue;
    }
  }

  final topDishes = dishes.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final topWaiters = waiters.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  return AnalyticsBundle(
    days: reports,
    totalRevenue: revenue,
    totalNetProfit: profit,
    totalOrders: orders,
    totalDebt: debt,
    topDishes: topDishes,
    topWaiters: topWaiters,
  );
}
