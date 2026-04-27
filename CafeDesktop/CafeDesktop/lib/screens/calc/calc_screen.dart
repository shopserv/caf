import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/menu_api.dart';
import '../../core/api/orders_api.dart';
import '../../core/models/models.dart';
import '../../core/providers/menu_providers.dart';
import '../../core/providers/stock_providers.dart';
import '../../core/theme.dart';
import '../../widgets/search_field.dart';
import '../../widgets/skeleton.dart';

/// Калькулятор себестоимости: список блюд с подгрузкой их рецепта по клику.
/// Показывает себестоимость / наценку / рекомендуемую цену. Редактирование
/// рецепта — через раздел «Меню».
///
/// Вкладка «Расход продуктов» — агрегирует рецепты всех блюд за период по
/// оплаченным заказам, показывает суммарную потребность ингредиентов
/// (портирует вкладку из PyQt `pages/calc.py`).
class CalcScreen extends ConsumerStatefulWidget {
  const CalcScreen({super.key});

  @override
  ConsumerState<CalcScreen> createState() => _CalcScreenState();
}

class _CalcScreenState extends ConsumerState<CalcScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Калькуляция'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Себестоимость блюд', icon: Icon(Icons.receipt_long)),
            Tab(text: 'Расход продуктов', icon: Icon(Icons.inventory_2)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {
              ref.invalidate(menuItemsProvider);
              ref.invalidate(stockItemsProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _CostTab(),
          _ConsumptionTab(),
        ],
      ),
    );
  }
}

// ── ВКЛАДКА 1: Себестоимость ──────────────────────────────────
class _CostTab extends ConsumerStatefulWidget {
  const _CostTab();

  @override
  ConsumerState<_CostTab> createState() => _CostTabState();
}

class _CostTabState extends ConsumerState<_CostTab> {
  String _query = '';
  String? _category;

  @override
  Widget build(BuildContext context) {
    final menu = ref.watch(menuItemsProvider);
    final cats = ref.watch(menuCategoriesProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String?>(
                  value: _category,
                  decoration: const InputDecoration(labelText: 'Категория'),
                  isDense: true,
                  items: <DropdownMenuItem<String?>>[
                    const DropdownMenuItem(value: null, child: Text('Все')),
                    ...((cats.valueOrNull ?? const []).map((c) =>
                        DropdownMenuItem(
                            value: c.key,
                            child: Text('${c.emoji} ${c.name}')))),
                  ],
                  onChanged: (v) => setState(() => _category = v),
                ),
              ),
              SizedBox(
                width: 320,
                child: SearchField(
                  hint: 'Поиск блюда…',
                  initialValue: _query,
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: menu.when(
              skipLoadingOnReload: true,
          loading: () => const ListSkeleton(),
              error: (err, _) => Center(child: Text('$err')),
              data: (list) {
                final filtered = list.where((m) {
                  if (_category != null && m.category != _category) {
                    return false;
                  }
                  if (_query.isNotEmpty &&
                      !m.name
                          .toLowerCase()
                          .contains(_query.toLowerCase())) {
                    return false;
                  }
                  return true;
                }).toList();
                if (filtered.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child:
                          Text('Нет блюд', style: AppTextStyles.bodyMuted),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _CalcRow(item: filtered[i]),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _CalcRow extends ConsumerWidget {
  const _CalcRow({required this.item});
  final MenuItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recipe = ref.watch(recipeProvider(item.id));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: recipe.when(
          skipLoadingOnReload: true,
          loading: () => const Skeleton(height: 48),
          error: (err, _) => Text('Ошибка рецепта: $err',
              style: AppTextStyles.bodyMuted),
          data: (r) {
            final cost = r?.cost ?? 0;
            final markup = r?.markupPct ?? 0;
            final suggested = cost * (1 + markup / 100);
            final delta = item.price - suggested;
            final hasRecipe = r != null;
            return Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(item.emoji, style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 260),
                    child: Text(item.nameRu,
                        style: AppTextStyles.h3,
                        overflow: TextOverflow.ellipsis),
                  ),
                ]),
                if (!hasRecipe)
                  _chip('Нет рецепта', AppColors.textMuted)
                else ...[
                  _chip('Себест.: ${formatMoney(cost)}', AppColors.info),
                  _chip('Наценка: ${markup.toStringAsFixed(0)}%',
                      AppColors.primary),
                  _chip('Рекоменд.: ${formatMoney(suggested)}',
                      AppColors.success),
                  _chip('Цена: ${formatMoney(item.price)}',
                      delta.abs() < 0.01
                          ? AppColors.textSecondary
                          : (delta > 0 ? AppColors.success : AppColors.warning)),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Text(text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      );
}

// ── ВКЛАДКА 2: Расход продуктов ────────────────────────────────
class _ConsumptionRow {
  _ConsumptionRow({
    required this.ingredientId,
    required this.name,
    required this.unit,
  });
  final int ingredientId;
  final String name;
  final String unit;
  double quantity = 0;
  double cost = 0;
}

class _ConsumptionTab extends ConsumerStatefulWidget {
  const _ConsumptionTab();

  @override
  ConsumerState<_ConsumptionTab> createState() => _ConsumptionTabState();
}

class _ConsumptionTabState extends ConsumerState<_ConsumptionTab> {
  DateTime? _from;
  DateTime? _to;
  bool _busy = false;
  List<_ConsumptionRow>? _rows;
  int _ordersCount = 0;
  String? _error;

  String _fmt(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  Future<void> _pick({required bool isFrom}) async {
    final now = DateTime.now();
    final init = isFrom
        ? (_from ?? now.subtract(const Duration(days: 30)))
        : (_to ?? now);
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now.add(const Duration(days: 1)),
      initialDate: init,
    );
    if (d == null) return;
    setState(() {
      if (isFrom) {
        _from = d;
        if (_to != null && _to!.isBefore(d)) _to = d;
      } else {
        _to = d;
      }
    });
  }

  /// Собирает потребность в ингредиентах:
  /// 1. Получает оплаченные заказы за период (если задан) или все активные.
  /// 2. Для каждого уникального `menu_item_id` подтягивает рецепт.
  /// 3. Умножает `recipe.quantity` × `qty_ordered` и суммирует по ингредиентам.
  Future<void> _compute() async {
    setState(() {
      _busy = true;
      _error = null;
      _rows = null;
    });
    try {
      final calcApi = ref.read(calcApiProvider);
      final ordersApi = ref.read(ordersApiProvider);

      // 1. Список оплаченных заказов
      final orders = await ordersApi.list(
        status: OrderStatus.paid,
        dateFrom: _from == null ? null : _fmt(_from!),
        dateTo: _to == null ? null : _fmt(_to!),
      );

      // 2. Суммарное кол-во каждого menuItemId
      final qtyByItem = <int, double>{};
      for (final o in orders) {
        for (final it in o.items.where((i) => !i.isCancelled)) {
          final id = it.menuItemId;
          if (id <= 0) continue;
          qtyByItem[id] = (qtyByItem[id] ?? 0) + it.quantity;
        }
      }

      // 3. Тянем рецепты параллельно
      final recipeFutures = qtyByItem.keys.map((id) async {
        try {
          return (id, await calcApi.getRecipe(id));
        } catch (_) {
          return (id, null);
        }
      }).toList();
      final recipes = await Future.wait(recipeFutures);

      // 4. Агрегируем по ингредиенту
      final agg = <int, _ConsumptionRow>{};
      for (final (itemId, recipe) in recipes) {
        if (recipe == null) continue;
        final portions = qtyByItem[itemId] ?? 0;
        if (portions <= 0) continue;
        for (final ing in recipe.ingredients) {
          final row = agg.putIfAbsent(
              ing.stockItemId,
              () => _ConsumptionRow(
                    ingredientId: ing.stockItemId,
                    name: ing.name,
                    unit: ing.unit,
                  ));
          row.quantity += ing.quantity * portions;
          row.cost += ing.cost * portions;
        }
      }

      final list = agg.values.toList()
        ..sort((a, b) => b.cost.compareTo(a.cost));
      setState(() {
        _rows = list;
        _ordersCount = orders.length;
        _busy = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd.MM.yyyy');
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () => _pick(isFrom: true),
                icon: const Icon(Icons.event),
                label: Text(_from == null
                    ? 'С: не задано'
                    : 'С: ${df.format(_from!)}'),
              ),
              OutlinedButton.icon(
                onPressed: () => _pick(isFrom: false),
                icon: const Icon(Icons.event_available),
                label: Text(_to == null
                    ? 'По: не задано'
                    : 'По: ${df.format(_to!)}'),
              ),
              FilledButton.icon(
                onPressed: _busy ? null : _compute,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.query_stats),
                label: const Text('Рассчитать'),
              ),
              if (_rows != null)
                Chip(
                  avatar: const Icon(Icons.receipt_long, size: 16),
                  label: Text('Заказов: $_ordersCount'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _buildBody(),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      return Center(
          child: Text('Ошибка: $_error', style: AppTextStyles.bodyMuted));
    }
    if (_rows == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Укажите период и нажмите «Рассчитать», чтобы увидеть суммарный '
            'расход продуктов по оплаченным заказам.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMuted,
          ),
        ),
      );
    }
    if (_rows!.isEmpty) {
      return const Center(
          child: Text('Нет данных за указанный период',
              style: AppTextStyles.bodyMuted));
    }
    final totalCost = _rows!.fold<double>(0, (s, r) => s + r.cost);
    return Column(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.calculate_outlined,
                    color: AppColors.primary),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Общая стоимость израсходованных продуктов:',
                    style: AppTextStyles.body,
                  ),
                ),
                Text(
                  formatMoney(totalCost),
                  style: AppTextStyles.h3
                      .copyWith(color: AppColors.primary),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Card(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: _rows!.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final r = _rows![i];
                return ListTile(
                  dense: true,
                  title: Text(r.name),
                  subtitle: Text(
                      '${r.quantity.toStringAsFixed(2)} ${r.unit}'),
                  trailing: Text(formatMoney(r.cost),
                      style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary)),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

// Для inputFormatters ниже (если понадобится).
// ignore: unused_element
class _Noop extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
          TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue;
}
