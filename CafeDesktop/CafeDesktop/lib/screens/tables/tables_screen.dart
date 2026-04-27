import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/tables_api.dart';
import '../../core/layout.dart';
import '../../core/models/models.dart';
import '../../core/providers/tables_providers.dart';
import '../../core/theme.dart';
import '../../router/routes.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/reservation_dialog.dart';
import '../../widgets/skeleton.dart';

class TablesScreen extends ConsumerWidget {
  const TablesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tables = ref.watch(tablesProvider);
    final halls = ref.watch(hallsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Столы'),
        actions: [
          IconButton(
            onPressed: () {
              ref.invalidate(tablesProvider);
              ref.invalidate(hallsProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: halls.when(
        skipLoadingOnReload: true,
          loading: () => const _TablesGridSkeleton(),
        error: (e, _) => Center(child: Text('$e')),
        data: (hs) => tables.when(
          skipLoadingOnReload: true,
          loading: () => const _TablesGridSkeleton(),
          error: (e, _) => Center(child: Text('$e')),
          data: (ts) => _HallsView(halls: hs, tables: ts),
        ),
      ),
    );
  }
}

class _HallsView extends StatefulWidget {
  const _HallsView({required this.halls, required this.tables});

  final List<HallInfo> halls;
  final List<TableInfo> tables;

  @override
  State<_HallsView> createState() => _HallsViewState();
}

class _HallSection {
  const _HallSection({required this.title, required this.tables});
  final String title;
  final List<TableInfo> tables;
}

bool _isCabinHall(HallInfo h) {
  if (h.zoneType.toLowerCase() == 'cabin') return true;
  return h.name.toLowerCase().contains('кабин');
}

List<_HallSection> _buildSections(
    List<HallInfo> halls, List<TableInfo> tables) {
  final byHall = <int, List<TableInfo>>{};
  for (final t in tables) {
    byHall.putIfAbsent(t.hallId, () => []).add(t);
  }
  for (final list in byHall.values) {
    list.sort((a, b) => a.number.compareTo(b.number));
  }
  final result = <_HallSection>[];
  final cabinTables = <TableInfo>[];
  var cabinCount = 0;
  for (final h in halls) {
    final ts = byHall[h.id] ?? const [];
    if (_isCabinHall(h)) {
      cabinTables.addAll(ts);
      cabinCount += 1;
    } else {
      result.add(_HallSection(title: h.name, tables: ts));
    }
  }
  if (cabinTables.isNotEmpty) {
    cabinTables.sort((a, b) => a.number.compareTo(b.number));
    final cap = cabinTables.fold<int>(0, (s, t) => s + t.capacity);
    result.add(_HallSection(
      title: 'Кабинки ($cabinCount · ${cabinTables.length} ст. · до $cap чел.)',
      tables: cabinTables,
    ));
  }
  return result;
}

class _HallsViewState extends State<_HallsView> with TickerProviderStateMixin {
  late TabController _tc;
  late List<_HallSection> _sections;

  @override
  void initState() {
    super.initState();
    _sections = _buildSections(widget.halls, widget.tables);
    _tc = TabController(length: _sections.length.clamp(1, 100), vsync: this);
  }

  @override
  void didUpdateWidget(covariant _HallsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newSections = _buildSections(widget.halls, widget.tables);
    if (newSections.length != _sections.length) {
      _tc.dispose();
      _tc = TabController(length: newSections.length.clamp(1, 100), vsync: this);
    }
    _sections = newSections;
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.halls.isEmpty) {
      return const Center(
        child: Text('Нет залов. Добавьте залы в Настройках.',
            style: AppTextStyles.bodyMuted),
      );
    }
    return Column(
      children: [
        Material(
          color: AppColors.surface,
          child: TabBar(
            controller: _tc,
            isScrollable: true,
            tabs: [for (final s in _sections) Tab(text: s.title)],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tc,
            children: [
              for (final s in _sections) _TablesGrid(tables: s.tables),
            ],
          ),
        ),
      ],
    );
  }
}

class _TablesGrid extends StatelessWidget {
  const _TablesGrid({required this.tables});

  final List<TableInfo> tables;

  @override
  Widget build(BuildContext context) {
    if (tables.isEmpty) {
      return const Center(
          child: Text('Нет столов в этом зале', style: AppTextStyles.bodyMuted));
    }
    return LayoutBuilder(builder: (context, c) {
      final bp = AppBreakpoints.fromWidth(c.maxWidth);
      // Компактнее, чем было (было 140/180), чтобы в большом зале экран
      // не занимался одной сеткой: теперь влезает 5-8 столов в ряд даже
      // на средних мониторах.
      final minTile = bp.isCompact ? 110.0 : 130.0;
      final cross = (c.maxWidth / minTile).floor().clamp(2, 10);
      final pad = AppBreakpoints.pagePadding(bp);
      return GridView.builder(
        padding: pad,
        itemCount: tables.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cross,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.0,
        ),
        itemBuilder: (_, i) => TweenAnimationBuilder<double>(
          key: ValueKey('t-${tables[i].id}'),
          tween: Tween(begin: 0, end: 1),
          duration: Duration(milliseconds: 140 + (i * 20).clamp(0, 260)),
          curve: Curves.easeOut,
          builder: (_, v, child) => Opacity(
            opacity: v,
            child: Transform.scale(
              scale: 0.96 + 0.04 * v,
              child: child,
            ),
          ),
          child: _TableCard(table: tables[i]),
        ),
      );
    });
  }
}

class _TableCard extends ConsumerWidget {
  const _TableCard({required this.table});

  final TableInfo table;

  Color get _accent {
    switch (table.status) {
      case TableStatus.empty:
        return AppColors.success;
      case TableStatus.occupied:
        return AppColors.danger;
      case TableStatus.reserved:
        return AppColors.warning;
    }
  }

  String get _statusLabel {
    switch (table.status) {
      case TableStatus.empty:
        return 'Свободен';
      case TableStatus.occupied:
        return 'Занят';
      case TableStatus.reserved:
        return 'Резерв';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      color: _accent.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: _accent.withValues(alpha: 0.4), width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _onTap(context, ref),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text('#${table.number}',
                      style: AppTextStyles.h2.copyWith(color: _accent)),
                  const Spacer(),
                  const Icon(Icons.person_outline,
                      size: 16, color: AppColors.textMuted),
                  const SizedBox(width: 4),
                  Text('${table.capacity}',
                      style: AppTextStyles.caption),
                ],
              ),
              const SizedBox(height: 6),
              Text(_statusLabel,
                  style: AppTextStyles.bodyMuted.copyWith(
                      color: _accent, fontWeight: FontWeight.w600)),
              const Spacer(),
              if (table.activeOrderNumber != null)
                Text(
                  'Заказ #${table.activeOrderNumber}'
                  '${table.activeOrderTotal != null ? " • ${formatMoney(table.activeOrderTotal!)}" : ""}',
                  style: AppTextStyles.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (table.reservedFor != null && table.reservedFor!.isNotEmpty)
                Text('Резерв: ${table.reservedFor}',
                    style: AppTextStyles.caption, maxLines: 1),
              if (table.reservedPhone != null &&
                  table.reservedPhone!.isNotEmpty)
                Text('☎ ${table.reservedPhone}',
                    style: AppTextStyles.caption, maxLines: 1),
              if (table.reservedAt != null && table.reservedAt!.isNotEmpty)
                Builder(builder: (_) {
                  final dt = DateTime.tryParse(table.reservedAt!);
                  if (dt == null) return const SizedBox.shrink();
                  final s =
                      '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                  return Text('к $s',
                      style: AppTextStyles.caption, maxLines: 1);
                }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onTap(BuildContext context, WidgetRef ref) async {
    if (table.activeOrderId != null) {
      context.go(AppRoutes.orders);
      return;
    }
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Стол #${table.number}'),
        children: [
          if (table.status != TableStatus.reserved)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop('reserve'),
              child: const Text('Забронировать'),
            ),
          if (table.status == TableStatus.reserved ||
              table.status == TableStatus.occupied)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop('free'),
              child: const Text('Освободить'),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop('pos'),
            child: const Text('Новый заказ (касса)'),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'reserve':
        await _reserve(context, ref);
        break;
      case 'free':
        await _free(context, ref);
        break;
      case 'pos':
        context.go(AppRoutes.pos);
        break;
    }
  }

  Future<void> _reserve(BuildContext context, WidgetRef ref) async {
    final data = await showReservationDialog(
      context,
      tableNumber: table.number,
      initialName: table.reservedFor,
      initialPhone: table.reservedPhone,
      initialAt: table.reservedAt != null
          ? DateTime.tryParse(table.reservedAt!)
          : null,
    );
    if (data == null) return;
    try {
      await ref.read(tablesApiProvider).reserve(
            table.id,
            name: data.name,
            phone: data.phone,
            at: data.plannedAtIso,
          );
      ref.invalidate(tablesProvider);
    } catch (e) {
      if (context.mounted) _snack(context, 'Ошибка: $e');
    }
  }

  Future<void> _free(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Освободить стол #${table.number}?',
      message: 'Статус стола станет «Свободен».',
    );
    if (!ok) return;
    try {
      await ref.read(tablesApiProvider).free(table.id);
      ref.invalidate(tablesProvider);
    } catch (e) {
      if (context.mounted) _snack(context, 'Ошибка: $e');
    }
  }

  void _snack(BuildContext context, String msg) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}

class _TablesGridSkeleton extends StatelessWidget {
  const _TablesGridSkeleton();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final bp = AppBreakpoints.fromWidth(c.maxWidth);
      final minTile = bp.isCompact ? 140.0 : 180.0;
      final cross = (c.maxWidth / minTile).floor().clamp(2, 8);
      return GridView.builder(
        padding: AppBreakpoints.pagePadding(bp),
        itemCount: 12,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cross,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.1,
        ),
        itemBuilder: (_, __) => const Card(
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: 60, height: 28, radius: 4),
                SizedBox(height: 10),
                Skeleton(width: 80, height: 12, radius: 4),
                Spacer(),
                Skeleton(width: 100, height: 14, radius: 4),
              ],
            ),
          ),
        ),
      );
    });
  }
}
