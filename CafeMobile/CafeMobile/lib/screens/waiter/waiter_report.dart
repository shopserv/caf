import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/reports_api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/error_view.dart';

/// Мини-отчёт официанта (показывается только если в правах есть
/// `waiter_report_view`). Маршрут уже спрятан в WaiterShell, если права нет.
class WaiterReportScreen extends ConsumerStatefulWidget {
  const WaiterReportScreen({super.key});

  @override
  ConsumerState<WaiterReportScreen> createState() => _WaiterReportScreenState();
}

class _WaiterReportScreenState extends ConsumerState<WaiterReportScreen> {
  DateTime _date = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final fut = ref.watch(_reportProvider(isoDate(_date)));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Мини-отчёт'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today),
            tooltip: 'Выбрать дату',
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime.now().subtract(const Duration(days: 365)),
                lastDate: DateTime.now(),
              );
              if (picked != null) setState(() => _date = picked);
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(_reportProvider(isoDate(_date))),
          ),
        ],
      ),
      body: fut.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            ErrorView(error: e, onRetry: () => ref.invalidate(_reportProvider(isoDate(_date)))),
        data: (sales) => RefreshIndicator(
          onRefresh: () async =>
              ref.invalidate(_reportProvider(isoDate(_date))),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.person,
                            color: AppColors.primary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(sales.waiter, style: AppText.h3),
                            Text(formatDate(_date),
                                style: AppText.muted(context)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              GridView.count(
                shrinkWrap: true,
                crossAxisCount: 2,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.6,
                children: [
                  _MetricTile(
                    icon: Icons.receipt_long,
                    label: 'Закрытых заказов',
                    value: '${sales.closedOrders}',
                  ),
                  _MetricTile(
                    icon: Icons.timer,
                    label: 'Активных',
                    value: '${sales.activeOrders}',
                    color: AppColors.warning,
                  ),
                  _MetricTile(
                    icon: Icons.table_restaurant,
                    label: 'Столы',
                    value: '${sales.tablesServed}',
                    color: AppColors.info,
                  ),
                  _MetricTile(
                    icon: Icons.shopping_basket,
                    label: 'Позиций',
                    value: '${sales.totalItems}',
                  ),
                  _MetricTile(
                    icon: Icons.attach_money,
                    label: 'Выручка',
                    value: formatMoney(sales.revenue),
                    color: AppColors.success,
                  ),
                  _MetricTile(
                    icon: Icons.account_balance_wallet,
                    label: 'В долг',
                    value: formatMoney(sales.debtTotal),
                    color: AppColors.danger,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.info.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline,
                        size: 16, color: AppColors.info),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Подробные отчёты доступны менеджеру/администратору в их интерфейсе.',
                        style: AppText.caption.copyWith(color: AppColors.info),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final _reportProvider = FutureProvider.autoDispose.family((ref, String day) {
  return ref.watch(reportsApiProvider).mySales(date: day);
});

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
    this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: c, size: 22),
            const Spacer(),
            Text(value,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700)),
            Text(label, style: AppText.muted(context)),
          ],
        ),
      ),
    );
  }
}
