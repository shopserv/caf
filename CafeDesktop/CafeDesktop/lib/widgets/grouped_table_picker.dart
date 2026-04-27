import 'package:flutter/material.dart';

import '../core/models/models.dart';
import '../core/theme.dart';

/// Сгруппированный по залам/кабинкам выбор стола.
///
/// Раньше столы шли «плоским» списком отсортированным по `number`
/// (стол 14 зал 1, потом стол 14 зал 3 и т.д.) — выглядело хаотично.
/// Теперь столы группируются по залу: сверху обычные залы и террасы
/// (заголовок зала + сетка столов внутри), внизу — «Кабинки» одной
/// общей группой, но каждый зал-кабинка отрисовывается одним тайлом
/// с именем кабинки (без «Стол №N») — потому что в кабинке обычно
/// один стол и нумерация только сбивает.
///
/// Если в кабинке несколько столов, они показываются «вторичными»
/// тайлами с подписью «Стол №N» внутри блока кабинки.
class GroupedTablePicker extends StatelessWidget {
  const GroupedTablePicker({
    super.key,
    required this.tables,
    required this.selectedTableId,
    required this.onSelected,
    this.currentTableId,
    this.statusFilter,
  });

  /// Полный плоский список столов (как возвращает `/api/tables`).
  final List<TableInfo> tables;

  /// Сейчас выбранный пользователем в форме столик.
  final int? selectedTableId;

  /// Уже привязанный к заказу столик (его всегда можно выбрать,
  /// даже если он стоит как `occupied`). Если null — фильтруем по
  /// «свободным».
  final int? currentTableId;

  /// Кастомный фильтр статусов. По умолчанию — `empty` или
  /// `currentTableId`.
  final bool Function(TableInfo)? statusFilter;

  final ValueChanged<int> onSelected;

  bool _allowed(TableInfo t) {
    if (statusFilter != null) return statusFilter!(t);
    if (t.id == currentTableId) return true;
    return t.status == TableStatus.empty;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = tables.where(_allowed).toList();
    if (filtered.isEmpty) {
      return const Center(child: Text('Нет свободных столов'));
    }

    // Группируем по hall_id. hall_name/zoneType мы получаем уже на
    // каждом столе, отдельный hallsProvider тут не нужен.
    final groups = <int, _Group>{};
    for (final t in filtered) {
      final g = groups.putIfAbsent(
        t.hallId,
        () => _Group(
          hallId: t.hallId,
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

    // Сначала залы и террасы (по hallName), затем кабинки.
    final halls = groups.values
        .where((g) => g.zoneType != 'cabin')
        .toList()
      ..sort((a, b) => a.hallName.toLowerCase().compareTo(
            b.hallName.toLowerCase(),
          ));
    final cabins = groups.values
        .where((g) => g.zoneType == 'cabin')
        .toList()
      ..sort((a, b) => a.hallName.toLowerCase().compareTo(
            b.hallName.toLowerCase(),
          ));

    return Scrollbar(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                showHallName: false,
              ),
              const SizedBox(height: 16),
            ],
            if (cabins.isNotEmpty) ...[
              _SectionHeader(
                icon: Icons.meeting_room_outlined,
                title: 'Кабинки',
                subtitle: '${cabins.length} '
                    '${_pluralCabins(cabins.length)}',
              ),
              const SizedBox(height: 6),
              _CabinsGrid(
                cabins: cabins,
                selectedTableId: selectedTableId,
                onSelected: onSelected,
              ),
              const SizedBox(height: 8),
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
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Row(
        children: [
          Icon(icon, size: 18, color: cs.primary),
          const SizedBox(width: 8),
          Text(title,
              style: AppTextStyles.h3.copyWith(color: cs.onSurface)),
          const SizedBox(width: 8),
          Text('· $subtitle',
              style: AppTextStyles.captionOf(context)
                  .copyWith(color: cs.onSurfaceVariant)),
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
    required this.showHallName,
  });
  final List<TableInfo> tables;
  final int? selectedTableId;
  final ValueChanged<int> onSelected;
  final bool showHallName;
  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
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
          extra: showHallName ? t.hallName : null,
          selected: t.id == selectedTableId,
          onTap: () => onSelected(t.id),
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
    // Если в кабинке ровно один стол — рисуем тайл целиком на имя
    // кабинки, без «Стол №N». Если несколько — внутри тайла
    // показываем подзаголовок «Стол N».
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 1.6,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: _flattenCount(cabins),
      itemBuilder: (_, i) {
        final entry = _flatten(cabins)[i];
        return _TableTile(
          title: entry.title,
          subtitle: entry.subtitle,
          extra: entry.extra,
          selected: entry.tableId == selectedTableId,
          onTap: () => onSelected(entry.tableId),
        );
      },
    );
  }

  static int _flattenCount(List<_Group> cabins) =>
      _flatten(cabins).length;

  static List<_CabinEntry> _flatten(List<_Group> cabins) {
    final out = <_CabinEntry>[];
    for (final c in cabins) {
      if (c.tables.length == 1) {
        final t = c.tables.first;
        out.add(_CabinEntry(
          tableId: t.id,
          title: c.hallName.isEmpty ? 'Кабинка' : c.hallName,
          subtitle: '${t.capacity} мест',
        ));
      } else {
        for (final t in c.tables) {
          out.add(_CabinEntry(
            tableId: t.id,
            title: c.hallName.isEmpty ? 'Кабинка' : c.hallName,
            subtitle: 'Стол №${t.number}',
            extra: '${t.capacity} мест',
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
    this.extra,
  });
  final int tableId;
  final String title;
  final String subtitle;
  final String? extra;
}

class _TableTile extends StatelessWidget {
  const _TableTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.extra,
  });
  final String title;
  final String subtitle;
  final String? extra;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.15)
              : null,
          border: Border.all(
            color: selected ? AppColors.primary : Theme.of(context).dividerColor,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title,
                textAlign: TextAlign.center,
                style: AppTextStyles.h3,
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            Text(subtitle,
                style: AppTextStyles.caption,
                overflow: TextOverflow.ellipsis),
            if (extra != null && extra!.isNotEmpty)
              Text(extra!,
                  style: AppTextStyles.captionOf(context)
                      .copyWith(color: cs.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

String _pluralTables(int n) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  if (mod10 == 1 && mod100 != 11) return 'стол';
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
    return 'стола';
  }
  return 'столов';
}

String _pluralCabins(int n) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  if (mod10 == 1 && mod100 != 11) return 'кабинка';
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
    return 'кабинки';
  }
  return 'кабинок';
}
