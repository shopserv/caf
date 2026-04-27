import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/ru.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/virtual_keyboard.dart';

class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key});
  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => context.read<AppState>().refreshTables());
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    // Делим на залы/террасы (вверх) и кабинки (вниз).
    final halls = <int, List<TableInfo>>{};
    final cabinHallIds = <int>{};
    final hallNames = <int, String>{};
    final hallZone = <int, String>{};
    for (final t in app.tables) {
      final hid = t.hallId ?? -1;
      halls.putIfAbsent(hid, () => []).add(t);
      hallNames[hid] = t.hallName ?? 'Зал';
      hallZone[hid] = (t.zoneType ?? 'hall').toLowerCase();
      if (t.isCabin) cabinHallIds.add(hid);
    }
    final hallIds = halls.keys
        .where((id) => !cabinHallIds.contains(id))
        .toList()
      ..sort((a, b) =>
          (hallNames[a] ?? '').compareTo(hallNames[b] ?? ''));
    final cabins = cabinHallIds.toList()
      ..sort((a, b) =>
          (hallNames[a] ?? '').compareTo(hallNames[b] ?? ''));
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(L.navTables,
                  style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 22,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              IconButton(
                onPressed: () => app.refreshTables(),
                icon: Icon(Icons.refresh, color: AppColors.text),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              children: [
                for (final id in hallIds) ...[
                  _SectionHeader(
                    icon: hallZone[id] == 'terrace'
                        ? Icons.deck_outlined
                        : Icons.table_restaurant_outlined,
                    title: hallNames[id] ?? 'Зал',
                    subtitle: '${halls[id]!.length} столов',
                  ),
                  const SizedBox(height: 6),
                  LayoutBuilder(
                    builder: (ctx, c) {
                      final cross = (c.maxWidth / 180).floor().clamp(2, 8);
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: halls[id]!.length,
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cross,
                          childAspectRatio: 1,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemBuilder: (_, i) =>
                            _TableTile(t: halls[id]![i]),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                ],
                if (cabins.isNotEmpty) ...[
                  _SectionHeader(
                    icon: Icons.meeting_room_outlined,
                    title: 'Кабинки',
                    subtitle: '${cabins.length} кабинок',
                  ),
                  const SizedBox(height: 6),
                  LayoutBuilder(
                    builder: (ctx, c) {
                      // Кабинка как один тайл — даже если внутри 1 стол.
                      final cross = (c.maxWidth / 200).floor().clamp(2, 6);
                      final entries = <_CabinTile>[];
                      for (final id in cabins) {
                        final list = halls[id]!;
                        if (list.length == 1) {
                          entries.add(_CabinTile(
                            label: hallNames[id] ?? 'Кабинка',
                            t: list.first,
                          ));
                        } else {
                          for (final t in list) {
                            entries.add(_CabinTile(
                              label:
                                  '${hallNames[id] ?? 'Кабинка'} · №${t.number}',
                              t: t,
                            ));
                          }
                        }
                      }
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: entries.length,
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cross,
                          childAspectRatio: 1.2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemBuilder: (_, i) => _TableTile(
                          t: entries[i].t,
                          customLabel: entries[i].label,
                        ),
                      );
                    },
                  ),
                ],
                if (app.tables.isEmpty)
                  Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: Text('Нет столов',
                          style: TextStyle(color: AppColors.textMuted)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.gold),
          const SizedBox(width: 8),
          Text(title,
              style: TextStyle(
                color: AppColors.text,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              )),
          const SizedBox(width: 8),
          Text('· $subtitle',
              style: TextStyle(
                  color: AppColors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _CabinTile {
  _CabinTile({required this.label, required this.t});
  final String label;
  final TableInfo t;
}

class _TableTile extends StatelessWidget {
  final TableInfo t;
  // Если стол находится в кабинке, имя стола заменяется именем кабинки
  // (см. вызов из секции «Кабинки» в TablesScreen). Это та же логика,
  // что и в десктопе: «в кабинке обычно один стол, нумерация лишняя».
  final String? customLabel;
  const _TableTile({required this.t, this.customLabel});
  @override
  Widget build(BuildContext context) {
    final color = t.status == 'empty'
        ? AppColors.green
        : t.status == 'occupied'
            ? AppColors.red
            : AppColors.gold;
    final label = customLabel ?? 'Стол ${t.number}';
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _menu(context),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.6)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(t.isCabin ? Icons.meeting_room_outlined : Icons.table_bar,
                      color: color, size: 22),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w800,
                            fontSize: 18)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text('${t.capacity} мест',
                  style: TextStyle(color: AppColors.textDim, fontSize: 12)),
              const Spacer(),
              if (t.activeOrderId != null) ...[
                Text('Заказ #${t.activeOrderNumber}',
                    style: const TextStyle(color: AppColors.gold)),
                Text('${t.activeOrderTotal?.toStringAsFixed(2) ?? '0'} m',
                    style: const TextStyle(
                        color: AppColors.gold, fontWeight: FontWeight.w700)),
              ] else if (t.reservedFor != null && t.reservedFor!.isNotEmpty)
                Text('Бронь: ${t.reservedFor}',
                    style: TextStyle(color: AppColors.textDim, fontSize: 12))
              else
                Text('Свободен',
                    style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _menu(BuildContext context) async {
    final app = context.read<AppState>();
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.bookmark_outline, color: AppColors.gold),
              title: Text('Забронировать',
                  style: TextStyle(color: AppColors.text)),
              onTap: () => Navigator.pop(context, 'reserve'),
            ),
            ListTile(
              leading: const Icon(Icons.check, color: AppColors.green),
              title: Text('Освободить',
                  style: TextStyle(color: AppColors.text)),
              onTap: () => Navigator.pop(context, 'free'),
            ),
          ],
        ),
      ),
    );
    if (action == 'reserve') {
      final name = TextEditingController();
      final res = await showDialog<String>(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Бронь на имя',
              style: TextStyle(color: AppColors.gold)),
          content: VirtualKeyboardField(controller: name, hint: 'Имя'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(L.cancel)),
            ElevatedButton(
                onPressed: () => Navigator.pop(context, name.text),
                child: const Text(L.save)),
          ],
        ),
      );
      if (res != null && res.trim().isNotEmpty) {
        try {
          await app.api.reserveTable(t.id, res.trim());
          app.refreshTables();
        } on ApiException catch (e) {
          if (context.mounted) showToast(context, e.message, error: true);
        }
      }
    } else if (action == 'free') {
      try {
        await app.api.freeTable(t.id);
        app.refreshTables();
      } on ApiException catch (e) {
        if (context.mounted) showToast(context, e.message, error: true);
      }
    }
  }
}
