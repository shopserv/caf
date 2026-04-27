import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/orders_api.dart';
import '../../core/api/promotions_api.dart';
import '../../core/api/settings_api.dart';
import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/auth.dart';
import '../../core/models/models.dart';
import '../../core/providers/menu_providers.dart';
import '../../core/providers/orders_providers.dart';
import '../../core/providers/shift_providers.dart';
import '../../core/providers/tables_providers.dart';
import '../../core/theme.dart';
import '../../router/routes.dart';
import '../../widgets/grouped_table_picker.dart';
import 'composition_view_dialog.dart';
import '../../core/layout.dart';

/// Экран «Создать заказ» (порт PyQt `pages/pos.py`).
///
/// Слева — категории и сетка блюд (с фото/эмодзи, ценой и опционально
/// кнопкой «Состав»). Справа — корзина с переключателем зал/навынос,
/// выбором стола, комментарием, чекбоксом «День рождения», списком
/// акций и кнопкой «Принять заказ». Кнопок «В долг», «Бесплатно»,
/// «Скидка», «Отложить», «Картой», «Налично» нет — оплата делается
/// отдельным `PayDialog` после создания заказа.
class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  final Map<int, _CartLine> _cart = {};
  String? _categoryKey; // null = «Все»
  String _search = '';
  OrderType _orderType = OrderType.dine;
  int? _tableId;
  bool _isBirthday = false;
  int? _promotionId;
  bool _saving = false;

  late final TextEditingController _commentCtl;
  late final TextEditingController _searchCtl;

  @override
  void initState() {
    super.initState();
    _commentCtl = TextEditingController();
    _searchCtl = TextEditingController();
  }

  @override
  void dispose() {
    _commentCtl.dispose();
    _searchCtl.dispose();
    super.dispose();
  }

  double get _subtotal =>
      _cart.values.fold(0.0, (s, line) => s + line.qty * line.item.price);

  int get _qtyTotal =>
      _cart.values.fold(0, (s, line) => s + line.qty);

  double _calcDiscount(List<Promotion> promos) {
    if (_promotionId == null) return 0;
    final p = promos.firstWhere(
      (e) => e.id == _promotionId,
      orElse: () => const Promotion(
        id: 0,
        name: '',
        promoType: 'discount',
        percent: 0,
        applyTo: 'all',
        minAmount: 0,
        birthday: false,
        orderFor: 'both',
        isActive: true,
        buyQty: 0,
      ),
    );
    if (p.id == 0) return 0;
    if (p.promoType == 'discount' || p.promoType == 'amount_discount') {
      if (p.minAmount > 0 && _subtotal < p.minAmount) return 0;
      var d = 0.0;
      for (final line in _cart.values) {
        final lineSubtotal = line.qty * line.item.price;
        final apply = p.applyTo;
        final fits = apply == 'all' ||
            (apply == 'category' && line.item.category == p.categoryKey) ||
            (apply == 'item' && line.item.id == p.menuItemId);
        if (fits) d += lineSubtotal * p.percent / 100.0;
      }
      return d;
    }
    return 0;
  }

  void _addToCart(MenuItem item) {
    setState(() {
      final line = _cart[item.id];
      if (line == null) {
        _cart[item.id] = _CartLine(item: item, qty: 1);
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

  void _clearCart() {
    setState(() {
      _cart.clear();
      _commentCtl.clear();
      _isBirthday = false;
      _promotionId = null;
    });
  }

  Future<void> _save(BuildContext context) async {
    if (_cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Добавьте блюда в заказ')),
      );
      return;
    }
    if (_orderType == OrderType.dine && _tableId == null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Без столика'),
          content: const Text(
              'Столик не выбран. Сохранить заказ без привязки к столу?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Отмена')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Сохранить')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _saving = true);
    try {
      final waiterId = ref.read(authSessionProvider).user?.userId;
      var comment = _commentCtl.text.trim();
      // PyQt POS добавлял маркер для оператора зала. Сохраняем поведение,
      // чтобы кухня видела, что заказ для именинника.
      if (_isBirthday) {
        const tag = '[ДЕНЬ РОЖДЕНИЯ]';
        comment = comment.isEmpty ? tag : '$tag $comment';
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
            orderType: _orderType,
            items: items,
            comment: comment.isEmpty ? null : comment,
            promotionIds: _promotionId == null ? null : [_promotionId!],
            isBirthday: _isBirthday,
          );
      if (!mounted) return;
      ref.invalidate(activeOrdersProvider);
      ref.invalidate(allOrdersProvider);
      ref.invalidate(tablesProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Заказ #${order.orderNumber} принят')),
      );
      _clearCart();
      // Возврат на Дашборд (как и в PyQt-кассе).
      if (mounted) context.go(AppRoutes.dashboard);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(apiErrorText(e, fallback: 'Не удалось создать заказ')),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 6),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final menuAsync = ref.watch(menuItemsProvider);
    final catsAsync = ref.watch(menuCategoriesProvider);
    final tablesAsync = ref.watch(tablesProvider);
    final settingsAsync = ref.watch(allSettingsProvider);
    final showComposition = settingsAsync.valueOrNull?['show_composition'] == 'true';
    final shiftAsync = ref.watch(shiftStatusProvider);
    final shiftClosed = shiftAsync.valueOrNull?.isOpen == false;

    final user = ref.watch(authSessionProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Создать заказ'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Назад',
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.dashboard),
        ),
      ),
      body: Column(children: [
        if (shiftClosed)
          Material(
            color: Colors.amber.shade800,
            child: InkWell(
              onTap: () => context.go(AppRoutes.dashboard),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(children: [
                  Icon(Icons.warning_amber, color: Colors.white),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Касса закрыта. Нажмите, чтобы перейти на Дашборд и открыть смену — заказы можно принимать только при открытой смене.',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        Expanded(child: LayoutBuilder(builder: (ctx, bc) {
        final isWide = bc.maxWidth > 900;
        final menuPane = _MenuPane(
          menuAsync: menuAsync,
          catsAsync: catsAsync,
          activeCategory: _categoryKey,
          search: _search,
          searchCtl: _searchCtl,
          showComposition: showComposition,
          onCategorySelected: (k) => setState(() => _categoryKey = k),
          onSearchChanged: (s) => setState(() => _search = s),
          onPick: _addToCart,
        );
        final cartPane = _CartPane(
          cart: _cart,
          orderType: _orderType,
          tableId: _tableId,
          tablesAsync: tablesAsync,
          waiterName: user?.fullName.isNotEmpty == true
              ? user!.fullName
              : (user?.username ?? '—'),
          comment: _commentCtl,
          isBirthday: _isBirthday,
          promotionId: _promotionId,
          subtotal: _subtotal,
          qtyTotal: _qtyTotal,
          saving: _saving,
          onTypeChanged: (t) {
            setState(() {
              _orderType = t;
              if (t == OrderType.takeaway) _tableId = null;
              _promotionId = null;
            });
          },
          onTableChanged: (id) => setState(() => _tableId = id),
          onBirthdayChanged: (v) => setState(() {
            _isBirthday = v;
            _promotionId = null;
          }),
          onPromotionChanged: (id) => setState(() => _promotionId = id),
          onIncrement: (id) {
            final line = _cart[id];
            if (line != null) _setQty(id, line.qty + 1);
          },
          onDecrement: (id) {
            final line = _cart[id];
            if (line != null) _setQty(id, line.qty - 1);
          },
          onRemove: (id) => _setQty(id, 0),
          onClear: _clearCart,
          onAccept: () => _save(context),
          calcDiscount: _calcDiscount,
        );
        if (isWide) {
          return Row(children: [
            Expanded(child: menuPane),
            const VerticalDivider(width: 1),
            SizedBox(width: 380, child: cartPane),
          ]);
        }
        // Узкий экран — корзина в нижней половине.
        return Column(children: [
          Expanded(child: menuPane),
          const Divider(height: 1),
          SizedBox(height: 360, child: cartPane),
        ]);
      })),
      ]),
    );
  }
}

/// Поле «Столик» в правой панели создания заказа. Открывает
/// модальный диалог с группировкой по залам/кабинкам — раньше тут
/// был плоский Dropdown, в котором столы из разных залов шли вперемешку.
class _TablePickerField extends StatelessWidget {
  const _TablePickerField({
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
    if (t == null) return '— Без столика —';
    final isCabin = (t.zoneType ?? '').toLowerCase() == 'cabin';
    if (isCabin) {
      // В кабинке нумерация не нужна — показываем имя кабинки.
      return (t.hallName?.isNotEmpty ?? false) ? t.hallName! : 'Кабинка';
    }
    final hall = (t.hallName?.isNotEmpty ?? false) ? ' · ${t.hallName}' : '';
    return 'Стол №${t.number}$hall';
  }

  Future<void> _open(BuildContext context) async {
    int? picked = tableId;
    final result = await showDialog<int?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Dialog(
          child: ConstrainedBox(
            constraints:
                adaptiveDialogConstraints(context, maxWidth: 720, maxHeight: 720),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Выбор стола',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600)),
                      ),
                      IconButton(
                        tooltip: 'Без столика',
                        onPressed: () => Navigator.of(ctx).pop(0),
                        icon: const Icon(Icons.do_not_disturb_alt),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: GroupedTablePicker(
                      tables: tables,
                      // На экране уже отфильтрованы свободные столы +
                      // текущий, повторный фильтр не нужен.
                      statusFilter: (_) => true,
                      selectedTableId: picked,
                      onSelected: (id) => setState(() => picked = id),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(null),
                        child: const Text('Отмена'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: picked == null
                            ? null
                            : () => Navigator.of(ctx).pop(picked),
                        child: const Text('Выбрать'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // result == 0 — «без столика», null — отмена, остальное — id стола.
    if (result == null) return;
    onChanged(result == 0 ? null : result);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _open(context),
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Столик',
          isDense: true,
          suffixIcon: Icon(Icons.arrow_drop_down),
        ),
        child: Text(_label(), overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

class _CartLine {
  _CartLine({required this.item, required this.qty});
  final MenuItem item;
  int qty;
}

class _MenuPane extends StatelessWidget {
  const _MenuPane({
    required this.menuAsync,
    required this.catsAsync,
    required this.activeCategory,
    required this.search,
    required this.searchCtl,
    required this.showComposition,
    required this.onCategorySelected,
    required this.onSearchChanged,
    required this.onPick,
  });

  final AsyncValue<List<MenuItem>> menuAsync;
  final AsyncValue<List<MenuCategory>> catsAsync;
  final String? activeCategory;
  final String search;
  final TextEditingController searchCtl;
  final bool showComposition;
  final ValueChanged<String?> onCategorySelected;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<MenuItem> onPick;

  @override
  Widget build(BuildContext context) {
    final cats = catsAsync.valueOrNull ?? const <MenuCategory>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _CatChip(
                        label: 'Все',
                        emoji: '🍽️',
                        active: activeCategory == null,
                        onTap: () => onCategorySelected(null),
                      ),
                      for (final c in cats) ...[
                        const SizedBox(width: 6),
                        _CatChip(
                          label: c.name,
                          emoji: c.emoji,
                          active: activeCategory == c.key,
                          onTap: () => onCategorySelected(c.key),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 240,
                child: TextField(
                  controller: searchCtl,
                  onChanged: onSearchChanged,
                  decoration: const InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.search, size: 20),
                    hintText: 'Поиск блюда',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: menuAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Ошибка меню: $e')),
              data: (items) {
                // На вкладке «Все» без поиска — плитки категорий.
                // Нажатие на плитку открывает блюда этой категории.
                // При поиске или выбранной категории — сразу блюда.
                final showCategoryTiles =
                    activeCategory == null && search.trim().isEmpty;
                if (showCategoryTiles) {
                  if (cats.isEmpty) {
                    return const Center(
                      child: Text(
                        'Категории меню не настроены',
                        style: AppTextStyles.bodyMuted,
                      ),
                    );
                  }
                  // Считаем количество доступных блюд в каждой категории,
                  // чтобы отображать на плитке.
                  final counts = <String, int>{};
                  for (final m in items) {
                    if (!m.isAvailable) continue;
                    counts[m.category] = (counts[m.category] ?? 0) + 1;
                  }
                  return LayoutBuilder(builder: (ctx, bc) {
                    final cols = (bc.maxWidth / 180).floor().clamp(2, 8);
                    return GridView.builder(
                      padding: const EdgeInsets.only(right: 6, bottom: 16),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 1.1,
                      ),
                      itemCount: cats.length,
                      itemBuilder: (_, i) {
                        final c = cats[i];
                        return _CategoryTile(
                          name: c.name,
                          emoji: c.emoji,
                          count: counts[c.key] ?? 0,
                          onTap: () => onCategorySelected(c.key),
                        );
                      },
                    );
                  });
                }
                final filtered = items.where((m) {
                  if (!m.isAvailable) return false;
                  if (activeCategory != null && m.category != activeCategory) {
                    return false;
                  }
                  if (search.isNotEmpty) {
                    final q = search.toLowerCase();
                    return m.nameRu.toLowerCase().contains(q);
                  }
                  return true;
                }).toList();
                if (filtered.isEmpty) {
                  return const Center(
                    child: Text(
                      'Блюд не найдено',
                      style: AppTextStyles.bodyMuted,
                    ),
                  );
                }
                return LayoutBuilder(builder: (ctx, bc) {
                  final cols = (bc.maxWidth / 170).floor().clamp(2, 8);
                  return GridView.builder(
                    padding: const EdgeInsets.only(right: 6, bottom: 16),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.85,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) => _DishCard(
                      item: filtered[i],
                      showComposition: showComposition,
                      onTap: () => onPick(filtered[i]),
                    ),
                  );
                });
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CatChip extends StatelessWidget {
  const _CatChip({
    required this.label,
    required this.emoji,
    required this.active,
    required this.onTap,
  });
  final String label;
  final String emoji;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text('$emoji $label'),
      selected: active,
      onSelected: (_) => onTap(),
      selectedColor: cs.primary.withValues(alpha: 0.18),
      labelStyle: TextStyle(
        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
        color: active ? cs.primary : cs.onSurface,
      ),
      side: BorderSide(
          color: active ? cs.primary : cs.outlineVariant, width: 1),
    );
  }
}

/// Плитка категории на вкладке «Все». Показывает эмодзи, название
/// и счётчик доступных блюд. Клик — открывает блюда этой категории.
class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.name,
    required this.emoji,
    required this.count,
    required this.onTap,
  });
  final String name;
  final String emoji;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(emoji.isEmpty ? '🍽️' : emoji,
                  style: const TextStyle(fontSize: 44)),
              const SizedBox(height: 8),
              Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 4),
              Text(
                count == 1 ? '1 блюдо' : '$count блюд',
                style: TextStyle(
                    color: cs.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DishCard extends ConsumerWidget {
  const _DishCard({
    required this.item,
    required this.showComposition,
    required this.onTap,
  });
  final MenuItem item;
  final bool showComposition;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final raw = item.imageUrl;
    final url = (raw != null && raw.isNotEmpty)
        ? ref.read(apiClientProvider).resolveAssetUrl(raw)
        : null;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: cs.surfaceContainerHighest,
                child: url != null
                    ? CachedNetworkImage(
                        imageUrl: url,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => _Emoji(item.emoji),
                        placeholder: (_, __) => _Emoji(item.emoji),
                      )
                    : _Emoji(item.emoji),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
              child: Text(
                item.nameRu,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      formatMoney(item.price),
                      style: TextStyle(
                          color: cs.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14),
                    ),
                  ),
                  if (showComposition)
                    InkWell(
                      onTap: () => showCompositionDialog(context, item),
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Icon(Icons.info_outline,
                            size: 18, color: cs.onSurfaceVariant),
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
}

class _Emoji extends StatelessWidget {
  const _Emoji(this.value);
  final String value;
  @override
  Widget build(BuildContext context) => Center(
        child: Text(value, style: const TextStyle(fontSize: 48)),
      );
}

class _CartPane extends ConsumerStatefulWidget {
  const _CartPane({
    required this.cart,
    required this.orderType,
    required this.tableId,
    required this.tablesAsync,
    required this.waiterName,
    required this.comment,
    required this.isBirthday,
    required this.promotionId,
    required this.subtotal,
    required this.qtyTotal,
    required this.saving,
    required this.onTypeChanged,
    required this.onTableChanged,
    required this.onBirthdayChanged,
    required this.onPromotionChanged,
    required this.onIncrement,
    required this.onDecrement,
    required this.onRemove,
    required this.onClear,
    required this.onAccept,
    required this.calcDiscount,
  });

  final Map<int, _CartLine> cart;
  final OrderType orderType;
  final int? tableId;
  final AsyncValue<List<TableInfo>> tablesAsync;
  final String waiterName;
  final TextEditingController comment;
  final bool isBirthday;
  final int? promotionId;
  final double subtotal;
  final int qtyTotal;
  final bool saving;
  final ValueChanged<OrderType> onTypeChanged;
  final ValueChanged<int?> onTableChanged;
  final ValueChanged<bool> onBirthdayChanged;
  final ValueChanged<int?> onPromotionChanged;
  final ValueChanged<int> onIncrement;
  final ValueChanged<int> onDecrement;
  final ValueChanged<int> onRemove;
  final VoidCallback onClear;
  final VoidCallback onAccept;
  final double Function(List<Promotion>) calcDiscount;

  @override
  ConsumerState<_CartPane> createState() => _CartPaneState();
}

class _CartPaneState extends ConsumerState<_CartPane> {
  List<Promotion> _promos = const [];
  bool _loadingPromos = false;
  String? _lastQuery; // ключ для дебаунса/повтора запроса

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeReloadPromos();
  }

  @override
  void didUpdateWidget(covariant _CartPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybeReloadPromos();
  }

  void _maybeReloadPromos() {
    if (widget.cart.isEmpty) {
      if (_promos.isNotEmpty) setState(() => _promos = const []);
      return;
    }
    final key =
        '${widget.subtotal.toStringAsFixed(0)}|${widget.orderType.api}|${widget.isBirthday}';
    if (key == _lastQuery) return;
    _lastQuery = key;
    _loadingPromos = true;
    final api = ref.read(promotionsApiProvider);
    api.list().then((all) {
      if (!mounted) return;
      // Фильтрация на клиенте: тип заказа, минимальная сумма, ДР, активность.
      final filtered = all.where((p) {
        if (!p.isActive) return false;
        final pfor = p.orderFor;
        if (pfor == 'dine' && widget.orderType != OrderType.dine) return false;
        if (pfor == 'takeaway' &&
            widget.orderType != OrderType.takeaway) return false;
        if (p.birthday && !widget.isBirthday) return false;
        if (p.minAmount > 0 && widget.subtotal < p.minAmount) return false;
        return true;
      }).toList();
      setState(() {
        _promos = filtered;
        _loadingPromos = false;
      });
    }).catchError((_) {
      if (!mounted) return;
      setState(() {
        _promos = const [];
        _loadingPromos = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tables = widget.tablesAsync.valueOrNull ?? const <TableInfo>[];
    // Можно занять только свободные столы или тот, что уже выбран.
    final availableTables = tables.where((t) {
      if (t.id == widget.tableId) return true;
      return t.status == TableStatus.empty;
    }).toList();
    final discount = widget.calcDiscount(_promos);
    final total = (widget.subtotal - discount).clamp(0.0, double.infinity);

    return Container(
      color: cs.surface,
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text('🛒  Новый заказ',
                      style: AppTextStyles.h3.copyWith(color: cs.onSurface)),
                ),
                Text('${widget.qtyTotal} поз.',
                    style: AppTextStyles.captionOf(context)),
              ],
            ),
          ),
          const Divider(height: 1),

          // Settings block
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<OrderType>(
                  segments: const [
                    ButtonSegment(
                        value: OrderType.dine,
                        label: Text('🪑 В зале')),
                    ButtonSegment(
                        value: OrderType.takeaway,
                        label: Text('🥡 На вынос')),
                  ],
                  selected: {widget.orderType},
                  onSelectionChanged: (v) => widget.onTypeChanged(v.first),
                ),
                const SizedBox(height: 10),
                if (widget.orderType == OrderType.dine)
                  _TablePickerField(
                    tables: availableTables,
                    tableId: widget.tableId,
                    onChanged: widget.onTableChanged,
                  ),
                const SizedBox(height: 8),
                TextField(
                  controller: widget.comment,
                  decoration: const InputDecoration(
                    labelText: 'Комментарий',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  value: widget.isBirthday,
                  onChanged: (v) => widget.onBirthdayChanged(v ?? false),
                  title: const Text('🎂  День рождения клиента'),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.person_outline, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Официант: ${widget.waiterName}',
                        style: AppTextStyles.captionOf(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_promos.isNotEmpty || _loadingPromos)
                  DropdownButtonFormField<int?>(
                    value: widget.promotionId,
                    isDense: true,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: '🏷 Акция',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('— Без акции —',
                            overflow: TextOverflow.ellipsis),
                      ),
                      for (final p in _promos)
                        DropdownMenuItem<int?>(
                          value: p.id,
                          child: Text(
                            _promoLabel(p),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: widget.onPromotionChanged,
                  ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Cart items
          Expanded(
            child: widget.cart.isEmpty
                ? const Center(
                    child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      '🛒\nДобавьте блюда из меню',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMuted,
                    ),
                  ))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                    children: [
                      for (final entry in widget.cart.entries)
                        _CartTile(
                          line: entry.value,
                          onPlus: () => widget.onIncrement(entry.key),
                          onMinus: () => widget.onDecrement(entry.key),
                          onRemove: () => widget.onRemove(entry.key),
                        ),
                    ],
                  ),
          ),

          const Divider(height: 1),

          // Footer
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text('Сумма', style: AppTextStyles.captionOf(context)),
                    const Spacer(),
                    Text(formatMoney(widget.subtotal),
                        style: AppTextStyles.body),
                  ],
                ),
                if (discount > 0) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text('Скидка',
                          style: AppTextStyles.captionOf(context)
                              .copyWith(color: AppColors.success)),
                      const Spacer(),
                      Text('-${formatMoney(discount)}',
                          style: const TextStyle(
                              color: AppColors.success,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Итого',
                        style: AppTextStyles.h3
                            .copyWith(color: cs.onSurface)),
                    const Spacer(),
                    Text(
                      formatMoney(total),
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: cs.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: widget.cart.isEmpty || widget.saving
                      ? null
                      : widget.onAccept,
                  icon: widget.saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check),
                  label: const Text('Принять заказ'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    backgroundColor: AppColors.success,
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: widget.cart.isEmpty ? null : widget.onClear,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Очистить'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _promoLabel(Promotion p) {
    final base = p.name.isEmpty ? 'Акция' : p.name;
    switch (p.promoType) {
      case 'discount':
        return '$base (-${p.percent.toStringAsFixed(0)}%)';
      case 'amount_discount':
        return '$base (-${p.percent.toStringAsFixed(0)}% от ${formatMoney(p.minAmount)})';
      case 'buy_n_get':
        return '$base (подарок)';
      default:
        return base;
    }
  }
}

class _CartTile extends StatelessWidget {
  const _CartTile({
    required this.line,
    required this.onPlus,
    required this.onMinus,
    required this.onRemove,
  });
  final _CartLine line;
  final VoidCallback onPlus;
  final VoidCallback onMinus;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(line.item.nameRu,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13)),
                Text(
                  '${formatMoney(line.item.price)} × ${line.qty}  =  ${formatMoney(line.item.price * line.qty)}',
                  style: AppTextStyles.captionOf(context),
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 20,
            onPressed: onMinus,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 22,
            child: Text('${line.qty}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 20,
            onPressed: onPlus,
            icon: const Icon(Icons.add),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            onPressed: onRemove,
            color: AppColors.danger,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}
