import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/menu_api.dart';
import '../../core/api/orders_api.dart';
import '../../core/api/settings_api.dart';
import '../../core/api/tables_api.dart';
import '../../core/auth.dart';
import '../../core/format.dart';
import '../../core/models/menu.dart';
import '../../core/models/order.dart';
import '../../core/models/table.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../widgets/error_view.dart';
import '../../widgets/grouped_table_picker.dart';
import 'menu_card.dart';

/// Экран редактирования заказа.
/// Доступно: добавление/изменение/удаление позиций, отмена позиции с
/// действием return/spoilage. Закрытие/оплата/отмена ВСЕГО заказа —
/// недоступны официанту (нет permission `orders_close`).
class WaiterOrderEditScreen extends ConsumerStatefulWidget {
  const WaiterOrderEditScreen({super.key, required this.orderId});
  final int orderId;

  @override
  ConsumerState<WaiterOrderEditScreen> createState() =>
      _WaiterOrderEditScreenState();
}

class _LineDraft {
  _LineDraft({
    required this.menuItemId,
    required this.name,
    required this.emoji,
    required this.price,
    required this.qty,
    this.existingId,
  });

  final int menuItemId;
  final String name;
  final String emoji;
  final double price;
  int qty;
  final int? existingId; // если позиция уже была в заказе
}

class _WaiterOrderEditScreenState
    extends ConsumerState<WaiterOrderEditScreen> {
  OrderDTO? _order;
  final List<_LineDraft> _lines = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String _search = '';
  // Двухуровневая навигация по меню (как в «Новый заказ»):
  //   '' — грид категорий, любое другое значение — блюда этой категории.
  String _categoryKey = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final order = await ref.read(ordersApiProvider).byId(widget.orderId);
      _order = order;
      _lines
        ..clear()
        ..addAll(order.items
            .where((i) => !i.isCancelled)
            .map((i) => _LineDraft(
                  menuItemId: i.menuItemId,
                  name: i.name,
                  emoji: '🍽️',
                  price: i.price,
                  qty: i.quantity.round(),
                  existingId: i.id,
                )));
    } catch (e) {
      _error = '$e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _add(MenuItem m) {
    setState(() {
      final found = _lines.firstWhere(
        (l) => l.existingId == null && l.menuItemId == m.id,
        orElse: () => _LineDraft(
            menuItemId: -1,
            name: '',
            emoji: '',
            price: 0,
            qty: 0),
      );
      if (found.menuItemId == m.id) {
        found.qty += 1;
      } else {
        _lines.add(_LineDraft(
            menuItemId: m.id,
            name: m.nameRu,
            emoji: m.emoji,
            price: m.price,
            qty: 1));
      }
    });
  }

  Future<void> _cancelExisting(_LineDraft line) async {
    final id = line.existingId;
    if (id == null) return;
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Отменить «${line.name}»?'),
        content: const Text(
          'Выберите, что сделать с продуктами:\n'
          '• Возврат — ингредиенты вернутся на склад\n'
          '• Списание — оформить как порчу',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('Отмена')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'spoilage'),
              child: const Text('Порча')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, 'return'),
              child: const Text('Возврат')),
        ],
      ),
    );
    if (action == null) return;
    try {
      await ref
          .read(ordersApiProvider)
          .cancelItem(widget.orderId, id, action: action);
      ref.invalidate(activeOrdersProvider);
      ref.invalidate(allOrdersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Позиция отменена')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e')),
      );
    }
  }

  /// Сравнивает текущие позиции (`_lines`) с теми, что пришли с сервера
  /// при последней загрузке (`_order.items`). Если есть отличия —
  /// у пользователя есть несохранённые правки.
  bool get _hasUnsavedItems {
    final order = _order;
    if (order == null) return false;
    final original = order.items.where((i) => !i.isCancelled).toList();
    final current = _lines.where((l) => l.qty > 0).toList();
    if (original.length != current.length) return true;
    final origMap = <int, double>{};
    for (final i in original) {
      origMap[i.id] = i.quantity;
    }
    for (final l in current) {
      if (l.existingId == null) return true; // новая позиция
      if ((origMap[l.existingId!] ?? -1) != l.qty.toDouble()) return true;
    }
    return false;
  }

  Future<void> _changeTable() async {
    final order = _order;
    if (order == null) return;
    var loaded = ref.read(tablesProvider).valueOrNull ?? <TableInfo>[];
    if (loaded.isEmpty) {
      try {
        loaded = await ref.read(tablesApiProvider).list();
      } catch (_) {}
    }
    if (!mounted) return;
    final newId = await showDialog<int>(
      context: context,
      builder: (ctx) {
        int? selected = order.table?.id;
        return StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: const Text('Сменить стол'),
            content: SizedBox(
              width: context.dialogWidth(max: 380),
              height: MediaQuery.of(ctx).size.height * 0.6,
              child: MobileGroupedTablePicker(
                tables: loaded,
                selectedTableId: selected,
                currentTableId: order.table?.id,
                onSelected: (v) => setLocal(() => selected = v),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: selected == null
                    ? null
                    : () => Navigator.pop(ctx, selected),
                child: const Text('Перенести'),
              ),
            ],
          ),
        );
      },
    );
    if (newId == null || newId == order.table?.id) return;

    // Если у пользователя есть несохранённые правки позиций —
    // сохраняем их перед сменой стола, иначе `_load()` ниже
    // перезатрёт `_lines` данными с сервера и правки потеряются.
    if (_hasUnsavedItems) {
      try {
        final items = _lines
            .where((l) => l.qty > 0)
            .map((l) => {
                  'menu_item_id': l.menuItemId,
                  'quantity': l.qty,
                  'price': l.price,
                })
            .toList();
        await ref.read(ordersApiProvider).updateItems(order.id, items);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось сохранить позиции: $e')),
        );
        return;
      }
    }

    try {
      await ref
          .read(ordersApiProvider)
          .changeTable(order.id, tableId: newId);
      ref.invalidate(activeOrdersProvider);
      ref.invalidate(allOrdersProvider);
      ref.invalidate(tablesProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Стол изменён')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e')),
      );
    }
  }

  Future<void> _save() async {
    if (_order == null) return;
    setState(() => _saving = true);
    try {
      final items = _lines
          .where((l) => l.qty > 0)
          .map((l) => {
                'menu_item_id': l.menuItemId,
                'quantity': l.qty,
                'price': l.price,
              })
          .toList();
      await ref.read(ordersApiProvider).updateItems(_order!.id, items);
      ref.invalidate(activeOrdersProvider);
      ref.invalidate(allOrdersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Заказ обновлён')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  double get _total => _lines.fold(0.0, (s, l) => s + l.price * l.qty);

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authSessionProvider).user!;
    final canEdit =
        user.hasPermission('orders_edit') || user.hasPermission('orders_create');
    final menuAsync = ref.watch(menuItemsProvider);
    final settingsAsync = ref.watch(allSettingsProvider);
    final showComposition =
        settingsAsync.valueOrNull?['show_composition'] == 'true';
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      appBar: AppBar(
        title: Text(_order != null
            ? 'Заказ №${_order!.orderNumber}'
            : 'Заказ'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go('/waiter'),
        ),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : _order == null
                  ? const SizedBox.shrink()
                  : isWide
                      ? Row(
                          children: [
                            Expanded(
                                child:
                                    _menuPanel(menuAsync, showComposition)),
                            const VerticalDivider(width: 1),
                            SizedBox(width: 380, child: _cartPanel(canEdit)),
                          ],
                        )
                      : _cartPanel(canEdit),
      floatingActionButton: !isWide && canEdit
          ? FloatingActionButton.extended(
              // Раньше передавали в `showModalBottomSheet` готовый
              // `_menuPanel(...)` — но `builder:` вызывается ровно один
              // раз, и `setState` родителя на тап по категории/поиску
              // не приводил к перерисовке листа. В итоге внутри
              // нижнего листа не было ни категорий, ни блюд.
              // Используем отдельный stateful `_AddItemsSheet` со
              // своим состоянием категории/поиска.
              onPressed: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => _AddItemsSheet(
                  showComposition: showComposition,
                  onPick: _add,
                ),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Добавить'),
            )
          : null,
    );
  }

  Widget _menuPanel(AsyncValue<List<MenuItem>> menuAsync, bool showComposition) {
    final catsAsync = ref.watch(menuCategoriesProvider);
    final showCategoriesGrid = _categoryKey.isEmpty && _search.isEmpty;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Поиск блюда…',
              prefixIcon: Icon(Icons.search),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
          ),
        ),
        if (!showCategoriesGrid)
          CategoryBreadcrumb(
            catsAsync: catsAsync,
            activeCategory: _categoryKey,
            search: _search,
            onBack: () => setState(() {
              _categoryKey = '';
              _search = '';
            }),
            onCategorySelected: (k) => setState(() => _categoryKey = k),
          ),
        const Divider(height: 1),
        Expanded(
          child: showCategoriesGrid
              ? CategoriesGrid(
                  catsAsync: catsAsync,
                  onPick: (k) => setState(() => _categoryKey = k),
                )
              : menuAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => ErrorView(
                      error: e,
                      onRetry: () => ref.invalidate(menuItemsProvider)),
                  data: (all) {
                    final items = all.where((m) {
                      if (_categoryKey.isNotEmpty &&
                          m.category != _categoryKey) {
                        return false;
                      }
                      if (_search.isNotEmpty &&
                          !m.nameRu.toLowerCase().contains(_search) &&
                          !(m.nameTk ?? '').toLowerCase().contains(_search)) {
                        return false;
                      }
                      return true;
                    }).toList()
                      ..sort((a, b) =>
                          a.sortOrder.compareTo(b.sortOrder));
                    if (items.isEmpty) {
                      return Center(
                        child: Text('Ничего не найдено',
                            style: AppText.muted(context)),
                      );
                    }
                    return GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 200,
                        mainAxisExtent: 230,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: items.length,
                      itemBuilder: (ctx, i) => MenuItemCard(
                        item: items[i],
                        compositionEnabled: showComposition,
                        onPick: () => _add(items[i]),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _cartPanel(bool canEdit) {
    final order = _order!;
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.restaurant, color: AppColors.primary),
          title: Text(order.table != null
              ? order.table!.displayLabel
              : 'Без стола'),
          subtitle: Text(
              '${order.status.label} · ${formatDateTime(order.createdAt)}'),
          trailing: canEdit
              ? TextButton.icon(
                  onPressed: _changeTable,
                  icon: const Icon(Icons.swap_horiz),
                  label: const Text('Сменить'),
                )
              : null,
        ),
        if (order.comment?.isNotEmpty == true)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                const Icon(Icons.note_alt_outlined,
                    size: 16, color: AppColors.warning),
                const SizedBox(width: 6),
                Expanded(child: Text(order.comment!)),
              ],
            ),
          ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 6),
            children: [
              for (final l in _lines)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500)),
                            Text(formatMoney(l.price * l.qty),
                                style: AppText.muted(context)),
                          ],
                        ),
                      ),
                      if (canEdit) ...[
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: l.qty > 1
                              ? () => setState(() => l.qty -= 1)
                              : null,
                        ),
                        SizedBox(
                          width: 28,
                          child: Text('${l.qty}',
                              textAlign: TextAlign.center,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => setState(() => l.qty += 1),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: AppColors.danger),
                          tooltip: l.existingId != null
                              ? 'Отменить позицию'
                              : 'Убрать из черновика',
                          onPressed: () {
                            if (l.existingId != null) {
                              _cancelExisting(l);
                            } else {
                              setState(() => _lines.remove(l));
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              if (_lines.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text('Нет позиций',
                        style: AppText.muted(context)),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              const Text('Итого', style: AppText.h3),
              const Spacer(),
              Text(formatMoney(_total),
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.pop(),
                  icon: const Icon(Icons.close),
                  label: const Text('Закрыть'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: !canEdit || _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_outlined),
                  label: const Text('Сохранить'),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Container(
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
                    'Закрытие и оплата заказа доступны только менеджеру/администратору.',
                    style: AppText.caption.copyWith(color: AppColors.info),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Нижний лист «Добавить блюдо в активный заказ».
///
/// Имеет собственное состояние категории/поиска: благодаря этому при
/// тапе по карточке категории грид перерисовывается на список блюд
/// прямо внутри листа, без необходимости перестраивать родительский
/// экран. До этой правки лист собирал виджет один раз при показе и
/// потом застревал в пустом состоянии.
class _AddItemsSheet extends ConsumerStatefulWidget {
  const _AddItemsSheet({
    required this.showComposition,
    required this.onPick,
  });

  final bool showComposition;
  final ValueChanged<MenuItem> onPick;

  @override
  ConsumerState<_AddItemsSheet> createState() => _AddItemsSheetState();
}

class _AddItemsSheetState extends ConsumerState<_AddItemsSheet> {
  String _categoryKey = '';
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final menuAsync = ref.watch(menuItemsProvider);
    final catsAsync = ref.watch(menuCategoriesProvider);
    final showCategoriesGrid = _categoryKey.isEmpty && _search.isEmpty;
    final h = MediaQuery.sizeOf(context).height;
    return SizedBox(
      height: h * 0.88,
      child: Column(
        children: [
          // «Хваталка» как у нативных bottom sheet'ов.
          Container(
            margin: const EdgeInsets.only(top: 8, bottom: 4),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Theme.of(context).dividerColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Поиск блюда…',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (v) =>
                        setState(() => _search = v.trim().toLowerCase()),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Готово',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.check),
                ),
              ],
            ),
          ),
          if (!showCategoriesGrid)
            CategoryBreadcrumb(
              catsAsync: catsAsync,
              activeCategory: _categoryKey,
              search: _search,
              onBack: () => setState(() {
                _categoryKey = '';
                _search = '';
              }),
              onCategorySelected: (k) => setState(() => _categoryKey = k),
            ),
          const Divider(height: 1),
          Expanded(
            child: showCategoriesGrid
                ? CategoriesGrid(
                    catsAsync: catsAsync,
                    onPick: (k) => setState(() => _categoryKey = k),
                  )
                : menuAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, _) => ErrorView(
                        error: e,
                        onRetry: () => ref.invalidate(menuItemsProvider)),
                    data: (all) {
                      final items = all.where((m) {
                        if (_categoryKey.isNotEmpty &&
                            m.category != _categoryKey) {
                          return false;
                        }
                        if (_search.isNotEmpty &&
                            !m.nameRu.toLowerCase().contains(_search) &&
                            !(m.nameTk ?? '')
                                .toLowerCase()
                                .contains(_search)) {
                          return false;
                        }
                        return true;
                      }).toList()
                        ..sort((a, b) =>
                            a.sortOrder.compareTo(b.sortOrder));
                      if (items.isEmpty) {
                        return Center(
                          child: Text('Ничего не найдено',
                              style: AppText.muted(context)),
                        );
                      }
                      return GridView.builder(
                        padding: const EdgeInsets.all(12),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 200,
                          mainAxisExtent: 230,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemCount: items.length,
                        itemBuilder: (ctx, i) => MenuItemCard(
                          item: items[i],
                          compositionEnabled: widget.showComposition,
                          onPick: () => widget.onPick(items[i]),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
