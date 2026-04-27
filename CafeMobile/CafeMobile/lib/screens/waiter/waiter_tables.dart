import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/tables_api.dart';
import '../../core/format.dart';
import '../../core/models/table.dart';
import '../../core/theme.dart';
import '../../router/router.dart';
import '../../widgets/error_view.dart';

class WaiterTablesScreen extends ConsumerStatefulWidget {
  const WaiterTablesScreen({super.key});

  @override
  ConsumerState<WaiterTablesScreen> createState() => _WaiterTablesScreenState();
}

class _WaiterTablesScreenState extends ConsumerState<WaiterTablesScreen> {
  int? _hallFilter; // null = все

  @override
  Widget build(BuildContext context) {
    final tablesAsync = ref.watch(tablesProvider);
    final hallsAsync = ref.watch(hallsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Столы'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(tablesProvider);
              ref.invalidate(hallsProvider);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          hallsAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
            data: (halls) {
              if (halls.isEmpty) return const SizedBox.shrink();
              return SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: ChoiceChip(
                        label: const Text('Все залы'),
                        selected: _hallFilter == null,
                        onSelected: (_) => setState(() => _hallFilter = null),
                      ),
                    ),
                    for (final h in halls)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: ChoiceChip(
                          label: Text(h.name),
                          selected: _hallFilter == h.id,
                          onSelected: (_) => setState(() => _hallFilter = h.id),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const Divider(height: 1),
          Expanded(
            child: tablesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorView(
                  error: e, onRetry: () => ref.invalidate(tablesProvider)),
              data: (all) {
                final tables = _hallFilter == null
                    ? all
                    : all.where((t) => t.hallId == _hallFilter).toList();
                if (tables.isEmpty) {
                  return Center(
                    child: Text('Нет столов в этом зале',
                        style: AppText.muted(context)),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(tablesProvider),
                  child: GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 180,
                      mainAxisExtent: 130,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: tables.length,
                    itemBuilder: (ctx, i) => _TableCard(table: tables[i]),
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

class _TableCard extends ConsumerWidget {
  const _TableCard({required this.table});
  final TableInfo table;

  Color _statusColor() {
    switch (table.status) {
      case TableStatus.occupied:
        return AppColors.warning;
      case TableStatus.reserved:
        return AppColors.info;
      case TableStatus.empty:
        return AppColors.success;
    }
  }

  String _statusLabel() {
    switch (table.status) {
      case TableStatus.occupied:
        return 'Занят';
      case TableStatus.reserved:
        return 'Бронь';
      case TableStatus.empty:
        return 'Свободен';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = _statusColor();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          if (table.status == TableStatus.occupied &&
              table.activeOrderId != null) {
            context.push(
              AppRoutes.waiterOrderEdit
                  .replaceFirst(':id', '${table.activeOrderId}'),
            );
          } else {
            context.go(
              '${AppRoutes.waiterNewOrder}?table=${table.id}',
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.table_restaurant, color: color),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _statusLabel(),
                      style: TextStyle(
                          fontSize: 11,
                          color: color,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text('Стол №${table.number}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              Text('${table.capacity} мест${table.hallName != null ? " · ${table.hallName}" : ""}',
                  style: AppText.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              const Spacer(),
              if (table.status == TableStatus.occupied &&
                  table.activeOrderTotal != null)
                Text(formatMoney(table.activeOrderTotal!),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
