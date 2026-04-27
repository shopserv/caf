import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/staff_api.dart';
import '../../core/format.dart';
import '../../core/models/employee.dart';
import '../../core/theme.dart';
import '../../widgets/error_view.dart';

class ManagerEmployeeDetailScreen extends ConsumerStatefulWidget {
  const ManagerEmployeeDetailScreen({super.key, required this.employeeId});
  final int employeeId;

  @override
  ConsumerState<ManagerEmployeeDetailScreen> createState() =>
      _ManagerEmployeeDetailScreenState();
}

class _ManagerEmployeeDetailScreenState
    extends ConsumerState<ManagerEmployeeDetailScreen> {
  DateTime _from = DateTime.now().subtract(const Duration(days: 30));
  DateTime _to = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final fut = ref.watch(_dailyProvider((
      employeeId: widget.employeeId,
      from: isoDate(_from),
      to: isoDate(_to),
    )));
    final salary = ref.watch(employeeSalaryProvider(widget.employeeId));
    final summary = ref.watch(employeesSummaryProvider);

    final empRow = summary.maybeWhen(
      data: (rows) => rows.where((r) => r.id == widget.employeeId).firstOrNull,
      orElse: () => null,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(empRow?.fullName ?? 'Сотрудник'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.payments_outlined),
        label: const Text('Выплата'),
        onPressed: () => _showPaymentSheet(empRow),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
        children: [
          if (empRow != null) _EmployeeHeaderCard(row: empRow),
          const SizedBox(height: 8),
          salary.when(
            loading: () => const Card(
              child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator())),
            ),
            error: (e, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ErrorView(
                    error: e,
                    onRetry: () =>
                        ref.invalidate(employeeSalaryProvider(widget.employeeId))),
              ),
            ),
            data: (data) => _SalaryCard(data: data),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Отработанные дни', style: AppText.h3),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: Text('${formatDate(_from)} — ${formatDate(_to)}'),
                          onPressed: () async {
                            final p = await showDateRangePicker(
                              context: context,
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now(),
                              initialDateRange:
                                  DateTimeRange(start: _from, end: _to),
                            );
                            if (p != null) {
                              setState(() {
                                _from = p.start;
                                _to = p.end;
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          fut.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(12),
              child: ErrorView(error: e, onRetry: () {}),
            ),
            data: (days) {
              if (days.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                      child: Text('Нет смен за выбранный период',
                          style: AppText.muted(context))),
                );
              }
              final totalSales =
                  days.fold<double>(0, (a, d) => a + d.totalSales);
              final totalEarned = days.fold<double>(
                  0, (a, d) => a + d.earnedServicePercent + d.earnedSalesPercent);
              return Column(
                children: [
                  Card(
                    margin: const EdgeInsets.fromLTRB(0, 4, 0, 8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          _MiniStat(label: 'Дней', value: '${days.length}'),
                          const _MiniSep(),
                          _MiniStat(
                              label: 'Выручка',
                              value: formatMoney(totalSales)),
                          const _MiniSep(),
                          _MiniStat(
                              label: 'Начислено',
                              value: formatMoney(totalEarned)),
                        ],
                      ),
                    ),
                  ),
                  for (final d in days) _DayCard(report: d),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showPaymentSheet(EmployeeSummaryRow? empRow) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.account_balance_wallet_outlined,
                  color: AppColors.primary),
              title: const Text('Выплатить зарплату'),
              subtitle: const Text('из заработанного баланса'),
              onTap: () => Navigator.pop(ctx, 'salary'),
            ),
            ListTile(
              leading: const Icon(Icons.savings_outlined),
              title: const Text('Выдать аванс'),
              subtitle: const Text('в счёт будущей зарплаты'),
              onTap: () => Navigator.pop(ctx, 'advance'),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.star_outline, color: Colors.amber),
              title: const Text('Премия'),
              onTap: () => Navigator.pop(ctx, 'bonus'),
            ),
            ListTile(
              leading: const Icon(Icons.warning_amber, color: AppColors.danger),
              title: const Text('Штраф'),
              onTap: () => Navigator.pop(ctx, 'penalty'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    await _showAmountDialog(action, empRow);
  }

  Future<void> _showAmountDialog(String type, EmployeeSummaryRow? empRow) async {
    final amountCtrl = TextEditingController();
    final commentCtrl = TextEditingController();
    final title = switch (type) {
      'salary' => 'Выплата зарплаты',
      'advance' => 'Выдача аванса',
      'bonus' => 'Премия',
      'penalty' => 'Штраф',
      _ => 'Транзакция',
    };
    final hint = switch (type) {
      'salary' =>
        'Из заработанного: ${formatMoney(empRow?.balance ?? 0)}',
      'advance' => 'Аванс уменьшит баланс при выплате',
      _ => null,
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Сумма',
                helperText: hint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: commentCtrl,
              decoration: const InputDecoration(
                labelText: 'Комментарий (необязательно)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Подтвердить')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final amount =
        double.tryParse(amountCtrl.text.trim().replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      _toast('Введите положительную сумму');
      return;
    }
    final comment = commentCtrl.text.trim().isEmpty ? null : commentCtrl.text.trim();
    final api = ref.read(staffApiProvider);
    try {
      switch (type) {
        case 'salary':
          await api.paySalary(
              employeeId: widget.employeeId,
              amount: amount,
              comment: comment);
          break;
        case 'advance':
          await api.giveAdvance(
              employeeId: widget.employeeId,
              amount: amount,
              comment: comment);
          break;
        case 'bonus':
          await api.bonus(
              employeeId: widget.employeeId,
              amount: amount,
              comment: comment);
          break;
        case 'penalty':
          await api.penalty(
              employeeId: widget.employeeId,
              amount: amount,
              comment: comment);
          break;
      }
      if (!mounted) return;
      _toast('Готово: $title — ${formatMoney(amount)}');
      ref.invalidate(employeeSalaryProvider(widget.employeeId));
      ref.invalidate(employeesSummaryProvider);
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? '${(e.response!.data as Map)['detail'] ?? e.message}'
          : e.message ?? 'Ошибка';
      _toast(msg);
    } catch (e) {
      _toast('$e');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }
}

final _dailyProvider = FutureProvider.autoDispose.family<
    List<WaiterDailyReport>,
    ({int employeeId, String from, String to})>((ref, p) {
  return ref.watch(staffApiProvider).dailyReport(
        employeeId: p.employeeId,
        dateFrom: p.from,
        dateTo: p.to,
      );
});

class _EmployeeHeaderCard extends StatelessWidget {
  const _EmployeeHeaderCard({required this.row});
  final EmployeeSummaryRow row;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.primary.withValues(alpha: 0.15),
              child: Text(_initials(row.fullName),
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(row.fullName,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    [
                      row.positionName ?? row.role ?? 'Сотрудник',
                      if (row.phone != null && row.phone!.isNotEmpty)
                        row.phone!,
                    ].join(' · '),
                    style: AppText.muted(context),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.circle,
                          size: 8,
                          color: row.isOnline
                              ? AppColors.success
                              : Colors.grey),
                      const SizedBox(width: 4),
                      Text(row.isOnline ? 'Онлайн' : 'Не в сети',
                          style: AppText.caption),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.take(1).toString().toUpperCase();
    return (parts[0].characters.take(1).toString() +
            parts[1].characters.take(1).toString())
        .toUpperCase();
  }
}

class _SalaryCard extends StatelessWidget {
  const _SalaryCard({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    double n(String k) => (data[k] as num?)?.toDouble() ?? 0;
    final base = n('base_salary');
    // Раскладываем бонусы по типам компонент: продажи / сервис / ручные.
    double salesPct = 0;
    double servicePct = 0;
    final comps = (data['components'] as List?) ?? const [];
    for (final c in comps) {
      if (c is Map) {
        final amt = (c['amount'] as num?)?.toDouble() ?? 0;
        switch (c['type']) {
          case 'sales_percent':
            salesPct += amt;
            break;
          case 'service_percent':
            servicePct += amt;
            break;
        }
      }
    }
    final bonusManual = n('bonus_manual');
    final penalty = n('penalty');
    final earned = n('total_earned');
    final paid = n('paid');
    final advance = n('advance');
    // Сервер отдаёт `final_salary` как остаток к выплате с учётом аванса
    // и штрафов; для UI это и есть «к выплате».
    final balance = (data['final_salary'] as num?)?.toDouble() ?? n('balance');
    final daysWorked = (data['worked_days'] as num?)?.toInt() ??
        (data['days_worked'] as num?)?.toInt();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.account_balance_wallet_outlined,
                    color: AppColors.primary),
                const SizedBox(width: 8),
                Text('ЗП за текущий месяц', style: AppText.h3),
                const Spacer(),
                if (daysWorked != null)
                  Text('$daysWorked дн.',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary)),
              ],
            ),
            const SizedBox(height: 10),
            if (base != 0) _row(context, 'Оклад', base),
            if (salesPct != 0) _row(context, '% от продаж', salesPct),
            if (servicePct != 0) _row(context, 'Сервисный сбор', servicePct),
            if (bonusManual != 0) _row(context, 'Премии (ручные)', bonusManual),
            if (penalty != 0) _row(context, 'Штрафы', -penalty),
            const Divider(height: 16),
            _row(context, 'Начислено', earned, bold: true),
            _row(context, 'Выплачено', paid),
            if (advance != 0) _row(context, 'Аванс', advance),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: balance >= 0
                    ? AppColors.success.withValues(alpha: 0.1)
                    : AppColors.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Text(balance >= 0 ? 'К выплате' : 'Сотрудник должен',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Text(
                    formatMoney(balance.abs()),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: balance >= 0
                          ? AppColors.success
                          : AppColors.danger,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext ctx, String k, double v, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(k, style: AppText.muted(ctx))),
          Text(formatMoney(v),
              style: TextStyle(
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500)),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 14)),
            ),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption),
          ],
        ),
      );
}

class _MiniSep extends StatelessWidget {
  const _MiniSep();
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 28, color: Colors.black12);
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.report});
  final WaiterDailyReport report;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(report.date,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                Text(formatMoney(report.totalSales),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                _Pill(
                    icon: Icons.table_restaurant,
                    label: '${report.tablesCount} стол.'),
                _Pill(
                    icon: Icons.receipt_long,
                    label: '${report.orders.length} зак.'),
                if (report.earnedSalesPercent > 0)
                  _Pill(
                      icon: Icons.percent,
                      label:
                          '${formatMoney(report.earnedSalesPercent)} %продаж'),
                if (report.earnedServicePercent > 0)
                  _Pill(
                      icon: Icons.room_service,
                      label:
                          '${formatMoney(report.earnedServicePercent)} сервис'),
              ],
            ),
            if (report.orders.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 6),
              for (final o in report.orders.take(8))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Text('№${o.orderNumber}',
                          style: const TextStyle(fontWeight: FontWeight.w500)),
                      const SizedBox(width: 8),
                      if (o.table != null)
                        Text('Стол ${o.table}',
                            style: AppText.muted(context)),
                      const Spacer(),
                      Text(formatMoney(o.total)),
                    ],
                  ),
                ),
              if (report.orders.length > 8)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('и ещё ${report.orders.length - 8}…',
                      style: AppText.muted(context)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.textSecondaryOf(context)),
        const SizedBox(width: 4),
        Text(label, style: AppText.caption),
      ],
    );
  }
}

extension _IterableFirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
