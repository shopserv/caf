import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/stock_api.dart';
import '../../core/format.dart';
import '../../core/models/stock_item.dart';
import '../../core/theme.dart';
import '../../widgets/error_view.dart';

/// Раздел «Склад»: остатки всех ингредиентов, индикация дефицита,
/// быстрый поиск. Только для просмотра — закупки и приходование
/// делаются в десктопной программе.
class ManagerStockScreen extends ConsumerStatefulWidget {
  const ManagerStockScreen({super.key});

  @override
  ConsumerState<ManagerStockScreen> createState() =>
      _ManagerStockScreenState();
}

class _ManagerStockScreenState extends ConsumerState<ManagerStockScreen> {
  String _q = '';
  bool _onlyLow = false;

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(stockListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Склад'),
        actions: [
          IconButton(
            tooltip: _onlyLow ? 'Все позиции' : 'Только дефицит',
            icon: Icon(
              _onlyLow ? Icons.inventory_2 : Icons.warning_amber,
              color: _onlyLow ? null : Colors.orange,
            ),
            onPressed: () => setState(() => _onlyLow = !_onlyLow),
          ),
          IconButton(
            tooltip: 'Обновить',
            onPressed: () => ref.invalidate(stockListProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
            error: e, onRetry: () => ref.invalidate(stockListProvider)),
        data: (items) {
          final filtered = items.where((s) {
            if (_onlyLow && !s.isLow) return false;
            if (_q.trim().isEmpty) return true;
            return s.name.toLowerCase().contains(_q.toLowerCase());
          }).toList()
            ..sort((a, b) {
              // Сначала дефицит, потом «заканчивается», потом всё остальное.
              int rank(StockItem s) => s.isLow ? 0 : (s.isWarning ? 1 : 2);
              final r = rank(a).compareTo(rank(b));
              if (r != 0) return r;
              return a.name.compareTo(b.name);
            });

          final low = items.where((s) => s.isLow).length;
          final warn = items.where((s) => s.isWarning).length;
          final totalCost = items.fold<double>(
              0, (acc, s) => acc + _approxCost(s));

          return Column(
            children: [
              _StockSummary(
                totalCount: items.length,
                lowCount: low,
                warningCount: warn,
                totalCost: totalCost,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Поиск по названию',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _q = v),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                            _onlyLow
                                ? 'Дефицита нет — всё в норме'
                                : 'Нет позиций',
                            style: AppText.muted(context)))
                    : RefreshIndicator(
                        onRefresh: () async =>
                            ref.invalidate(stockListProvider),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 6),
                          itemBuilder: (_, i) =>
                              _StockTile(item: filtered[i]),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Грубая оценка стоимости позиции по `price_per_kg` и количеству.
  /// Конверсия учитывает базовые единицы (г → кг, мл → л).
  static double _approxCost(StockItem s) {
    const factor = {
      'кг': 1.0, 'г': 0.001, 'л': 1.0, 'мл': 0.001,
      'шт': 1.0, 'порц': 1.0,
    };
    final f = factor[s.unit.trim().toLowerCase()] ?? 1.0;
    return s.quantity * f * s.pricePerKg;
  }
}

class _StockSummary extends StatelessWidget {
  const _StockSummary({
    required this.totalCount,
    required this.lowCount,
    required this.warningCount,
    required this.totalCost,
  });

  final int totalCount;
  final int lowCount;
  final int warningCount;
  final double totalCost;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Card(
        elevation: 0,
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.5),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              _Stat(label: 'Позиций', value: '$totalCount'),
              const _Sep(),
              _Stat(
                  label: 'Дефицит',
                  value: '$lowCount',
                  color: lowCount > 0 ? AppColors.danger : null),
              const _Sep(),
              _Stat(
                  label: 'На исходе',
                  value: '$warningCount',
                  color: warningCount > 0 ? Colors.orange : null),
              const _Sep(),
              _Stat(label: 'Стоимость', value: formatMoney(totalCost)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: color,
                    fontSize: 16)),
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
}

class _Sep extends StatelessWidget {
  const _Sep();
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 32, color: Colors.black12);
}

class _StockTile extends StatelessWidget {
  const _StockTile({required this.item});
  final StockItem item;

  @override
  Widget build(BuildContext context) {
    final tag = item.isLow
        ? const _Tag(text: 'Дефицит', color: AppColors.danger)
        : item.isWarning
            ? const _Tag(text: 'На исходе', color: Colors.orange)
            : null;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(item.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600)),
                      ),
                      if (tag != null) ...[
                        const SizedBox(width: 8),
                        tag,
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Мин. ${formatNum(item.minQuantity)} ${item.unit}'
                    '   ·   ${formatMoney(item.pricePerKg)} / ${_priceUnit(item.unit)}',
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${formatNum(item.quantity)} ${item.unit}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: item.isLow
                        ? AppColors.danger
                        : item.isWarning
                            ? Colors.orange
                            : null,
                  ),
                ),
                if (item.minQuantity > 0)
                  Text(
                    item.isLow
                        ? 'нужно пополнить'
                        : (item.quantity / item.minQuantity).clamp(0, 99) > 5
                            ? 'много'
                            : 'нормально',
                    style: AppText.caption,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// «кг» или «л» в зависимости от единицы измерения склада.
  static String _priceUnit(String unit) {
    final u = unit.trim().toLowerCase();
    if (u == 'г' || u == 'кг') return 'кг';
    if (u == 'мл' || u == 'л') return 'л';
    return 'шт';
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text,
          style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700)),
    );
  }
}
