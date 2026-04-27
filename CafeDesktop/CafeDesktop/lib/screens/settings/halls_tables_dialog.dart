import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/halls_api.dart';
import '../../core/api/tables_api.dart';
import '../../core/models/models.dart';
import '../../core/providers/tables_providers.dart';
import '../../core/theme.dart';
import '../../core/layout.dart';

/// Тип зоны: ``hall`` (зал), ``terrace`` (терраса), ``cabin`` (кабинка).
String _zoneLabel(String zone) {
  switch (zone) {
    case 'cabin':
      return 'Кабинка';
    case 'terrace':
      return 'Терраса';
    default:
      return 'Зал';
  }
}

Color _zoneColor(String zone) {
  switch (zone) {
    case 'cabin':
      return Colors.purple;
    case 'terrace':
      return Colors.teal;
    default:
      return AppColors.primary;
  }
}

/// Управление залами и столиками. Открывается из Настроек.
class HallsTablesDialog extends ConsumerStatefulWidget {
  const HallsTablesDialog({super.key});

  @override
  ConsumerState<HallsTablesDialog> createState() =>
      _HallsTablesDialogState();
}

class _HallsTablesDialogState extends ConsumerState<HallsTablesDialog> {
  Future<List<HallInfo>>? _halls;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _halls = ref.read(hallsApiProvider).list();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 760, maxHeight: 760),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                      child: Text('Залы и столики',
                          style: AppTextStyles.h2)),
                  FilledButton.icon(
                    onPressed: _newGroup,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Создать группу'),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: FutureBuilder<List<HallInfo>>(
                  future: _halls,
                  builder: (_, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(
                          child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return Center(child: Text('Ошибка: ${snap.error}'));
                    }
                    final halls = snap.data ?? [];
                    if (halls.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.table_restaurant_outlined,
                                  size: 48, color: AppColors.textMuted),
                              const SizedBox(height: 8),
                              const Text('Залов пока нет'),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: _newGroup,
                                icon: const Icon(Icons.add),
                                label: const Text('Создать первую группу'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    // Кабинки объединяем в одну группу «Кабинки»,
                    // обычные залы/террасы — каждый отдельной карточкой.
                    final cabins = halls
                        .where((h) => h.zoneType == 'cabin')
                        .toList();
                    final others = halls
                        .where((h) => h.zoneType != 'cabin')
                        .toList();
                    final entries = <Widget>[
                      for (final h in others)
                        _HallCard(
                          hall: h,
                          onReload: () {
                            _reload();
                            ref.invalidate(tablesProvider);
                          },
                        ),
                      if (cabins.isNotEmpty)
                        _CabinGroupCard(
                          cabins: cabins,
                          onReload: () {
                            _reload();
                            ref.invalidate(tablesProvider);
                          },
                        ),
                    ];
                    return ListView.separated(
                      itemCount: entries.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: 12),
                      itemBuilder: (_, i) => entries[i],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _newGroup() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => const _NewGroupDialog(),
    );
    if (created == true) {
      _reload();
      ref.invalidate(tablesProvider);
    }
  }
}

class _ZoneBadge extends StatelessWidget {
  const _ZoneBadge({required this.zone});
  final String zone;

  @override
  Widget build(BuildContext context) {
    final c = _zoneColor(zone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        border: Border.all(color: c.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(_zoneLabel(zone),
          style: AppTextStyles.caption
              .copyWith(color: c, fontWeight: FontWeight.w600)),
    );
  }
}

class _HallCard extends ConsumerWidget {
  const _HallCard({required this.hall, required this.onReload});

  final HallInfo hall;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _ZoneBadge(zone: hall.zoneType),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(hall.name, style: AppTextStyles.h3),
                ),
                Text('${hall.tablesCount} столов',
                    style: AppTextStyles.caption),
                const SizedBox(width: 12),
                IconButton(
                  tooltip: 'Редактировать',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => _HallEditDialog(hall: hall),
                    );
                    if (ok == true) onReload();
                  },
                ),
                IconButton(
                  tooltip: 'Добавить столики',
                  icon: const Icon(Icons.add_box_outlined),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => _AddTablesDialog(hallId: hall.id),
                    );
                    if (ok == true) onReload();
                  },
                ),
                IconButton(
                  tooltip: 'Удалить зал',
                  icon: const Icon(Icons.delete_outline,
                      color: AppColors.danger),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: Text(
                            'Удалить ${_zoneLabel(hall.zoneType).toLowerCase()}?'),
                        content: Text(
                            '«${hall.name}» и все его ${hall.tablesCount} столиков будут деактивированы.'),
                        actions: [
                          TextButton(
                              onPressed: () =>
                                  Navigator.of(context).pop(false),
                              child: const Text('Отмена')),
                          FilledButton(
                              onPressed: () =>
                                  Navigator.of(context).pop(true),
                              child: const Text('Удалить')),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await ref.read(hallsApiProvider).delete(hall.id);
                      onReload();
                    }
                  },
                ),
              ],
            ),
            if (hall.description != null && hall.description!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(hall.description!,
                    style: AppTextStyles.bodyMuted),
              ),
            if (hall.tables.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final t in hall.tables)
                    Chip(
                      // В кабинке с одним столом нумерация лишняя —
                      // показываем только вместимость, иначе все
                      // карточки выглядят как «№1 · 6м».
                      label: Text(
                        hall.zoneType.toLowerCase() == 'cabin' &&
                                hall.tables.length == 1
                            ? '${t.capacity}м'
                            : '№${t.number} · ${t.capacity}м',
                      ),
                      visualDensity: VisualDensity.compact,
                      onDeleted: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('Удалить стол?'),
                            content: Text('Стол №${t.number} будет удалён.'),
                            actions: [
                              TextButton(
                                  onPressed: () =>
                                      Navigator.of(context).pop(false),
                                  child: const Text('Отмена')),
                              FilledButton(
                                  onPressed: () =>
                                      Navigator.of(context).pop(true),
                                  child: const Text('Удалить')),
                            ],
                          ),
                        );
                        if (ok == true) {
                          await ref.read(tablesApiProvider).delete(t.id);
                          onReload();
                        }
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Объединённая карточка «Кабинки» для списка залов в настройках:
/// схлопывает все `zone_type='cabin'` в одну панель со сводкой и
/// разворачивающимся списком кабинок-строчек. Логика действий
/// (редактирование, удаление, добавление столов) по каждой кабинке
/// остаётся доступной через обычный _HallCard внутри ExpansionTile.
class _CabinGroupCard extends ConsumerWidget {
  const _CabinGroupCard({required this.cabins, required this.onReload});

  final List<HallInfo> cabins;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalTables = cabins.fold<int>(0, (s, h) => s + h.tablesCount);
    final totalCapacity = cabins.fold<int>(
        0, (s, h) => s + h.tables.fold<int>(0, (x, t) => x + t.capacity));
    return Card(
      child: Column(
        children: [
          ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 12),
            childrenPadding: const EdgeInsets.fromLTRB(0, 0, 0, 8),
            leading: const _ZoneBadge(zone: 'cabin'),
            title: const Text('Кабинки', style: AppTextStyles.h3),
            subtitle: Text(
              '${cabins.length} '
              '${_pluralCabin(cabins.length)} · '
              '$totalTables столов · до $totalCapacity чел.',
              style: AppTextStyles.caption,
            ),
            children: [
              for (final c in cabins)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: _HallCard(hall: c, onReload: onReload),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

String _pluralCabin(int n) {
  final m10 = n % 10;
  final m100 = n % 100;
  if (m100 >= 11 && m100 <= 14) return 'кабинок';
  if (m10 == 1) return 'кабинка';
  if (m10 >= 2 && m10 <= 4) return 'кабинки';
  return 'кабинок';
}

/// Диалог нового зала / террасы / кабинок с тремя вкладками.
class _NewGroupDialog extends ConsumerStatefulWidget {
  const _NewGroupDialog();

  @override
  ConsumerState<_NewGroupDialog> createState() => _NewGroupDialogState();
}

class _NewGroupDialogState extends ConsumerState<_NewGroupDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 3, vsync: this);
  bool _saving = false;

  // --- Зал ---
  final _hallName = TextEditingController(text: 'Зал 1');
  final _hallTables = TextEditingController(text: '6');
  final _hallCapacity = TextEditingController(text: '4');

  // --- Терраса ---
  final _terraceName = TextEditingController(text: 'Терраса');
  final _terraceTables = TextEditingController(text: '4');
  final _terraceCapacity = TextEditingController(text: '4');

  // --- Кабинки ---
  final _cabinPrefix = TextEditingController(text: 'Кабинка');
  final _cabinCount = TextEditingController(text: '3');
  final _cabinTablesPer = TextEditingController(text: '1');
  final _cabinCapacity = TextEditingController(text: '6');

  @override
  void dispose() {
    _tab.dispose();
    _hallName.dispose();
    _hallTables.dispose();
    _hallCapacity.dispose();
    _terraceName.dispose();
    _terraceTables.dispose();
    _terraceCapacity.dispose();
    _cabinPrefix.dispose();
    _cabinCount.dispose();
    _cabinTablesPer.dispose();
    _cabinCapacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Создать группу'),
      content: SizedBox(
        width: 480,
        height: 360,
        child: Column(
          children: [
            TabBar(
              controller: _tab,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textMuted,
              tabs: const [
                Tab(text: 'Зал'),
                Tab(text: 'Терраса'),
                Tab(text: 'Кабинки'),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: TabBarView(
                controller: _tab,
                children: [
                  _buildHallForm(
                    name: _hallName,
                    count: _hallTables,
                    capacity: _hallCapacity,
                    hint:
                        'Введите название зала, количество столов и вместимость каждого. Все столы создадутся одной кнопкой.',
                  ),
                  _buildHallForm(
                    name: _terraceName,
                    count: _terraceTables,
                    capacity: _terraceCapacity,
                    hint:
                        'Терраса работает как зал — те же поля, но в дашборде помечается отдельным цветом.',
                  ),
                  _buildCabinsForm(),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Создать'),
        ),
      ],
    );
  }

  Widget _buildHallForm({
    required TextEditingController name,
    required TextEditingController count,
    required TextEditingController capacity,
    required String hint,
  }) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(hint,
              style: AppTextStyles.bodyMuted.copyWith(fontSize: 12)),
          const SizedBox(height: 12),
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Название'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: count,
                  decoration:
                      const InputDecoration(labelText: 'Кол-во столов'),
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: capacity,
                  decoration: const InputDecoration(
                      labelText: 'Вместимость стола, чел.'),
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCabinsForm() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Создаются сразу N кабинок. Имена формируются как «Префикс N». В дашборде все кабинки сворачиваются в одну группу «Кабинки».',
            style: AppTextStyles.bodyMuted.copyWith(fontSize: 12),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _cabinPrefix,
            decoration: const InputDecoration(
                labelText: 'Префикс имени', hintText: 'Кабинка'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _cabinCount,
                  decoration:
                      const InputDecoration(labelText: 'Кол-во кабинок'),
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _cabinTablesPer,
                  decoration: const InputDecoration(
                      labelText: 'Столов в каждой'),
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _cabinCapacity,
            decoration: const InputDecoration(
                labelText: 'Вместимость стола, чел.'),
            keyboardType: TextInputType.number,
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final api = ref.read(hallsApiProvider);
      switch (_tab.index) {
        case 0:
          if (_hallName.text.trim().isEmpty) {
            _err('Введите название зала');
            return;
          }
          await api.create(
            name: _hallName.text.trim(),
            zoneType: 'hall',
            tablesCount: int.tryParse(_hallTables.text) ?? 0,
            tablesCapacity: int.tryParse(_hallCapacity.text) ?? 4,
          );
          break;
        case 1:
          if (_terraceName.text.trim().isEmpty) {
            _err('Введите название террасы');
            return;
          }
          await api.create(
            name: _terraceName.text.trim(),
            zoneType: 'terrace',
            tablesCount: int.tryParse(_terraceTables.text) ?? 0,
            tablesCapacity: int.tryParse(_terraceCapacity.text) ?? 4,
          );
          break;
        case 2:
          final count = int.tryParse(_cabinCount.text) ?? 0;
          if (count <= 0) {
            _err('Кол-во кабинок должно быть > 0');
            return;
          }
          await api.createCabinsBulk(
            namePrefix: _cabinPrefix.text.trim().isEmpty
                ? 'Кабинка'
                : _cabinPrefix.text.trim(),
            count: count,
            tablesPerCabin: int.tryParse(_cabinTablesPer.text) ?? 1,
            tablesCapacity: int.tryParse(_cabinCapacity.text) ?? 4,
          );
          break;
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _err('Ошибка: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _err(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }
}

/// Простой редактор существующего зала: имя, описание, тип зоны.
class _HallEditDialog extends ConsumerStatefulWidget {
  const _HallEditDialog({required this.hall});
  final HallInfo hall;

  @override
  ConsumerState<_HallEditDialog> createState() => _HallEditDialogState();
}

class _HallEditDialogState extends ConsumerState<_HallEditDialog> {
  late final _name = TextEditingController(text: widget.hall.name);
  late final _desc =
      TextEditingController(text: widget.hall.description ?? '');
  late String _zone = widget.hall.zoneType;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Редактировать'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Название'),
              autofocus: true,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _desc,
              decoration:
                  const InputDecoration(labelText: 'Описание (опционально)'),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            const Text('Тип зоны', style: AppTextStyles.caption),
            const SizedBox(height: 4),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'hall', label: Text('Зал')),
                ButtonSegment(value: 'terrace', label: Text('Терраса')),
                ButtonSegment(value: 'cabin', label: Text('Кабинка')),
              ],
              selected: {_zone},
              onSelectionChanged: (s) => setState(() => _zone = s.first),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Сохранить'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      await ref.read(hallsApiProvider).update(
            widget.hall.id,
            name: _name.text.trim(),
            description: _desc.text.trim(),
            zoneType: _zone,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _AddTablesDialog extends ConsumerStatefulWidget {
  const _AddTablesDialog({required this.hallId});
  final int hallId;

  @override
  ConsumerState<_AddTablesDialog> createState() =>
      _AddTablesDialogState();
}

class _AddTablesDialogState extends ConsumerState<_AddTablesDialog> {
  final _count = TextEditingController(text: '1');
  final _capacity = TextEditingController(text: '4');
  bool _saving = false;

  @override
  void dispose() {
    _count.dispose();
    _capacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Добавить столики'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _count,
              decoration:
                  const InputDecoration(labelText: 'Количество'),
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _capacity,
              decoration: const InputDecoration(
                  labelText: 'Вместимость каждого'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена')),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Добавить'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      await ref.read(hallsApiProvider).addTables(
            widget.hallId,
            count: int.tryParse(_count.text) ?? 1,
            capacity: int.tryParse(_capacity.text) ?? 4,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
