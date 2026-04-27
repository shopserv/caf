import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/providers/dashboard_providers.dart';
import '../../core/providers/table_scheme.dart';
import '../../core/theme.dart';
import '../../core/layout.dart';

/// Редактор схемы расстановки столов. Позволяет перетаскивать столики
/// внутри холста каждого зала. Позиции хранятся в относительных долях
/// [0..1] от размеров холста и сохраняются в SharedPreferences.
class TableSchemeDialog extends ConsumerStatefulWidget {
  const TableSchemeDialog({super.key});

  @override
  ConsumerState<TableSchemeDialog> createState() => _TableSchemeDialogState();
}

class _TableSchemeDialogState extends ConsumerState<TableSchemeDialog> {
  int? _hallId;

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(dashboardProvider);

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 1100, maxHeight: 800),
        child: snapshot.when(
          skipLoadingOnReload: true,
          loading: () => const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: Text('Ошибка: $e')),
          ),
          data: (data) => _Body(
            halls: data.halls,
            tables: data.tables,
            hallId: _hallId ??
                (data.halls.isNotEmpty ? data.halls.first.id : null),
            onHallChanged: (id) => setState(() => _hallId = id),
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.halls,
    required this.tables,
    required this.hallId,
    required this.onHallChanged,
  });

  final List<HallInfo> halls;
  final List<TableInfo> tables;
  final int? hallId;
  final ValueChanged<int?> onHallChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hallTables =
        tables.where((t) => t.hallId == hallId).toList()
          ..sort((a, b) => a.number.compareTo(b.number));
    final scheme = ref.watch(tableSchemeProvider);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.grid_view_outlined),
              const SizedBox(width: 8),
              const Text('Схема расстановки столов',
                  style: AppTextStyles.h3),
              const Spacer(),
              IconButton(
                tooltip: 'Закрыть',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (halls.isEmpty)
            const _Empty(text: 'Нет залов. Создайте зал в разделе «Залы и столики».')
          else ...[
            Row(
              children: [
                const Text('Зал:', style: AppTextStyles.bodyMuted),
                const SizedBox(width: 8),
                DropdownButton<int>(
                  value: hallId,
                  items: [
                    for (final h in halls)
                      DropdownMenuItem(value: h.id, child: Text(h.name)),
                  ],
                  onChanged: onHallChanged,
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: hallTables.isEmpty
                      ? null
                      : () => _autoLayout(ref, hallTables),
                  icon: const Icon(Icons.auto_fix_high, size: 18),
                  label: const Text('Авто-сетка'),
                ),
                TextButton.icon(
                  onPressed: hallTables.isEmpty
                      ? null
                      : () async {
                          for (final t in hallTables) {
                            await ref
                                .read(tableSchemeProvider.notifier)
                                .removeSlot(t.id);
                          }
                        },
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: const Text('Сбросить'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _Canvas(
                tables: hallTables,
                scheme: scheme,
                onMove: (id, slot) => ref
                    .read(tableSchemeProvider.notifier)
                    .setSlot(id, slot),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Перетащите любой стол на нужное место. Позиции сохраняются автоматически и отражаются на Дашборде.',
              style: AppTextStyles.caption,
            ),
          ],
        ],
      ),
    );
  }

  void _autoLayout(WidgetRef ref, List<TableInfo> list) {
    final cols = (list.length <= 4)
        ? list.length.clamp(1, 4)
        : (list.length / 4).ceil().clamp(2, 5);
    final rows = (list.length / cols).ceil();
    for (var i = 0; i < list.length; i++) {
      final r = i ~/ cols;
      final c = i % cols;
      final x = (c + 0.5) / cols;
      final y = (r + 0.5) / (rows == 0 ? 1 : rows);
      ref
          .read(tableSchemeProvider.notifier)
          .setSlot(list[i].id, TableSlot(x: x, y: y));
    }
  }
}

class _Canvas extends StatelessWidget {
  const _Canvas({
    required this.tables,
    required this.scheme,
    required this.onMove,
  });

  final List<TableInfo> tables;
  final TableScheme scheme;
  final void Function(int id, TableSlot slot) onMove;

  @override
  Widget build(BuildContext context) {
    const tileSize = TableSchemeConsts.tileSize;
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight < TableSchemeConsts.canvasMinHeight
          ? TableSchemeConsts.canvasMinHeight
          : c.maxHeight;
      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest
              .withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            for (int i = 0; i < tables.length; i++)
              _buildTile(tables[i], i, w, h, tileSize),
          ],
        ),
      );
    });
  }

  Widget _buildTile(
      TableInfo t, int index, double w, double h, double tileSize) {
    final slot = scheme.slots[t.id] ??
        TableSlot(
          x: ((index % 5) + 0.5) / 5,
          y: ((index ~/ 5) + 0.5) / 5,
        );
    double left = slot.x * w - tileSize / 2;
    double top = slot.y * h - tileSize / 2;
    left = left.clamp(0, w - tileSize);
    top = top.clamp(0, h - tileSize);

    return Positioned(
      left: left,
      top: top,
      width: tileSize,
      height: tileSize,
      child: _DraggableTile(
        table: t,
        onDragEnd: (offset) {
          final cx = (offset.dx + tileSize / 2).clamp(0.0, w);
          final cy = (offset.dy + tileSize / 2).clamp(0.0, h);
          onMove(t.id, TableSlot(x: cx / w, y: cy / h));
        },
      ),
    );
  }
}

class _DraggableTile extends StatefulWidget {
  const _DraggableTile({required this.table, required this.onDragEnd});
  final TableInfo table;
  final ValueChanged<Offset> onDragEnd;

  @override
  State<_DraggableTile> createState() => _DraggableTileState();
}

class _DraggableTileState extends State<_DraggableTile> {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanUpdate: (d) {
        final r = context.findRenderObject() as RenderBox?;
        if (r == null) return;
        final parent = r.parent as RenderBox?;
        if (parent == null) return;
        final curr = r.localToGlobal(Offset.zero);
        final parentPos = parent.localToGlobal(Offset.zero);
        final rel = curr - parentPos + d.delta;
        widget.onDragEnd(rel);
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: _TileLook(table: widget.table),
      ),
    );
  }
}

class _TileLook extends StatelessWidget {
  const _TileLook({required this.table});
  final TableInfo table;

  @override
  Widget build(BuildContext context) {
    final color = switch (table.status) {
      TableStatus.occupied => AppColors.danger,
      TableStatus.reserved => AppColors.accent,
      _ => AppColors.success,
    };
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 2),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('${table.number}',
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(height: 2),
          Text('👥 ${table.capacity}',
              style: const TextStyle(
                  fontSize: 11, color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: Text(text, style: AppTextStyles.bodyMuted)),
      );
}
