import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/models/models.dart';
import '../../core/pdf_export.dart';
import '../../core/providers/analytics_providers.dart';
import '../../core/theme.dart';
import '../../widgets/skeleton.dart';

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  int _days = 14;
  bool _compare = false;
  AnalyticsRange? _customRange;

  bool get _isCustom => _customRange != null;

  @override
  Widget build(BuildContext context) {
    final async = _isCustom
        ? ref.watch(analyticsRangeBundleProvider(_customRange!))
        : ref.watch(analyticsBundleProvider(_days));
    final prev = (!_isCustom && _compare)
        ? ref.watch(analyticsPreviousBundleProvider(_days))
        : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Аналитика'),
        actions: [
          IconButton(
            tooltip: 'PDF',
            onPressed: () => _exportPdf(),
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
          IconButton(
            tooltip: 'Обновить',
            onPressed: () {
              if (_isCustom) {
                ref.invalidate(
                    analyticsRangeBundleProvider(_customRange!));
              } else {
                ref.invalidate(analyticsBundleProvider(_days));
                ref.invalidate(analyticsPreviousBundleProvider(_days));
              }
            },
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final d in const [7, 14, 30, 60, 90])
                ChoiceChip(
                  label: Text('$d дн.'),
                  selected: !_isCustom && _days == d,
                  onSelected: (_) => setState(() {
                    _customRange = null;
                    _days = d;
                  }),
                ),
              ActionChip(
                avatar: const Icon(Icons.date_range_outlined, size: 16),
                label: Text(_isCustom
                    ? '${_fmtShort(_customRange!.from)} – '
                        '${_fmtShort(_customRange!.to)} '
                        '(${_customRange!.inclusiveDays} дн.)'
                    : 'Произвольный…'),
                onPressed: _pickCustomRange,
              ),
              const SizedBox(width: 8),
              if (!_isCustom)
                FilterChip(
                  avatar: const Icon(Icons.compare_arrows, size: 16),
                  label: const Text('Сравнить с прошлым периодом'),
                  selected: _compare,
                  onSelected: (v) => setState(() => _compare = v),
                ),
            ]),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              child: async.when(
                skipLoadingOnReload: true,
          loading: () => const _AnalyticsSkeleton(),
                error: (err, _) => _ErrorState(
                  error: '$err',
                  onRetry: () {
                    if (_isCustom) {
                      ref.invalidate(
                          analyticsRangeBundleProvider(_customRange!));
                    } else {
                      ref.invalidate(analyticsBundleProvider(_days));
                    }
                  },
                ),
                data: (b) => _body(b, prev?.valueOrNull),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: DateTimeRange(
        start: _customRange?.from ??
            now.subtract(const Duration(days: 29)),
        end: _customRange?.to ?? now,
      ),
    );
    if (picked == null) return;
    setState(() {
      _customRange =
          AnalyticsRange(from: picked.start, to: picked.end);
      _compare = false;
    });
  }

  String _fmtShort(DateTime d) => DateFormat('dd.MM.yy').format(d);

  Future<void> _exportPdf() async {
    try {
      final AnalyticsBundle b;
      final int daysN;
      if (_isCustom) {
        b = await ref
            .read(analyticsRangeBundleProvider(_customRange!).future);
        daysN = _customRange!.inclusiveDays;
      } else {
        b = await ref.read(analyticsBundleProvider(_days).future);
        daysN = _days;
      }
      await PdfExport.printAnalyticsReport(days: daysN, series: b.days);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка PDF: $e')));
    }
  }

  Widget _body(AnalyticsBundle b, AnalyticsBundle? prev) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _kpiGrid(b, prev),
        const SizedBox(height: 12),
        _revenueChartCard(b),
        const SizedBox(height: 12),
        _ordersChartCard(b),
        const SizedBox(height: 12),
        _topDishesCard(b),
        const SizedBox(height: 12),
        _topWaitersCard(b),
      ],
    );
  }

  Widget _kpiGrid(AnalyticsBundle b, AnalyticsBundle? prev) {
    final avgRevenue =
        b.days.isEmpty ? 0.0 : b.totalRevenue / b.days.length;
    final prevAvg = (prev == null || prev.days.isEmpty)
        ? null
        : prev.totalRevenue / prev.days.length;
    return LayoutBuilder(builder: (ctx, bc) {
      final cols = bc.maxWidth > 900 ? 4 : (bc.maxWidth > 600 ? 2 : 1);
      return GridView.count(
        crossAxisCount: cols,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 2.2,
        children: [
          _kpi('Выручка за период', formatMoney(b.totalRevenue),
              AppColors.success,
              delta: _pctDelta(b.totalRevenue, prev?.totalRevenue)),
          _kpi('Чистая прибыль', formatMoney(b.totalNetProfit),
              b.totalNetProfit >= 0 ? AppColors.success : AppColors.danger,
              delta: _pctDelta(b.totalNetProfit, prev?.totalNetProfit)),
          _kpi('В среднем за день', formatMoney(avgRevenue), AppColors.info,
              delta: _pctDelta(avgRevenue, prevAvg)),
          _kpi('Всего заказов', '${b.totalOrders}',
              AppColors.textPrimaryOf(ctx),
              subtitle: 'в долг: ${formatMoney(b.totalDebt)}',
              delta: _pctDelta(b.totalOrders.toDouble(),
                  prev?.totalOrders.toDouble())),
        ],
      );
    });
  }

  double? _pctDelta(double now, double? was) {
    if (was == null) return null;
    if (was == 0) return now == 0 ? 0 : null;
    return (now - was) / was * 100.0;
  }

  Widget _kpi(String label, String value, Color color,
          {String? subtitle, double? delta}) =>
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
              if (delta != null) _DeltaChip(delta: delta),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle, style: AppTextStyles.caption),
                ),
            ],
          ),
        ),
      );

  Widget _revenueChartCard(AnalyticsBundle b) {
    final spots = <FlSpot>[];
    final profitSpots = <FlSpot>[];
    for (var i = 0; i < b.days.length; i++) {
      spots.add(FlSpot(i.toDouble(), b.days[i].totalRevenue));
      profitSpots.add(FlSpot(i.toDouble(), b.days[i].netProfit));
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Выручка и прибыль', style: AppTextStyles.h3),
            const Row(children: [
              _LegendDot(color: AppColors.success, label: 'Выручка'),
              SizedBox(width: 12),
              _LegendDot(color: AppColors.info, label: 'Прибыль'),
            ]),
            const SizedBox(height: 12),
            SizedBox(
              height: 220,
              child: LineChart(
                LineChartData(
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (items) => items
                          .map((it) => LineTooltipItem(
                                formatMoney(it.y),
                                const TextStyle(color: Colors.white),
                              ))
                          .toList(),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppColors.border,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(
                        sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 48,
                            getTitlesWidget: _leftTitle)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (v, meta) =>
                            _bottomTitle(v, meta, b.days),
                        interval: (b.days.length / 6).clamp(1, 10).toDouble(),
                      ),
                    ),
                  ),
                  minY: 0,
                  lineBarsData: [
                    _line(spots, AppColors.success),
                    _line(profitSpots, AppColors.info),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  LineChartBarData _line(List<FlSpot> spots, Color color) => LineChartBarData(
        spots: spots,
        color: color,
        barWidth: 2,
        isCurved: true,
        preventCurveOverShooting: true,
        dotData: const FlDotData(show: false),
        belowBarData: BarAreaData(
          show: true,
          color: color.withValues(alpha: 0.08),
        ),
      );

  Widget _ordersChartCard(AnalyticsBundle b) {
    final bars = <BarChartGroupData>[];
    for (var i = 0; i < b.days.length; i++) {
      bars.add(BarChartGroupData(x: i, barRods: [
        BarChartRodData(
            toY: b.days[i].ordersCount.toDouble(),
            color: AppColors.primary,
            width: 10,
            borderRadius: BorderRadius.circular(4)),
      ]));
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Заказы по дням', style: AppTextStyles.h3),
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              child: BarChart(
                BarChartData(
                  barGroups: bars,
                  borderData: FlBorderData(show: false),
                  gridData: const FlGridData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            getTitlesWidget: (v, meta) => Text(
                                '${v.toInt()}',
                                style: AppTextStyles.caption))),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (v, meta) =>
                            _bottomTitle(v, meta, b.days),
                        interval: (b.days.length / 6).clamp(1, 10).toDouble(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topDishesCard(AnalyticsBundle b) {
    if (b.topDishes.isEmpty) return const SizedBox.shrink();
    final top = b.topDishes.take(10).toList();
    final maxCount = top.first.value;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Топ-10 блюд за период', style: AppTextStyles.h3),
            const SizedBox(height: 10),
            ...top.map((e) => _abcRow(e.key, e.value, maxCount,
                AppColors.primary.withValues(alpha: 0.25))),
          ],
        ),
      ),
    );
  }

  Widget _topWaitersCard(AnalyticsBundle b) {
    if (b.topWaiters.isEmpty) return const SizedBox.shrink();
    final top = b.topWaiters.take(10).toList();
    final maxVal = top.first.value;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Топ официантов по выручке', style: AppTextStyles.h3),
            const SizedBox(height: 10),
            ...top.map((e) => _abcRow(e.key, e.value, maxVal,
                AppColors.success.withValues(alpha: 0.25),
                asMoney: true)),
          ],
        ),
      ),
    );
  }

  Widget _abcRow(String label, double value, double maxVal, Color color,
          {bool asMoney = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(label, style: AppTextStyles.body)),
              Text(asMoney ? formatMoney(value) : _fmtCount(value),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: maxVal > 0 ? (value / maxVal).clamp(0.0, 1.0) : 0,
                minHeight: 6,
                color: color,
                backgroundColor: AppColors.border,
              ),
            ),
          ],
        ),
      );
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: AppTextStyles.caption),
      ]);
}

Widget _leftTitle(double value, TitleMeta meta) {
  if (value == meta.max || value == meta.min) return const SizedBox.shrink();
  String s;
  if (value >= 1000) {
    s = '${(value / 1000).toStringAsFixed(value >= 10000 ? 0 : 1)}к';
  } else {
    s = value.toInt().toString();
  }
  return Text(s, style: AppTextStyles.caption);
}

Widget _bottomTitle(double value, TitleMeta meta, List<DayReport> days) {
  final i = value.toInt();
  if (i < 0 || i >= days.length) return const SizedBox.shrink();
  try {
    final d = DateTime.parse(days[i].date);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(DateFormat('d.MM').format(d), style: AppTextStyles.caption),
    );
  } catch (_) {
    return const SizedBox.shrink();
  }
}

String _fmtCount(double c) =>
    c == c.roundToDouble() ? c.toInt().toString() : c.toStringAsFixed(1);

class _DeltaChip extends StatelessWidget {
  const _DeltaChip({required this.delta});
  final double delta;

  @override
  Widget build(BuildContext context) {
    final up = delta >= 0;
    final color = up ? AppColors.success : AppColors.danger;
    final sign = up ? '+' : '';
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(up ? Icons.trending_up : Icons.trending_down,
                size: 12, color: color),
            const SizedBox(width: 2),
            Text('$sign${delta.toStringAsFixed(1)}%',
                style: TextStyle(
                    fontSize: 11,
                    color: color,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _AnalyticsSkeleton extends StatelessWidget {
  const _AnalyticsSkeleton();

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Card(
              child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Skeleton(width: 180, height: 18),
                SizedBox(height: 12),
                Skeleton(width: double.infinity, height: 100),
              ],
            ),
          )),
          SizedBox(height: 12),
          Card(
              child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: 180, height: 18),
                SizedBox(height: 12),
                Skeleton(width: double.infinity, height: 180),
              ],
            ),
          )),
        ],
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
