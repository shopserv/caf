import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/models/models.dart';
import '../../core/pdf_export.dart';
import '../../core/providers/reports_providers.dart';
import '../../core/theme.dart';
import '../../widgets/skeleton.dart';

class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key});

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late DateTime _day;
  late DateTime _from;
  late DateTime _to;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    final now = DateTime.now();
    _day = DateTime(now.year, now.month, now.day);
    _from = now.subtract(const Duration(days: 6));
    _to = now;
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _exportPdf(WidgetRef ref) async {
    try {
      if (_tabs.index == 0) {
        final r = await ref.read(dayReportProvider(_fmtDay(_day)).future);
        await PdfExport.printDayReport(r: r);
      } else {
        final p = ReportPeriod(from: _fmtDay(_from), to: _fmtDay(_to));
        final exp = await ref.read(expensesReportProvider(p).future);
        final emps =
            await ref.read(employeesSummaryProvider(p).future);
        await PdfExport.printPeriodReport(
          from: _fmtDay(_from),
          to: _fmtDay(_to),
          expenses: exp,
          employees: emps,
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка PDF: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Отчёты'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'День'),
            Tab(text: 'Период'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'PDF',
            onPressed: () => _exportPdf(ref),
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
          IconButton(
            tooltip: 'Обновить',
            onPressed: () {
              ref.invalidate(dayReportProvider(_fmtDay(_day)));
              final p = ReportPeriod(from: _fmtDay(_from), to: _fmtDay(_to));
              ref.invalidate(expensesReportProvider(p));
              ref.invalidate(employeesSummaryProvider(p));
            },
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _DayTab(
            day: _day,
            onPickDay: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _day,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 1)),
                locale: const Locale('ru'),
              );
              if (picked != null) setState(() => _day = picked);
            },
          ),
          _PeriodTab(
            from: _from,
            to: _to,
            onPickFrom: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _from,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 1)),
                locale: const Locale('ru'),
              );
              if (picked == null) return;
              setState(() {
                _from = picked;
                if (_to.isBefore(_from)) _to = _from;
              });
            },
            onPickTo: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _to,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 1)),
                locale: const Locale('ru'),
              );
              if (picked == null) return;
              setState(() {
                _to = picked;
                if (_from.isAfter(_to)) _from = _to;
              });
            },
          ),
        ],
      ),
    );
  }
}

// ── Day tab ──────────────────────────────────────────────────
class _DayTab extends ConsumerWidget {
  const _DayTab({required this.day, required this.onPickDay});
  final DateTime day;
  final VoidCallback onPickDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = _fmtDay(day);
    final async = ref.watch(dayReportProvider(key));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(children: [
            OutlinedButton.icon(
              onPressed: onPickDay,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(DateFormat('EEEE, d MMM y', 'ru').format(day)),
            ),
          ]),
        ),
        Expanded(
          child: async.when(
            skipLoadingOnReload: true,
            loading: () => const ListSkeleton(),
            error: (err, _) => _ErrorState(
              error: '$err',
              onRetry: () => ref.invalidate(dayReportProvider(key)),
            ),
            data: (r) => _DayBody(r: r),
          ),
        ),
      ],
    );
  }
}

class _DayBody extends StatelessWidget {
  const _DayBody({required this.r});
  final DayReport r;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _metricsGrid(),
        const SizedBox(height: 12),
        _paymentsCard(),
        const SizedBox(height: 12),
        _waitersCard(),
        const SizedBox(height: 12),
        _topDishesCard(),
      ],
    );
  }

  Widget _metricsGrid() => LayoutBuilder(builder: (context, bc) {
        final w = bc.maxWidth;
        final cols = w > 900 ? 4 : (w > 600 ? 2 : 1);
        final items = [
          _tile('Выручка', formatMoney(r.totalRevenue), AppColors.success),
          _tile('Чистая прибыль', formatMoney(r.netProfit),
              r.netProfit >= 0 ? AppColors.success : AppColors.danger),
          _tile('Средний чек', formatMoney(r.avgCheck), AppColors.info),
          _tile('Всего заказов', '${r.ordersCount}',
              AppColors.textPrimaryOf(context),
              subtitle: 'активных: ${r.activeOrders}'),
          _tile('В долг', formatMoney(r.totalDebt), AppColors.warning),
          _tile('Скидки', formatMoney(r.totalDiscounts),
              AppColors.textSecondary),
          _tile('Сервисный сбор', formatMoney(r.serviceFeeTotal),
              AppColors.info),
          _tile('Расходы', formatMoney(r.totalExpenses), AppColors.danger),
        ];
        return GridView.count(
          crossAxisCount: cols,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.4,
          children: items,
        );
      });

  Widget _tile(String label, String value, Color color, {String? subtitle}) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: AppTextStyles.caption),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: color)),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle, style: AppTextStyles.caption),
                ),
            ],
          ),
        ),
      );

  Widget _paymentsCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('По способам оплаты', style: AppTextStyles.h3),
              const SizedBox(height: 6),
              _pmtRow('Наличные', r.cash),
              _pmtRow('Карта', r.card),
              _pmtRow('Перевод', r.transfer),
              const Divider(),
              Row(children: [
                const Expanded(
                    child: Text('Заказов в зале',
                        style: AppTextStyles.bodyMuted)),
                Text('${r.dineCount}', style: AppTextStyles.body),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                const Expanded(
                    child: Text('Навынос', style: AppTextStyles.bodyMuted)),
                Text('${r.takeawayCount}', style: AppTextStyles.body),
              ]),
            ],
          ),
        ),
      );

  Widget _pmtRow(String label, double v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppTextStyles.body)),
            Text(formatMoney(v),
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Widget _waitersCard() {
    if (r.byWaiter.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('По официантам', style: AppTextStyles.h3),
            const SizedBox(height: 6),
            ...r.byWaiter.map((w) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(child: Text(w.name, style: AppTextStyles.body)),
                      Text('${w.orders} зак.',
                          style: AppTextStyles.bodyMuted),
                      const SizedBox(width: 12),
                      Text(formatMoney(w.revenue),
                          style:
                              const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _topDishesCard() {
    if (r.topDishes.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Топ-10 блюд', style: AppTextStyles.h3),
            const SizedBox(height: 6),
            ...r.topDishes.take(10).map((d) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(child: Text(d.name, style: AppTextStyles.body)),
                      Text('×${_fmtCount(d.count)}',
                          style:
                              const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }
}

// ── Period tab ──────────────────────────────────────────────
class _PeriodTab extends ConsumerWidget {
  const _PeriodTab({
    required this.from,
    required this.to,
    required this.onPickFrom,
    required this.onPickTo,
  });

  final DateTime from;
  final DateTime to;
  final VoidCallback onPickFrom;
  final VoidCallback onPickTo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ReportPeriod(from: _fmtDay(from), to: _fmtDay(to));
    final expAsync = ref.watch(expensesReportProvider(period));
    final empsAsync = ref.watch(employeesSummaryProvider(period));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: onPickFrom,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text('С: ${_fmtDay(from)}'),
            ),
            OutlinedButton.icon(
              onPressed: onPickTo,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text('По: ${_fmtDay(to)}'),
            ),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Раньше тут стоял AnimatedSwitcher, но в связке с
              // ListView и одинаковыми runtimeType дочерних виджетов
              // (Card → Card) он ронял рендер с
              // ``RenderObject._owner != null`` при смене данных
              // через провайдер. Убрали: переключение мгновенное,
              // зато стабильное.
              expAsync.when(
                skipLoadingOnReload: true,
                loading: () => const _ExpensesSkeleton(),
                error: (err, _) => _ErrorState(
                  error: '$err',
                  onRetry: () =>
                      ref.invalidate(expensesReportProvider(period)),
                ),
                data: _expensesCard,
              ),
              const SizedBox(height: 12),
              empsAsync.when(
                skipLoadingOnReload: true,
                loading: () => const ListSkeleton(count: 4),
                error: (err, _) => _ErrorState(
                  error: '$err',
                  onRetry: () =>
                      ref.invalidate(employeesSummaryProvider(period)),
                ),
                data: _employeesCard,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _expensesCard(ExpensesReport e) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Расходы за период', style: AppTextStyles.h3),
            const SizedBox(height: 8),
            _row('Зарплаты', e.salary),
            _row('Авансы', e.advance),
            _row('Премии', e.bonus),
            _row('Штрафы', e.penalty),
            const Divider(),
            _row('Итого', e.totalExpense, bold: true, color: AppColors.danger),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, double v, {bool bold = false, Color? color}) =>
      Builder(builder: (ctx) {
        final onSurface = AppColors.textPrimaryOf(ctx);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(label,
                    style: bold
                        ? TextStyle(
                            fontWeight: FontWeight.w700,
                            color: onSurface)
                        : AppTextStyles.body.copyWith(color: onSurface)),
              ),
              Text(formatMoney(v),
                  style: TextStyle(
                      fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                      color: color ?? onSurface)),
            ],
          ),
        );
      });

  Widget _employeesCard(List<EmployeeSummary> rows) {
    if (rows.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Center(
            child: Text('Нет данных за период', style: AppTextStyles.bodyMuted),
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Сводка по сотрудникам', style: AppTextStyles.h3),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Имя')),
                  DataColumn(label: Text('Заказы'), numeric: true),
                  DataColumn(label: Text('Столов'), numeric: true),
                  DataColumn(label: Text('Выручка'), numeric: true),
                  DataColumn(label: Text('Начислено'), numeric: true),
                  DataColumn(label: Text('Аванс'), numeric: true),
                  DataColumn(label: Text('Выплачено'), numeric: true),
                  DataColumn(label: Text('Остаток'), numeric: true),
                ],
                rows: rows
                    .map((r) => DataRow(cells: [
                          DataCell(Text(r.name)),
                          DataCell(Text('${r.ordersCount}')),
                          DataCell(Text('${r.tablesServed}')),
                          DataCell(Text(formatMoney(r.revenue))),
                          DataCell(Text(formatMoney(r.earned))),
                          DataCell(Text(formatMoney(r.advance))),
                          DataCell(Text(formatMoney(r.paid))),
                          DataCell(Text(
                            formatMoney(r.balance),
                            style: TextStyle(
                                color: r.balance >= 0
                                    ? AppColors.success
                                    : AppColors.danger,
                                fontWeight: FontWeight.w600),
                          )),
                        ]))
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpensesSkeleton extends StatelessWidget {
  const _ExpensesSkeleton();
  @override
  Widget build(BuildContext context) => const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Skeleton(width: 180, height: 20, radius: 4),
              SizedBox(height: 14),
              Skeleton(width: double.infinity, height: 14),
              SizedBox(height: 10),
              Skeleton(width: double.infinity, height: 14),
              SizedBox(height: 10),
              Skeleton(width: double.infinity, height: 14),
            ],
          ),
        ),
      );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.error, required this.onRetry});
  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  size: 40, color: AppColors.danger),
              const SizedBox(height: 8),
              Text(error,
                  style: AppTextStyles.bodyMuted,
                  textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
}

String _fmtDay(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String _fmtCount(double c) {
  if (c == c.roundToDouble()) return c.toInt().toString();
  return c.toStringAsFixed(1);
}
