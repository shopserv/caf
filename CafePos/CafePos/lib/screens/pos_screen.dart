import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/ru.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../state/cart_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/grouped_table_picker.dart';
import '../widgets/virtual_keyboard.dart';

/// Основной POS-экран (как на макете): меню + корзина.
///
/// Левая часть — категории, сетка блюд, поиск.
/// Правая — текущий заказ, тип (зал/вынос), официант, позиции, Subtotal, Fee,
/// Total, кнопки Debt / Free / Discount / Hold / Pay Card / Pay Cash.
class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  /// Ключ текущей категории.
  /// - null → показываем сетку категорий (экран «Все»).
  /// - иначе → показываем блюда выбранной категории (+ кнопка «Назад»).
  String? _selectedCategoryKey;
  final _search = TextEditingController();
  bool _ensuredWaiter = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final app = context.read<AppState>();
      final cart = context.read<CartState>();
      cart.setWaiter(app.user?.id, app.user?.fullName);
      if (app.menu.isEmpty) app.refreshMenu();
      if (app.categories.isEmpty) app.refreshCategories();
      if (app.tables.isEmpty) app.refreshTables();
      _ensuredWaiter = true;
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<MenuItem> get _filteredItems {
    final app = context.watch<AppState>();
    Iterable<MenuItem> items = app.menu.where((i) => i.isAvailable);
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty && _selectedCategoryKey != null) {
      items = items.where((i) => i.category == _selectedCategoryKey);
    }
    if (q.isNotEmpty) {
      items = items.where((i) => i.nameRu.toLowerCase().contains(q));
    }
    return items.toList();
  }

  /// true — если сейчас должен быть виден экран категорий
  /// (выбран режим «Все» и пользователь не ввёл поисковый запрос).
  bool get _showingCategories =>
      _selectedCategoryKey == null && _search.text.trim().isEmpty;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, c) {
      final narrow = c.maxWidth < 900;
      if (narrow) {
        return DefaultTabController(
          length: 2,
          child: Column(
            children: [
              Container(
                color: AppColors.surface,
                child: TabBar(
                  indicatorColor: AppColors.gold,
                  labelColor: AppColors.gold,
                  unselectedLabelColor: AppColors.textDim,
                  tabs: [
                    Tab(text: 'Меню'),
                    Tab(text: 'Заказ'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _buildMenuPanel(),
                    _buildCartPanel(),
                  ],
                ),
              ),
            ],
          ),
        );
      }
      return Row(
        children: [
          Expanded(flex: 3, child: _buildMenuPanel()),
          Container(width: 1, color: AppColors.border2),
          SizedBox(
            width: c.maxWidth < 1400 ? 380 : 460,
            child: _buildCartPanel(),
          ),
        ],
      );
    });
  }

  Widget _buildMenuPanel() {
    final app = context.watch<AppState>();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(
            children: [
              // Когда открыта конкретная категория — показываем «Назад».
              if (!_showingCategories && _selectedCategoryKey != null) ...[
                PillButton(
                  label: 'Назад',
                  icon: Icons.arrow_back,
                  onTap: () => setState(() {
                    _selectedCategoryKey = null;
                    _search.clear();
                  }),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      PillButton(
                        label: L.all,
                        emoji: '∷',
                        selected: _showingCategories,
                        onTap: () => setState(() {
                          _selectedCategoryKey = null;
                          _search.clear();
                        }),
                      ),
                      const SizedBox(width: 8),
                      for (final c in app.categories) ...[
                        PillButton(
                          label: c.name,
                          emoji: c.emoji,
                          selected: _selectedCategoryKey == c.key,
                          onTap: () =>
                              setState(() => _selectedCategoryKey = c.key),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 260,
                child: VirtualKeyboardField(
                  controller: _search,
                  hint: L.searchMenu,
                  icon: Icons.search,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: _showingCategories
                ? _buildCategoryGrid(app)
                : _buildGrid(app),
          ),
        ),
      ],
    );
  }

  /// Сетка категорий — показывается, когда выбран режим «Все».
  /// Тап по категории открывает блюда этой категории.
  Widget _buildCategoryGrid(AppState app) {
    final cats = app.categories;
    if (cats.isEmpty) {
      return Center(
        child: Text(L.loading,
            style: TextStyle(color: AppColors.textMuted)),
      );
    }
    // Считаем количество блюд в каждой категории.
    final counts = <String, int>{};
    for (final i in app.menu.where((x) => x.isAvailable)) {
      counts[i.category] = (counts[i.category] ?? 0) + 1;
    }
    return LayoutBuilder(
      builder: (ctx, c) {
        final cross = (c.maxWidth / 220).floor().clamp(2, 5);
        return GridView.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cross,
            childAspectRatio: 1.1,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: cats.length,
          itemBuilder: (_, i) {
            final cat = cats[i];
            final n = counts[cat.key] ?? 0;
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () =>
                  setState(() => _selectedCategoryKey = cat.key),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border2),
                ),
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(cat.emoji,
                        style: const TextStyle(fontSize: 40)),
                    const SizedBox(height: 10),
                    Text(
                      cat.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: AppColors.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text('$n поз.',
                        style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildGrid(AppState app) {
    final items = _filteredItems;
    if (items.isEmpty) {
      return Center(
        child: Text(
          app.menu.isEmpty ? L.loading : 'Нет блюд в выбранной категории',
          style: TextStyle(color: AppColors.textMuted),
        ),
      );
    }
    return LayoutBuilder(
      builder: (ctx, c) {
        final cross = (c.maxWidth / 210).floor().clamp(2, 6);
        return GridView.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cross,
            childAspectRatio: 0.92,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: items.length,
          itemBuilder: (_, i) =>
              _MenuCard(item: items[i], onTap: () => _addToCart(items[i])),
        );
      },
    );
  }

  void _addToCart(MenuItem item) {
    context.read<CartState>().add(item);
  }

  Widget _buildCartPanel() {
    final cart = context.watch<CartState>();
    final app = context.watch<AppState>();
    final tableLabel = cart.tableNumber == null
        ? L.noTable
        : '${L.table} ${cart.tableNumber}';

    return Container(
      color: AppColors.bg,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.table_bar_outlined, color: AppColors.gold),
              const SizedBox(width: 8),
              Text(
                tableLabel,
                style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 22,
                    fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => _pickTable(),
                icon: Icon(Icons.edit_outlined,
                    color: AppColors.textDim, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: L.dineIn,
                  icon: Icons.restaurant_outlined,
                  selected: cart.orderType == 'dine',
                  onTap: () => cart.setOrderType('dine'),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PillButton(
                  label: L.takeaway,
                  icon: Icons.shopping_bag_outlined,
                  selected: cart.orderType == 'takeaway',
                  onTap: () => cart.setOrderType('takeaway'),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.person_outline,
                  color: AppColors.textMuted, size: 18),
              const SizedBox(width: 6),
              Text('${L.waiter}:',
                  style: TextStyle(color: AppColors.textMuted)),
              const SizedBox(width: 6),
              Flexible(
                child: GestureDetector(
                  onTap: _ensuredWaiter ? _pickWaiter : null,
                  child: Text(
                    cart.waiterName ?? app.user?.fullName ?? '—',
                    style: const TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          Divider(color: AppColors.border2, height: 24),
          Expanded(child: _buildCartItems(cart)),
          Divider(color: AppColors.border2, height: 20),
          _buildTotals(cart),
          const SizedBox(height: 10),
          _buildActions(cart),
        ],
      ),
    );
  }

  Widget _buildCartItems(CartState cart) {
    if (cart.isEmpty) {
      return Center(
        child: Text('Корзина пуста',
            style: TextStyle(color: AppColors.textMuted)),
      );
    }
    return ListView.separated(
      itemCount: cart.lines.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (_, i) {
        final line = cart.lines[i];
        return Row(
          children: [
            _MiniButton(
              icon: Icons.remove,
              onTap: () => cart.dec(line.item.id),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 28,
              child: Text('${line.qty}x',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.text,
                      fontWeight: FontWeight.w700,
                      fontSize: 15)),
            ),
            const SizedBox(width: 6),
            _MiniButton(
              icon: Icons.add,
              onTap: () => cart.inc(line.item.id),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                line.item.nameRu,
                style: TextStyle(color: AppColors.text, fontSize: 14),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '${line.subtotal.toStringAsFixed(2)} m',
              style: const TextStyle(
                color: AppColors.gold,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            IconButton(
              onPressed: () => cart.remove(line.item.id),
              icon: Icon(Icons.delete_outline,
                  color: AppColors.textMuted, size: 18),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTotals(CartState cart) {
    return Column(
      children: [
        _totalRow(L.subtotal, cart.subtotal),
        _totalRow(
            '${L.serviceFee} (${cart.serviceFeePercent.toStringAsFixed(0)}%)',
            cart.serviceFee),
        Divider(color: AppColors.border2, height: 20),
        Row(
          children: [
            const Text(L.total,
                style: TextStyle(
                    color: AppColors.gold,
                    fontSize: 22,
                    fontWeight: FontWeight.w800)),
            const Spacer(),
            Text(
              '${cart.total.toStringAsFixed(2)} m',
              style: const TextStyle(
                color: AppColors.gold,
                fontSize: 28,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _totalRow(String label, double value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(label, style: TextStyle(color: AppColors.textDim)),
          const Spacer(),
          Text('${value.toStringAsFixed(2)} m',
              style: TextStyle(color: AppColors.text)),
        ],
      ),
    );
  }

  Widget _buildActions(CartState cart) {
    final disabled = cart.isEmpty;
    // На стадии создания заказа кассир раньше видел 7 кнопок:
    // «Принять / В долг / Бесплатно / Скидка / Отложить / Картой / Налично».
    // По требованию владельца оставлена только «Принять заказ» — оплата
    // и долг переведены в отдельный экран «Закрытие заказа», там же
    // настраивается скидка и способ оплаты (как в десктопе).
    //
    // Дополнительный переключатель «День рождения» помечает заказ
    // как именинника — по нему кухня/официант понимают, что нужно
    // подать комплимент / поздравить гостя. Флаг уходит в API
    // вместе с createOrder (cart.isBirthday → is_birthday).
    return Column(
      children: [
        _BirthdayToggle(
          value: cart.isBirthday,
          onChanged: disabled ? null : (v) => cart.setBirthday(v),
        ),
        const SizedBox(height: 10),
        _ActionButton(
          icon: Icons.check_circle_outline,
          label: 'Принять заказ',
          color: AppColors.gold,
          textColor: Colors.black,
          disabled: disabled,
          onTap: _acceptOrder,
          height: 64,
        ),
      ],
    );
  }

  Future<void> _pickTable() async {
    final app = context.read<AppState>();
    await app.refreshTables();
    if (!mounted) return;
    final selected = await showDialog<TableInfo?>(
      context: context,
      builder: (_) => const _TablePickerDialog(),
    );
    if (!mounted) return;
    if (selected != null) {
      context.read<CartState>().setTable(selected.id, selected.number);
    } else {
      // sentinel for null -> Без стола
      context.read<CartState>().setTable(null, null);
    }
  }

  Future<void> _pickWaiter() async {
    final app = context.read<AppState>();
    await app.refreshEmployees();
    if (!mounted) return;
    final selected = await showDialog<Employee>(
      context: context,
      builder: (_) => const _WaiterPickerDialog(),
    );
    if (selected != null && mounted) {
      context.read<CartState>().setWaiter(selected.id, selected.fullName);
    }
  }

  /// Проверяет, что либо выбран стол, либо выставлен режим «На вынос».
  /// Если ни то, ни другое — открывает диалог выбора стола и
  /// возвращает false (пользователь должен пересмотреть выбор
  /// перед повторным нажатием действия).
  Future<bool> _ensureTableOrTakeaway() async {
    final cart = context.read<CartState>();
    if (cart.orderType == 'takeaway') return true;
    if (cart.tableId != null) return true;
    // Заказ в зале без выбранного стола — запрашиваем стол.
    showToast(
      context,
      'Выберите стол или отметьте «На вынос»',
      error: true,
    );
    await _pickTable();
    final cartAfter = context.read<CartState>();
    return cartAfter.tableId != null || cartAfter.orderType == 'takeaway';
  }

  /// Создаёт заказ из текущей корзины и сразу переводит его в «Готовится»,
  /// чтобы повар/бар увидели его в разделе «Заказы».
  Future<void> _acceptOrder() async {
    final app = context.read<AppState>();
    final cart = context.read<CartState>();
    if (cart.isEmpty) return;
    if (app.cashbox?.isOpen != true) {
      showToast(context,
          'Касса закрыта. Откройте кассу перед приёмом заказов.',
          error: true);
      return;
    }
    if (!await _ensureTableOrTakeaway()) return;
    try {
      final order = await app.api.createOrder(
        tableId: cart.tableId,
        waiterId: cart.waiterId ?? app.user?.id,
        orderType: cart.orderType,
        items: cart.toApiItems(),
        clientName: cart.clientName,
        clientPhone: cart.clientPhone,
        comment: cart.comment,
        isBirthday: cart.isBirthday,
      );
      await app.api.updateOrderStatus(order.id, 'cooking');
      cart.clear();
      await app.refreshActiveOrders();
      await app.refreshTables();
      if (!mounted) return;
      showToast(context, 'Заказ #${order.orderNumber} принят');
    } on ApiException catch (e) {
      if (!mounted) return;
      showToast(context, e.message, error: true);
    }
  }

}

class _MenuCard extends StatelessWidget {
  final MenuItem item;
  final VoidCallback onTap;
  const _MenuCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Center(
                  child: _menuImage(item),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                item.nameRu,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: AppColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                '${item.price.toStringAsFixed(2)} m',
                style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 15,
                    fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuImage(MenuItem item) {
    final raw = item.imageUrl;
    if (raw != null && raw.isNotEmpty) {
      return Builder(builder: (ctx) {
        final api = Provider.of<AppState>(ctx, listen: false).api;
        final abs = api.absoluteUrl(raw);
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            abs ?? raw,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _fallback(),
          ),
        );
      });
    }
    return _fallback();
  }

  Widget _fallback() => Text(
        item.emoji,
        style: const TextStyle(fontSize: 56),
      );
}

class _MiniButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _MiniButton({required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface3,
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: AppColors.border2),
          ),
          child: Icon(icon, size: 16, color: AppColors.text),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback? onTap;
  final bool disabled;
  final double height;
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.textColor,
    this.onTap,
    this.disabled = false,
    this.height = 50,
  });
  @override
  Widget build(BuildContext context) {
    final bg = disabled ? AppColors.surface3 : color;
    final fg = disabled ? AppColors.textMuted : textColor;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: disabled ? null : onTap,
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      color: fg, fontWeight: FontWeight.w700, fontSize: 14)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TablePickerDialog extends StatelessWidget {
  const _TablePickerDialog();
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Dialog(
      backgroundColor: AppColors.surface,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Выберите стол',
                      style: TextStyle(
                        color: AppColors.gold,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close, color: AppColors.text),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: POSGroupedTablePicker(
                  tables: app.tables,
                  selectedTableId: null,
                  allowNoTable: true,
                  onNoTable: () => Navigator.pop(context, null),
                  onSelected: (id) {
                    final t = app.tables.firstWhere((x) => x.id == id);
                    Navigator.pop(context, t);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WaiterPickerDialog extends StatelessWidget {
  const _WaiterPickerDialog();
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final waiters = app.employees
        .where((e) => e.isActive && e.role == 'waiter')
        .toList();
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text(L.selectWaiter,
          style: TextStyle(color: AppColors.gold)),
      content: SizedBox(
        width: 360,
        height: 400,
        child: waiters.isEmpty
            ? Center(
                child: Text('Нет активных официантов',
                    style: TextStyle(color: AppColors.textMuted)))
            : ListView(
                children: [
                  for (final w in waiters)
                    ListTile(
                      leading: const Icon(Icons.person, color: AppColors.gold),
                      title: Text(w.fullName,
                          style: TextStyle(color: AppColors.text)),
                      onTap: () => Navigator.pop(context, w),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(L.cancel)),
      ],
    );
  }
}

/// Переключатель «День рождения» рядом с кнопкой «Принять заказ».
/// Когда включён — флаг уходит в API (`is_birthday=true`), а на чеке /
/// у официанта подсвечивается, что заказ для именинника. Сделан
/// крупным, прижатым к правому краю — удобно нажимать пальцем.
class _BirthdayToggle extends StatelessWidget {
  const _BirthdayToggle({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final disabled = onChanged == null;
    final bg = value
        ? AppColors.accent.withValues(alpha: 0.16)
        : AppColors.surface2;
    final border = value ? AppColors.accent : AppColors.border2;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: disabled ? null : () => onChanged!(!value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border, width: value ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Icon(
                Icons.cake_outlined,
                color: value ? AppColors.accent : AppColors.textDim,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'День рождения',
                      style: TextStyle(
                        color: value ? AppColors.accent : AppColors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Заказ-комплимент имениннику',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                activeColor: AppColors.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
