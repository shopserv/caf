import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';

/// Сгруппированный выбор стола, как в десктопной версии:
/// сверху — обычные залы и террасы (заголовок зала + сетка столов),
/// внизу — секция «Кабинки» одной общей группой. Внутри секции
/// кабинок каждая кабинка отрисовывается одним тайлом со своим
/// именем (без «Стол №N»), потому что в кабинке обычно один стол
/// и нумерация только сбивает. Если в кабинке несколько столов —
/// они показываются «вторичными» тайлами с подписью «Стол №N».
///
/// Адаптировано под сенсор: тайлы крупные, подходят для пальца,
/// сетка `crossAxisCount = 4 / 3` для зала / кабинок соответственно.
class POSGroupedTablePicker extends StatelessWidget {
  const POSGroupedTablePicker({
    super.key,
    required this.tables,
    required this.selectedTableId,
    required this.onSelected,
    this.statusFilter,
    this.allowNoTable = false,
    this.onNoTable,
  });

  /// Полный плоский список столов (как `/api/tables`).
  final List<TableInfo> tables;

  /// Сейчас выбранный пользователем стол.
  final int? selectedTableId;

  /// Кастомный фильтр (по умолчанию — empty/occupied/reserved все
  /// видны, оператор сам выбирает).
  final bool Function(TableInfo)? statusFilter;

  final ValueChanged<int> onSelected;

  /// Показать «специальный» тайл «Без стола» сверху.
  final bool allowNoTable;
  final VoidCallback? onNoTable;

  bool _allowed(TableInfo t) {
    if (statusFilter != null) return statusFilter!(t);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = tables.where(_allowed).toList();

    // Группируем по hall_id.
    final groups = <int, _Group>{};
    for (final t in filtered) {
      final key = t.hallId ?? -1;
      final g = groups.putIfAbsent(
        key,
        () => _Group(
          hallId: key,
          hallName: t.hallName ?? '',
          zoneType: (t.zoneType ?? 'hall').toLowerCase(),
          tables: <TableInfo>[],
        ),
      );
      g.tables.add(t);
    }
    for (final g in groups.values) {
      g.tables.sort((a, b) => a.number.compareTo(b.number));
    }

    final halls = groups.values
        .where((g) => g.zoneType != 'cabin')
        .toList()
      ..sort((a, b) =>
          a.hallName.toLowerCase().compareTo(b.hallName.toLowerCase()));
    final cabins = groups.values
        .where((g) => g.zoneType == 'cabin')
        .toList()
      ..sort((a, b) =>
          a.hallName.toLowerCase().compareTo(b.hallName.toLowerCase()));

    if (halls.isEmpty && cabins.isEmpty && !allowNoTable) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Нет доступных столов',
              style: TextStyle(color: AppColors.textMuted)),
        ),
      );
    }

    return Scrollbar(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (allowNoTable) ...[
              _NoTableTile(onTap: onNoTable),
              const SizedBox(height: 12),
            ],
            for (final g in halls) ...[
              _SectionHeader(
                icon: g.zoneType == 'terrace'
                    ? Icons.deck_outlined
                    : Icons.table_restaurant_outlined,
                title: g.hallName.isEmpty ? 'Зал' : g.hallName,
                subtitle:
                    '${g.tables.length} ${_pluralTables(g.tables.length)}',
              ),
              const SizedBox(height: 6),
              _TablesGrid(
                tables: g.tables,
                selectedTableId: selectedTableId,
                onSelected: onSelected,
              ),
              const SizedBox(height: 14),
            ],
            if (cabins.isNotEmpty) ...[
              _SectionHeader(
                icon: Icons.meeting_room_outlined,
                title: 'Кабинки',
                subtitle:
                    '${cabins.length} ${_pluralCabins(cabins.length)}',
              ),
              const SizedBox(height: 6),
              _CabinsGrid(
                cabins: cabins,
                selectedTableId: selectedTableId,
                onSelected: onSelected,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Group {
  _Group({
    required this.hallId,
    required this.hallName,
    required this.zoneType,
    required this.tables,
  });
  final int hallId;
  final String hallName;
  final String zoneType;
  final List<TableInfo> tables;
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2, left: 2),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.gold),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '· $subtitle',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _TablesGrid extends StatelessWidget {
  const _TablesGrid({
    required this.tables,
    required this.selectedTableId,
    required this.onSelected,
  });
  final List<TableInfo> tables;
  final int? selectedTableId;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, c) {
        final cross = (c.maxWidth / 110).floor().clamp(2, 6);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cross,
            childAspectRatio: 1.4,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: tables.length,
          itemBuilder: (_, i) {
            final t = tables[i];
            return _TableTile(
              title: '№${t.number}',
              subtitle: '${t.capacity} мест',
              status: t.status,
              selected: t.id == selectedTableId,
              onTap: () => onSelected(t.id),
            );
          },
        );
      },
    );
  }
}

class _CabinsGrid extends StatelessWidget {
  const _CabinsGrid({
    required this.cabins,
    required this.selectedTableId,
    required this.onSelected,
  });
  final List<_Group> cabins;
  final int? selectedTableId;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) {
    final entries = _flatten(cabins);
    return LayoutBuilder(
      builder: (ctx, c) {
        final cross = (c.maxWidth / 150).floor().clamp(2, 5);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cross,
            childAspectRatio: 1.6,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: entries.length,
          itemBuilder: (_, i) {
            final e = entries[i];
            return _TableTile(
              title: e.title,
              subtitle: e.subtitle,
              extra: e.extra,
              status: e.status,
              selected: e.tableId == selectedTableId,
              onTap: () => onSelected(e.tableId),
            );
          },
        );
      },
    );
  }

  static List<_CabinEntry> _flatten(List<_Group> cabins) {
    final out = <_CabinEntry>[];
    for (final c in cabins) {
      if (c.tables.length == 1) {
        final t = c.tables.first;
        out.add(_CabinEntry(
          tableId: t.id,
          title: c.hallName.isEmpty ? 'Кабинка' : c.hallName,
          subtitle: '${t.capacity} мест',
          status: t.status,
        ));
      } else {
        for (final t in c.tables) {
          out.add(_CabinEntry(
            tableId: t.id,
            title: c.hallName.isEmpty ? 'Кабинка' : c.hallName,
            subtitle: 'Стол №${t.number}',
            extra: '${t.capacity} мест',
            status: t.status,
          ));
        }
      }
    }
    return out;
  }
}

class _CabinEntry {
  _CabinEntry({
    required this.tableId,
    required this.title,
    required this.subtitle,
    required this.status,
    this.extra,
  });
  final int tableId;
  final String title;
  final String subtitle;
  final String? extra;
  final String status;
}

class _TableTile extends StatelessWidget {
  const _TableTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    required this.status,
    this.extra,
  });
  final String title;
  final String subtitle;
  final String? extra;
  final bool selected;
  final VoidCallback onTap;
  final String status;
  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'occupied' => AppColors.danger,
      'reserved' => AppColors.accent,
      _ => AppColors.success,
    };
    return Material(
      color: selected
          ? AppColors.gold.withValues(alpha: 0.18)
          : color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.gold : color.withValues(alpha: 0.5),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
              if (extra != null)
                Text(
                  extra!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoTableTile extends StatelessWidget {
  const _NoTableTile({required this.onTap});
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Material(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Icon(Icons.do_not_disturb_alt, color: AppColors.textDim),
                SizedBox(width: 12),
                Text('Без стола / Навынос',
                    style:
                        TextStyle(color: AppColors.text, fontSize: 15)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _pluralTables(int n) {
  final m10 = n % 10;
  final m100 = n % 100;
  if (m100 >= 11 && m100 <= 14) return 'столов';
  if (m10 == 1) return 'стол';
  if (m10 >= 2 && m10 <= 4) return 'стола';
  return 'столов';
}

String _pluralCabins(int n) {
  final m10 = n % 10;
  final m100 = n % 100;
  if (m100 >= 11 && m100 <= 14) return 'кабинок';
  if (m10 == 1) return 'кабинка';
  if (m10 >= 2 && m10 <= 4) return 'кабинки';
  return 'кабинок';
}
