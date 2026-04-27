import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/dashboard_api.dart';
import '../../core/api/shift_api.dart';
import '../../core/api/terminals_api.dart';
import '../../core/auth.dart';
import '../../core/layout.dart';
import '../../core/models/models.dart';
import '../../core/pdf_export.dart';
import '../../core/providers/dashboard_providers.dart';
import '../../core/providers/shift_providers.dart';
import '../../core/providers/table_scheme.dart';
import '../../core/theme.dart';
import '../../router/routes.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/kpi_card.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_chip.dart';
import '../orders/receipts_list_dialog.dart';
import 'dashboard_dialogs.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(dashboardProvider);
    final shift = ref.watch(shiftStatusProvider);
    final bp = AppBreakpoints.of(context);
    final user = ref.watch(authSessionProvider).user;
    final canCreateOrder = user?.canAccess('pos') ?? false;

    return Scaffold(
      floatingActionButton: canCreateOrder
          ? FloatingActionButton.extended(
              onPressed: () => context.go(AppRoutes.pos),
              icon: const Icon(Icons.add_shopping_cart),
              label: const Text('Новый заказ'),
            )
          : null,
      appBar: AppBar(
        title: const Text('Дашборд'),
        actions: [
          if (!bp.isCompact)
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: _ShiftButton(shift: shift, compact: false),
            )
          else
            _ShiftButton(shift: shift, compact: true),
          IconButton(
            onPressed: () {
              ref.invalidate(dashboardProvider);
              ref.invalidate(shiftStatusProvider);
              ref.invalidate(activeTerminalsProvider);
            },
            icon: const Icon(Icons.refresh),
            tooltip: 'Обновить',
          ),
          IconButton(
            tooltip: 'Журнал чеков',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => const ReceiptsListDialog(),
              );
            },
          ),
          PopupMenuButton<String>(
            tooltip: 'PDF-отчёты',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onSelected: (v) async {
              final snap = snapshot.valueOrNull;
              final sh = shift.valueOrNull;
              if (snap == null) return;
              try {
                if (v == 'z') {
                  await PdfExport.printShiftReport(
                    data: snap,
                    shift: sh ?? const ShiftStatus(isOpen: false),
                  );
                } else if (v == 'fin') {
                  await PdfExport.printDailyFinance(data: snap);
                }
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Ошибка PDF: $e')));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'z',
                child: Text('Z-отчёт по смене'),
              ),
              PopupMenuItem(
                value: 'fin',
                child: Text('Дневной финансовый'),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: snapshot.when(
          data: (data) => _DashboardBody(key: const ValueKey('data'), data: data),
          loading: () => const _DashboardSkeleton(key: ValueKey('skel')),
          error: (e, _) => _ErrorView(
            key: const ValueKey('err'),
            message: '$e',
            onRetry: () => ref.invalidate(dashboardProvider),
          ),
        ),
      ),
    );
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody({super.key, required this.data});

  final DashboardSnapshot data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(builder: (context, c) {
      final bp = AppBreakpoints.fromWidth(c.maxWidth);
      final cross = AppBreakpoints.columns(bp,
          compact: 1, medium: 2, expanded: 3, large: 4);
      final aspect = bp.isCompact ? 2.6 : 2.2;
      return SingleChildScrollView(
        padding: AppBreakpoints.pagePadding(bp),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Сегодня', style: AppTextStyles.h2),
                _OnlineChip(),
              ],
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: cross,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: aspect,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                KpiCard(
                  title: 'Выручка',
                  value: formatMoney(data.totalRevenue),
                  icon: Icons.trending_up,
                  subtitle: 'оплачено: ${formatMoney(data.cash + data.card + data.transfer)}',
                ),
                KpiCard(
                  title: 'Активные заказы',
                  value: '${data.activeOrdersCount}',
                  icon: Icons.receipt_long,
                  accent: AppColors.statusInProgress,
                  subtitle: 'средний чек: ${formatMoney(data.avgCheck)}',
                ),
                KpiCard(
                  title: 'Долги к получению',
                  value: formatMoney(data.clientDebtTotal),
                  icon: Icons.credit_card_off,
                  accent: AppColors.danger,
                  subtitle: 'поставщикам: ${formatMoney(data.supplierDebtTotal)}',
                ),
                KpiCard(
                  title: 'Чистая прибыль',
                  value: formatMoney(data.netProfit),
                  icon: Icons.account_balance_wallet_outlined,
                  accent: data.netProfit >= 0 ? AppColors.success : AppColors.danger,
                  subtitle: 'расходы: ${formatMoney(data.totalExpenses)}',
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Активные заказы', style: AppTextStyles.h3),
                TextButton.icon(
                  onPressed: () => context.go(AppRoutes.orders),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Все'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.activeOrders.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                    child: Text('Нет активных заказов',
                        style: AppTextStyles.bodyMuted),
                  ),
                ),
              )
            else
              SizedBox(
                height: 150,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: data.activeOrders.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) =>
                      _OrderMiniCard(order: data.activeOrders[i]),
                ),
              ),
            if (data.tables.isNotEmpty) ...[
              const SizedBox(height: 24),
              _TablesByHall(
                tables: data.tables,
                halls: data.halls,
              ),
            ],
          ],
        ),
      );
    });
  }
}

class _TablesByHall extends ConsumerStatefulWidget {
  const _TablesByHall({required this.tables, required this.halls});
  final List<TableInfo> tables;
  final List<HallInfo> halls;

  @override
  ConsumerState<_TablesByHall> createState() => _TablesByHallState();
}

class _TablesByHallState extends ConsumerState<_TablesByHall> {
  /// Пользовательский переключатель режима. По умолчанию — сетка
  /// (false). Если в схеме есть расставленные столы, пользователь
  /// может вручную переключиться на «Схему» через сегмент-контрол.
  bool? _schemeMode = false;

  /// Считаем зал «кабинкой», если у него ``zone_type == 'cabin'``,
  /// либо (для старых данных) в названии есть слово «кабин».
  /// Все такие залы сливаются в одну общую группу «Кабинки» с шапкой
  /// «N кабинок · M столов · до K чел.».
  static bool _isCabinHall(HallInfo h, List<TableInfo> tables) {
    if (h.zoneType.toLowerCase() == 'cabin') return true;
    final name = h.name.toLowerCase();
    if (name.contains('кабин')) return true;
    return tables.any(
      (t) => (t.zoneType ?? '').toLowerCase() == 'cabin',
    );
  }

  @override
  Widget build(BuildContext context) {
    final byHall = <int, List<TableInfo>>{};
    for (final t in widget.tables) {
      byHall.putIfAbsent(t.hallId, () => []).add(t);
    }
    for (final list in byHall.values) {
      list.sort((a, b) => a.number.compareTo(b.number));
    }
    final hallById = {for (final h in widget.halls) h.id: h};
    final hallNames = {for (final h in widget.halls) h.id: h.name};

    // Делим залы на «обычные» и «кабинки».
    final cabinHallIds = <int>[];
    final normalHallIds = <int>[];
    for (final id in byHall.keys) {
      final hall = hallById[id];
      if (hall != null && _isCabinHall(hall, byHall[id]!)) {
        cabinHallIds.add(id);
      } else {
        normalHallIds.add(id);
      }
    }
    normalHallIds.sort((a, b) =>
        (hallNames[a] ?? '').compareTo(hallNames[b] ?? ''));
    cabinHallIds.sort((a, b) =>
        (hallNames[a] ?? '').compareTo(hallNames[b] ?? ''));

    final cabinTables = [
      for (final id in cabinHallIds) ...byHall[id]!,
    ]..sort((a, b) => a.number.compareTo(b.number));
    final cabinTotalCapacity = cabinTables.fold<int>(
      0,
      (sum, t) => sum + t.capacity,
    );

    final scheme = ref.watch(tableSchemeProvider);
    final hasAnySlot = widget.tables.any((t) => scheme.slots.containsKey(t.id));
    final showScheme = _schemeMode ?? hasAnySlot;

    Widget tilesWrap(List<TableInfo> list) => Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final t in list) _TableTile(table: t)],
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          const Text('Столы', style: AppTextStyles.h3),
          const Spacer(),
          if (hasAnySlot || _schemeMode == true)
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.grid_view_outlined, size: 16),
                  label: Text('Сетка'),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.scatter_plot_outlined, size: 16),
                  label: Text('Схема'),
                ),
              ],
              selected: {showScheme},
              showSelectedIcon: false,
              style: const ButtonStyle(
                  visualDensity: VisualDensity(horizontal: -2, vertical: -2)),
              onSelectionChanged: (s) =>
                  setState(() => _schemeMode = s.first),
            ),
        ]),
        const SizedBox(height: 8),
        // Обычные залы — каждому своя секция.
        for (final id in normalHallIds) ...[
          if (hallNames[id] != null && hallNames[id]!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 6),
              child: Text(
                hallNames[id]!,
                style: AppTextStyles.bodyMutedOf(context)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          if (showScheme)
            _SchemeView(tables: byHall[id]!, scheme: scheme)
          else
            tilesWrap(byHall[id]!),
        ],
        // Кабинки — единая группа со сводной шапкой.
        if (cabinTables.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  'Кабинки',
                  style: AppTextStyles.bodyMutedOf(context)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 8),
                Text(
                  '· ${cabinHallIds.length} '
                  '${_pluralCabin(cabinHallIds.length)} · '
                  '${cabinTables.length} '
                  '${_pluralTable(cabinTables.length)} · до '
                  '$cabinTotalCapacity чел.',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
          if (showScheme)
            _SchemeView(tables: cabinTables, scheme: scheme)
          else
            tilesWrap(cabinTables),
        ],
      ],
    );
  }
}

String _pluralCabin(int n) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  if (mod100 >= 11 && mod100 <= 14) return 'кабинок';
  if (mod10 == 1) return 'кабинка';
  if (mod10 >= 2 && mod10 <= 4) return 'кабинки';
  return 'кабинок';
}

String _pluralTable(int n) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  if (mod100 >= 11 && mod100 <= 14) return 'столов';
  if (mod10 == 1) return 'стол';
  if (mod10 >= 2 && mod10 <= 4) return 'стола';
  return 'столов';
}

/// Read-only рендер схемы расстановки столов для Дашборда — те же позиции,
/// что админ задал в «Настройки → Схема расстановки столов» (хранится
/// на сервере как KV `table_scheme_v1`). Столы без позиций раскладываются
/// автоматической сеткой над схемой.
class _SchemeView extends StatelessWidget {
  const _SchemeView({required this.tables, required this.scheme});
  final List<TableInfo> tables;
  final TableScheme scheme;

  @override
  Widget build(BuildContext context) {
    const tile = 72.0;
    final cs = Theme.of(context).colorScheme;
    final positioned =
        tables.where((t) => scheme.slots.containsKey(t.id)).toList();
    final unpositioned =
        tables.where((t) => !scheme.slots.containsKey(t.id)).toList();

    if (positioned.isEmpty && unpositioned.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(builder: (_, c) {
      final w = c.maxWidth;
      // Контейнер представляет «зал». Оставляем сверху полосу под столы,
      // которые ещё не размещены в схеме (Wrap), а остальную часть
      // используем как полотно для расставленных столов (Stack).
      final h = (w * 0.42).clamp(280.0, 460.0);
      // Высота строки с «не размещёнными» столами: 0, если все столы
      // размещены; иначе — несколько рядов по 100 px.
      double unposH = 0;
      if (unpositioned.isNotEmpty) {
        // Грубая оценка: 8 столов в ряд.
        final rows = (unpositioned.length / 8).ceil();
        unposH = rows * 110.0 + 16;
      }
      return Container(
        height: h + unposH,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (unpositioned.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final t in unpositioned) _TableTile(table: t),
                  ],
                ),
              ),
            if (unpositioned.isNotEmpty)
              const Divider(height: 1, indent: 12, endIndent: 12),
            Expanded(
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  for (final t in positioned)
                    _SchemeTile(
                      table: t,
                      slot: scheme.slots[t.id]!,
                      width: w,
                      height: h,
                      tile: tile,
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _SchemeTile extends StatelessWidget {
  const _SchemeTile({
    required this.table,
    required this.slot,
    required this.width,
    required this.height,
    required this.tile,
  });
  final TableInfo table;
  final TableSlot slot;
  final double width;
  final double height;
  final double tile;

  @override
  Widget build(BuildContext context) {
    double left = (slot.x * width) - tile / 2;
    double top = (slot.y * height) - tile / 2;
    left = left.clamp(0.0, width - tile);
    top = top.clamp(0.0, height - tile);
    return Positioned(
      left: left,
      top: top,
      width: tile,
      height: tile,
      child: _TableTile(table: table, compact: true),
    );
  }
}

class _TableTile extends StatelessWidget {
  const _TableTile({required this.table, this.compact = false});
  final TableInfo table;
  // Compact = плитка для схемы зала: целиком занимает Positioned-родителя.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (color, bg) = switch (table.status) {
      TableStatus.occupied => (AppColors.danger, AppColors.danger),
      TableStatus.reserved => (AppColors.accent, AppColors.accent),
      _ => (AppColors.success, AppColors.success),
    };
    final statusName = switch (table.status) {
      TableStatus.occupied => 'Занят',
      TableStatus.reserved => 'Бронь',
      _ => 'Свободен',
    };
    return InkWell(
      onTap: () => showDialog(
        context: context,
        builder: (_) => TableActionsSheet(table: table),
      ),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        // Сделали карточку чуть компактнее, чтобы в зале с ~30 столами
        // дашборд не скроллился вниз через весь экран.
        width: compact ? null : 78,
        height: compact ? null : 78,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: bg.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.45), width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // В кабинке номер стола обычно «1» и для всех кабинок
            // одинаковый — в дашборде это путает (визуально все
            // плитки = «1»). Показываем имя кабинки одной строкой.
            if ((table.zoneType ?? '').toLowerCase() == 'cabin')
              Text(
                (table.hallName ?? 'Кабинка').isEmpty
                    ? 'Кабинка'
                    : table.hallName!,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: compact ? 12 : 12,
                    fontWeight: FontWeight.w700,
                    color: color),
              )
            else
              Text('${table.number}',
                  style: TextStyle(
                      fontSize: compact ? 20 : 20,
                      fontWeight: FontWeight.w700,
                      color: color)),
            const SizedBox(height: 1),
            Text(statusName,
                style: TextStyle(
                    fontSize: 9,
                    color: color,
                    fontWeight: FontWeight.w500)),
            const SizedBox(height: 1),
            if (table.status == TableStatus.occupied &&
                table.activeOrderTotal != null)
              Text(formatMoney(table.activeOrderTotal!),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: color))
            else if (table.status == TableStatus.reserved &&
                (table.reservedFor?.isNotEmpty ?? false))
              Text(table.reservedFor!,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 9, color: color)),
            // Подпись «👥 N» (вместимость) убрана из плитки — на
            // плотной сетке зала она зашумляет и читается как
            // обычная цифра «4», которую путают с номером стола.
            // Вместимость по-прежнему доступна в окне выбора стола
            // и в настройках зала.
          ],
        ),
      ),
    );
  }
}

/// Горизонтальная карточка активного заказа для Дашборда.
/// По клику открывает [OrderActionsSheet] (редакт./оплата/отмена/и т.д.).
class _OrderMiniCard extends StatelessWidget {
  const _OrderMiniCard({required this.order});

  final OrderDTO order;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => showDialog(
            context: context,
            builder: (_) => OrderActionsSheet(order: order),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor:
                          AppColors.primary.withValues(alpha: 0.1),
                      foregroundColor: AppColors.primary,
                      child: Text('#${order.orderNumber}',
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        order.table != null
                            ? order.table!.displayLabel
                            : order.type == OrderType.takeaway
                                ? 'Навынос'
                                : '—',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                StatusChip.order(order.status),
                const Spacer(),
                Text(
                  order.waiter?.fullName ?? '—',
                  style: AppTextStyles.bodyMuted,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${order.items.length} поз.',
                        style: AppTextStyles.caption),
                    Text(formatMoney(order.finalAmount),
                        style: AppTextStyles.h3),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Маленький чип «Онлайн: N терминалов · M официантов» — выводит сводку
/// активных сессий (`GET /auth/active-sessions`).
class _OnlineChip extends ConsumerWidget {
  const _OnlineChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final async = ref.watch(activeTerminalsProvider);
    return async.when(
      skipLoadingOnReload: true,
      loading: () => const SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (list) {
        final terminals = list.length;
        final staff = list.where((s) {
          final r = s.role.toLowerCase();
          return r == 'waiter' || r == 'manager' || r == 'admin';
        }).length;
        return InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => ref.invalidate(activeTerminalsProvider),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(20),
              border:
                  Border.all(color: cs.primary.withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Онлайн: $terminals терм. · $staff польз.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: cs.primary,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ShiftButton extends ConsumerWidget {
  const _ShiftButton({required this.shift, required this.compact});

  final AsyncValue<ShiftStatus> shift;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return shift.when(
      skipLoadingOnReload: true,
          loading: () => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: SizedBox(
          width: 20, height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      error: (_, __) => const IconButton(
        onPressed: null,
        icon: Icon(Icons.error_outline, color: AppColors.danger),
        tooltip: 'Ошибка лицензии/смены',
      ),
      data: (s) {
        if (compact) {
          return IconButton(
            icon: Icon(s.isOpen ? Icons.lock_outline : Icons.lock_open,
                color: s.isOpen ? AppColors.danger : AppColors.primary),
            tooltip: s.isOpen
                ? 'Закрыть смену (${s.openedBy ?? ""})'
                : 'Открыть смену',
            onPressed: () => s.isOpen
                ? _closeShift(context, ref)
                : _openShift(context, ref),
          );
        }
        if (s.isOpen) {
          return OutlinedButton.icon(
            icon: const Icon(Icons.lock_outline, size: 18),
            label: Text('Смена ${s.openedBy ?? ""}'),
            onPressed: () => _closeShift(context, ref),
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
          );
        }
        return FilledButton.icon(
          icon: const Icon(Icons.lock_open, size: 18),
          label: const Text('Открыть смену'),
          onPressed: () => _openShift(context, ref),
        );
      },
    );
  }

  Future<void> _openShift(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Открыть кассовую смену?',
      message: 'Наличные при открытии можно будет ввести на экране «Отчёты».',
      confirmText: 'Открыть',
    );
    if (!ok) return;
    try {
      await ref.read(shiftApiProvider).open();
      ref.invalidate(shiftStatusProvider);
      ref.invalidate(dashboardProvider);
    } catch (e) {
      if (context.mounted) _snack(context, 'Ошибка: $e');
    }
  }

  Future<void> _closeShift(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Закрыть смену?',
      message: 'Перед закрытием убедитесь, что все заказы оплачены.',
      confirmText: 'Закрыть',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(shiftApiProvider).close();
      ref.invalidate(shiftStatusProvider);
      ref.invalidate(dashboardProvider);
    } catch (e) {
      if (context.mounted) _snack(context, 'Ошибка: $e');
    }
  }

  void _snack(BuildContext context, String msg) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView(
      {super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 64, color: AppColors.danger),
              const SizedBox(height: 16),
              const Text('Не удалось загрузить дашборд',
                  style: AppTextStyles.h3),
              const SizedBox(height: 8),
              Text(message,
                  style: AppTextStyles.bodyMuted,
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Повторить'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final bp = AppBreakpoints.fromWidth(c.maxWidth);
      final cross = AppBreakpoints.columns(bp,
          compact: 1, medium: 2, expanded: 3, large: 4);
      final aspect = bp.isCompact ? 2.6 : 2.2;
      return SingleChildScrollView(
        padding: AppBreakpoints.pagePadding(bp),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Skeleton(width: 120, height: 26, radius: 4),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: cross,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: aspect,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: const [
                KpiSkeleton(),
                KpiSkeleton(),
                KpiSkeleton(),
                KpiSkeleton(),
              ],
            ),
            const SizedBox(height: 28),
            const Skeleton(width: 180, height: 22, radius: 4),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: List.generate(4, (i) {
                  return Column(
                    children: [
                      if (i > 0) const Divider(height: 1),
                      const Padding(
                        padding: EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Skeleton(width: 40, height: 40, radius: 20),
                            SizedBox(width: 14),
                            Expanded(child: Skeleton(height: 14)),
                            SizedBox(width: 14),
                            Skeleton(width: 90, height: 18, radius: 4),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ],
        ),
      );
    });
  }
}
