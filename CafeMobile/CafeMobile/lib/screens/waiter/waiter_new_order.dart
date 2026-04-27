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
import '../../core/theme.dart';
import '../../router/router.dart';
import '../../widgets/error_view.dart';
import '../../widgets/grouped_table_picker.dart';
import 'menu_card.dart';

/// Создание заказа — официант не имеет доступа к оплате/закрытию.
/// Поддерживает: фильтр по категории, поиск, корзину, выбор стола,
/// комментарий, предпросмотр перед сохранением.
class WaiterNewOrderScreen extends ConsumerStatefulWidget {
  const WaiterNewOrderScreen({super.key, this.initialTableId});
  final int? initialTableId;

  @override
  ConsumerState<WaiterNewOrderScreen> createState() =>
      _WaiterNewOrderScreenState();
}

class _CartLine {
  _CartLine({required this.item, required this.qty});
  final MenuItem item;
  int qty;
  double get subtotal => item.price * qty;
}

class _WaiterNewOrderScreenState extends ConsumerState<WaiterNewOrderScreen> {
  final Map<int, _CartLine> _cart = {};
  // Пустая строка → экран «Все категории» (список категорий с эмодзи).
  // Непустая → открыта конкретная категория, показываем блюда.
  String _categoryKey = '';
  String _search = '';
  // На мобильном приложении — только заказы в зале.
  // Навынос оформляется только из терминала на кассе.
  static const OrderType _type = OrderType.dine;
  int? _tableId;
  final _commentCtl = TextEditingController();
  bool _saving = false;
  bool _isBirthday = false;

  @override
  void initState() {
    super.initState();
    _tableId = widget.initialTableId;
  }

  @override
  void dispose() {
    _commentCtl.dispose();
    super.dispose();
  }

  void _add(MenuItem m) {
    setState(() {
      final line = _cart[m.id];
      if (line == null) {
        _cart[m.id] = _CartLine(item: m, qty: 1);
      } else {
        line.qty += 1;
      }
    });
  }

  void _setQty(int id, int qty) {
    setState(() {
      if (qty <= 0) {
        _cart.remove(id);
      } else {
        _cart[id]?.qty = qty;
      }
    });
  }

  double get _total =>
      _cart.values.fold(0.0, (s, l) => s + l.subtotal);
  int get _qtyTotal =>
      _cart.values.fold(0, (s, l) => s + l.qty);

  Future<void> _preview() async {
    if (_cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Корзина пуста')),
      );
      return;
    }
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _OrderPreviewSheet(
        lines: _cart.values.toList(),
        total: _total,
        comment: _commentCtl.text,
        type: _type,
        tableLabel: _tableLabel(),
        isBirthday: _isBirthday,
      ),
    );
    if (ok == true) await _save();
  }

  String _tableLabel() {
    if (_tableId == null) return 'Стол не выбран';
    final tables = ref.read(tablesProvider).valueOrNull ?? [];
    final t = tables.firstWhere(
      (e) => e.id == _tableId,
      orElse: () => const TableInfo(
          id: 0, number: 0, capacity: 0, status: TableStatus.empty),
    );
    final isCabin = (t.zoneType ?? '').toLowerCase() == 'cabin';
    if (isCabin) {
      return (t.hallName?.isNotEmpty ?? false) ? t.hallName! : 'Кабинка';
    }
    return 'Стол №${t.number}';
  }

  Future<void> _save() async {
    if (_tableId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Выберите стол')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final waiterId = ref.read(authSessionProvider).user?.userId;
      // Поведение 1-в-1 с десктопом (`screens/pos/pos_screen.dart`):
      // при «День рождения» помечаем комментарий и пробрасываем флаг на
      // бэкенд (для расчёта бенефитов именинника).
      var commentText = _commentCtl.text.trim();
      if (_isBirthday) {
        const tag = '[ДЕНЬ РОЖДЕНИЯ]';
        commentText = commentText.isEmpty ? tag : '$tag $commentText';
      }
      final items = _cart.values
          .map((l) => {
                'menu_item_id': l.item.id,
                'quantity': l.qty,
                'price': l.item.price,
              })
          .toList();
      final order = await ref.read(ordersApiProvider).create(
            tableId: _tableId,
            waiterId: waiterId,
            orderType: _type,
            items: items,
            comment: commentText.isEmpty ? null : commentText,
            isBirthday: _isBirthday,
          );
      if (!mounted) return;
      ref.invalidate(activeOrdersProvider);
      ref.invalidate(allOrdersProvider);
      ref.invalidate(tablesProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Заказ №${order.orderNumber} принят')),
      );
      setState(() {
        _cart.clear();
        _commentCtl.clear();
        _tableId = null;
        _isBirthday = false;
      });
      if (mounted) context.go(AppRoutes.waiterHome);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final menuAsync = ref.watch(menuItemsProvider);
    final catsAsync = ref.watch(menuCategoriesProvider);
    final settingsAsync = ref.watch(allSettingsProvider);
    final showComposition =
        settingsAsync.valueOrNull?['show_composition'] == 'true';
    final tablesAsync = ref.watch(tablesProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    final menuPane = _MenuPane(
      menuAsync: menuAsync,
      catsAsync: catsAsync,
      activeCategory: _categoryKey,
      search: _search,
      showComposition: showComposition,
      onCategorySelected: (k) => setState(() => _categoryKey = k),
      onSearchChanged: (s) => setState(() => _search = s),
      onPick: _add,
    );

    final cartPane = _CartPane(
      cart: _cart,
      tableId: _tableId,
      tablesAsync: tablesAsync,
      total: _total,
      qtyTotal: _qtyTotal,
      saving: _saving,
      commentCtl: _commentCtl,
      isBirthday: _isBirthday,
      onBirthdayChanged: (v) => setState(() => _isBirthday = v),
      onTableChanged: (id) => setState(() => _tableId = id),
      onIncrement: (id) {
        final l = _cart[id];
        if (l != null) _setQty(id, l.qty + 1);
      },
      onDecrement: (id) {
        final l = _cart[id];
        if (l != null) _setQty(id, l.qty - 1);
      },
      onClear: () => setState(() => _cart.clear()),
      onPreview: _preview,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Новый заказ'),
        actions: [
          if (_cart.isNotEmpty && !isWide)
            Builder(
              builder: (ctx) => IconButton(
                icon: Badge(
                  label: Text('$_qtyTotal'),
                  child: const Icon(Icons.shopping_cart),
                ),
                onPressed: () => Scaffold.of(ctx).openEndDrawer(),
              ),
            ),
        ],
      ),
      endDrawer: isWide ? null : Drawer(child: SafeArea(child: cartPane)),
      body: isWide
          ? Row(children: [
              Expanded(child: menuPane),
              const VerticalDivider(width: 1),
              SizedBox(width: 380, child: cartPane),
            ])
          : menuPane,
      floatingActionButton: !isWide && _cart.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _saving ? null : _preview,
              icon: const Icon(Icons.check),
              label: Text('Принять (${formatMoney(_total)})'),
            )
          : null,
    );
  }
}

/// Панель меню для официанта.
///
/// Навигация двухуровневая, как просил пользователь и как в оконной
/// версии официанта:
///   * `activeCategory == ''` — показывается grid категорий (эмодзи +
///     название).
///   * `activeCategory != ''` — показывается grid блюд выбранной
///     категории с фото и кнопкой «назад».
/// Поиск (по всем категориям) — сразу переключает на режим
/// блюд (сквозь категории), это ожидаемое поведение.
class _MenuPane extends ConsumerWidget {
  const _MenuPane({
    required this.menuAsync,
    required this.catsAsync,
    required this.activeCategory,
    required this.search,
    required this.showComposition,
    required this.onCategorySelected,
    required this.onSearchChanged,
    required this.onPick,
  });

  final AsyncValue<List<MenuItem>> menuAsync;
  final AsyncValue<List<MenuCategory>> catsAsync;
  final String activeCategory;
  final String search;
  final bool showComposition;
  final ValueChanged<String> onCategorySelected;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<MenuItem> onPick;

  bool get _showCategoriesGrid => activeCategory.isEmpty && search.isEmpty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            onChanged: (v) => onSearchChanged(v.trim().toLowerCase()),
          ),
        ),
        // Панель «хлебных крошек» видна только когда открыта категория
        // или когда введён поиск — всегда даёт кнопку «Назад к категориям».
        if (!_showCategoriesGrid) CategoryBreadcrumb(
          catsAsync: catsAsync,
          activeCategory: activeCategory,
          search: search,
          onBack: () {
            onSearchChanged('');
            onCategorySelected('');
          },
          onCategorySelected: onCategorySelected,
        ),
        const Divider(height: 1),
        Expanded(
          child: _showCategoriesGrid
              ? CategoriesGrid(
                  catsAsync: catsAsync,
                  onPick: onCategorySelected,
                )
              : menuAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => ErrorView(
                      error: e,
                      onRetry: () => ref.invalidate(menuItemsProvider)),
                  data: (all) {
                    final filtered = all.where((m) {
                      if (activeCategory.isNotEmpty &&
                          m.category != activeCategory) {
                        return false;
                      }
                      if (search.isNotEmpty &&
                          !m.nameRu.toLowerCase().contains(search) &&
                          !(m.nameTk ?? '').toLowerCase().contains(search)) {
                        return false;
                      }
                      return true;
                    }).toList()
                      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
                    if (filtered.isEmpty) {
                      return Center(
                        child: Text('Ничего не найдено',
                            style: AppText.muted(context)),
                      );
                    }
                    return GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 220,
                        mainAxisExtent: 240,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (ctx, i) => MenuItemCard(
                        item: filtered[i],
                        compositionEnabled: showComposition,
                        onPick: () => onPick(filtered[i]),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _CartPane extends StatelessWidget {
  const _CartPane({
    required this.cart,
    required this.tableId,
    required this.tablesAsync,
    required this.total,
    required this.qtyTotal,
    required this.saving,
    required this.commentCtl,
    required this.isBirthday,
    required this.onBirthdayChanged,
    required this.onTableChanged,
    required this.onIncrement,
    required this.onDecrement,
    required this.onClear,
    required this.onPreview,
  });

  final Map<int, _CartLine> cart;
  final int? tableId;
  final AsyncValue<List<TableInfo>> tablesAsync;
  final double total;
  final int qtyTotal;
  final bool saving;
  final TextEditingController commentCtl;
  final bool isBirthday;
  final ValueChanged<bool> onBirthdayChanged;
  final ValueChanged<int?> onTableChanged;
  final ValueChanged<int> onIncrement;
  final ValueChanged<int> onDecrement;
  final VoidCallback onClear;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                const Text('Корзина', style: AppText.h2),
                const Spacer(),
                if (cart.isNotEmpty)
                  TextButton.icon(
                    onPressed: onClear,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Очистить'),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: tablesAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => const SizedBox.shrink(),
              data: (tables) => _GroupedTableField(
                tables: tables,
                tableId: tableId,
                onChanged: onTableChanged,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: commentCtl,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Комментарий',
                prefixIcon: Icon(Icons.note_alt_outlined),
              ),
            ),
          ),
          // Чекбокс «День рождения» — 1-в-1 с десктопным POS.
          // Сервер использует флаг для расчёта birthday-бенефитов, кроме того
          // комментарий автоматически помечается тегом [ДЕНЬ РОЖДЕНИЯ]
          // при сохранении заказа.
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
            child: CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: isBirthday,
              onChanged: (v) => onBirthdayChanged(v ?? false),
              title: const Text('День рождения',
                  style: TextStyle(fontWeight: FontWeight.w500)),
              subtitle: Text(
                'Отметить заказ как имениннический (для акций и кухни)',
                style: AppText.muted(context),
              ),
              secondary: const Icon(Icons.cake_outlined,
                  color: AppColors.warning),
            ),
          ),
          const SizedBox(height: 4),
          const Divider(height: 1),
          Expanded(
            child: cart.isEmpty
                ? Center(
                    child: Text('Добавьте блюда из меню',
                        style: AppText.muted(context)))
                : ListView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: [
                      for (final l in cart.values)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          child: Row(
                            children: [
                              Text(l.item.emoji,
                                  style: const TextStyle(fontSize: 22)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(l.item.nameRu,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w500)),
                                    Text(formatMoney(l.item.price),
                                        style: AppText.caption),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () => onDecrement(l.item.id),
                              ),
                              SizedBox(
                                width: 24,
                                child: Text('${l.qty}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () => onIncrement(l.item.id),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          if (cart.isNotEmpty) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  Text('Итого: $qtyTotal поз.', style: AppText.muted(context)),
                  const Spacer(),
                  Text(formatMoney(total),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: saving ? null : onPreview,
                  icon: saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check),
                  label: const Text('Предпросмотр и принять'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Сравните с десктопом — это «принять заказ с предварительном просмотром».
class _OrderPreviewSheet extends StatelessWidget {
  const _OrderPreviewSheet({
    required this.lines,
    required this.total,
    required this.comment,
    required this.type,
    required this.tableLabel,
    required this.isBirthday,
  });

  final List<_CartLine> lines;
  final double total;
  final String comment;
  final OrderType type;
  final String tableLabel;
  final bool isBirthday;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.borderOf(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Text('Подтверждение заказа', style: AppText.h2),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.restaurant, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(type.label, style: AppText.h3),
                const SizedBox(width: 16),
                const Icon(Icons.table_restaurant, size: 18),
                const SizedBox(width: 4),
                Flexible(child: Text(tableLabel, overflow: TextOverflow.ellipsis)),
              ],
            ),
            if (isBirthday) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.cake, size: 16, color: AppColors.warning),
                    SizedBox(width: 6),
                    Text('День рождения',
                        style: TextStyle(
                            color: AppColors.warning,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
            if (comment.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.note_alt_outlined,
                        size: 16, color: AppColors.warning),
                    const SizedBox(width: 6),
                    Expanded(child: Text(comment.trim())),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.4),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final l in lines)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Text(l.item.emoji),
                          const SizedBox(width: 8),
                          Expanded(child: Text(l.item.nameRu)),
                          Text('× ${l.qty}', style: AppText.muted(context)),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 90,
                            child: Text(
                              formatMoney(l.subtotal),
                              textAlign: TextAlign.right,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const Divider(),
            Row(
              children: [
                const Text('Итого', style: AppText.h3),
                const Spacer(),
                Text(
                  formatMoney(total),
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Назад'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(context, true),
                    icon: const Icon(Icons.check),
                    label: const Text('Принять'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Поле «Стол» для формы создания заказа. Открывает модальный лист
/// со сгруппированным выбором (зал/терраса/кабинки) — в отличие от
/// плоского `DropdownButtonFormField`, в котором столы из разных
/// залов шли вперемешку.
class _GroupedTableField extends StatelessWidget {
  const _GroupedTableField({
    required this.tables,
    required this.tableId,
    required this.onChanged,
  });

  final List<TableInfo> tables;
  final int? tableId;
  final ValueChanged<int?> onChanged;

  TableInfo? get _selected {
    if (tableId == null) return null;
    for (final t in tables) {
      if (t.id == tableId) return t;
    }
    return null;
  }

  String _label() {
    final t = _selected;
    if (t == null) return '— не выбран —';
    final isCabin = (t.zoneType ?? '').toLowerCase() == 'cabin';
    if (isCabin) {
      return (t.hallName?.isNotEmpty ?? false) ? t.hallName! : 'Кабинка';
    }
    final hall =
        (t.hallName?.isNotEmpty ?? false) ? ' · ${t.hallName}' : '';
    return 'Стол №${t.number}$hall';
  }

  Future<void> _open(BuildContext context) async {
    int? picked = tableId;
    final picked2 = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: StatefulBuilder(
          builder: (ctx, setLocal) => Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Выбор стола',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.6,
                  ),
                  child: MobileGroupedTablePicker(
                    tables: tables,
                    selectedTableId: picked,
                    currentTableId: tableId,
                    onSelected: (v) => setLocal(() => picked = v),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, 0),
                        child: const Text('Без стола'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: picked == null
                            ? null
                            : () => Navigator.pop(ctx, picked),
                        child: const Text('Выбрать'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked2 == null) return;
    onChanged(picked2 == 0 ? null : picked2);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _open(context),
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Стол',
          prefixIcon: Icon(Icons.table_restaurant),
          suffixIcon: Icon(Icons.arrow_drop_down),
        ),
        child: Text(_label(), overflow: TextOverflow.ellipsis),
      ),
    );
  }
}
