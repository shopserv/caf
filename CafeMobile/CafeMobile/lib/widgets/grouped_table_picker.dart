import 'package:flutter/material.dart';

import '../core/models/table.dart';
import '../core/theme.dart';

/// Сгруппированный по залам/кабинкам выбор стола (мобильный вариант).
///
/// Раньше столы шли плоским списком в `RadioListTile`, перемешано
/// (стол №14 зал 1, потом стол №14 зал 3 и т.д.). Теперь столы
/// группируются: зал «Основной» → его столы; «Терраса» → её столы;
/// «Кабинки» → каждая кабинка одной плиткой по имени, без «Стол №N»,
/// потому что в кабинке обычно один стол.
class MobileGroupedTablePicker extends StatelessWidget {
  const MobileGroupedTablePicker({
    super.key,
    required this.tables,
    required this.selectedTableId,
    required this.onSelected,
    this.currentTableId,
  });

  final List<TableInfo> tables;
  final int? selectedTableId;
  final int? currentTableId;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final filtered = tables
        .where((t) => t.id == currentTableId || t.status == TableStatus.empty)
        .toList();
    if (filtered.isEmpty) {
      return const Center(child: Text('Нет свободных столов'));
    }

    final groups = <int, _Grp>{};
    for (final t in filtered) {
      final g = groups.putIfAbsent(
        t.hallId ?? -1,
        () => _Grp(
          name: t.hallName ?? '',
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
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final cabins = groups.values
        .where((g) => g.zoneType == 'cabin')
        .toList()
      ..sort((a, b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final g in halls) ...[
            _Header(
              icon: g.zoneType == 'terrace'
                  ? Icons.deck_outlined
                  : Icons.table_restaurant_outlined,
              label: g.name.isEmpty ? 'Зал' : g.name,
            ),
            ..._tableTiles(g.tables),
            const SizedBox(height: 8),
          ],
          if (cabins.isNotEmpty) ...[
            const _Header(
              icon: Icons.meeting_room_outlined,
              label: 'Кабинки',
            ),
            ..._cabinTiles(cabins),
          ],
        ],
      ),
    );
  }

  List<Widget> _tableTiles(List<TableInfo> ts) {
    return [
      for (final t in ts)
        RadioListTile<int>(
          value: t.id,
          groupValue: selectedTableId,
          onChanged: (v) {
            if (v != null) onSelected(v);
          },
          dense: true,
          title: Text('Стол №${t.number}'),
          subtitle: Text('${t.capacity} мест'),
        ),
    ];
  }

  List<Widget> _cabinTiles(List<_Grp> cabins) {
    final out = <Widget>[];
    for (final c in cabins) {
      if (c.tables.length == 1) {
        final t = c.tables.first;
        out.add(RadioListTile<int>(
          value: t.id,
          groupValue: selectedTableId,
          onChanged: (v) {
            if (v != null) onSelected(v);
          },
          dense: true,
          title: Text(c.name.isEmpty ? 'Кабинка' : c.name),
          subtitle: Text('${t.capacity} мест'),
        ));
      } else {
        for (final t in c.tables) {
          out.add(RadioListTile<int>(
            value: t.id,
            groupValue: selectedTableId,
            onChanged: (v) {
              if (v != null) onSelected(v);
            },
            dense: true,
            title:
                Text('${c.name.isEmpty ? "Кабинка" : c.name} · стол №${t.number}'),
            subtitle: Text('${t.capacity} мест'),
          ));
        }
      }
    }
    return out;
  }
}

class _Grp {
  _Grp({
    required this.name,
    required this.zoneType,
    required this.tables,
  });
  final String name;
  final String zoneType;
  final List<TableInfo> tables;
}

class _Header extends StatelessWidget {
  const _Header({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(label,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
