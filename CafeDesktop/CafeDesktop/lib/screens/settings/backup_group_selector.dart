import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/backup_api.dart';
import '../../core/theme.dart';

/// Диалог выбора групп таблиц (чек-боксы) для создания бэкапа или
/// очистки БД. Возвращает список ключей групп или `null`, если
/// пользователь отменил действие.
///
/// [destructive] = `true` для очистки — у безопасных-по-умолчанию групп
/// сразу проставляются галочки, опасные (users/menu/settings) выключены.
Future<List<String>?> showBackupGroupSelector(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required String confirmLabel,
  bool destructive = false,
}) async {
  return showDialog<List<String>>(
    context: context,
    builder: (_) => _BackupGroupSelectorDialog(
      title: title,
      confirmLabel: confirmLabel,
      destructive: destructive,
    ),
  );
}

class _BackupGroupSelectorDialog extends ConsumerStatefulWidget {
  const _BackupGroupSelectorDialog({
    required this.title,
    required this.confirmLabel,
    required this.destructive,
  });

  final String title;
  final String confirmLabel;
  final bool destructive;

  @override
  ConsumerState<_BackupGroupSelectorDialog> createState() =>
      _BackupGroupSelectorDialogState();
}

class _BackupGroupSelectorDialogState
    extends ConsumerState<_BackupGroupSelectorDialog> {
  /// Текущее состояние чек-боксов: ключ группы → выбран ли.
  final Map<String, bool> _selected = {};
  bool _initialised = false;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(backupGroupsProvider);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 480,
        child: async.when(
          loading: () => const SizedBox(
            height: 120,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Text('Ошибка: $e', style: AppTextStyles.bodyMuted),
          data: (catalog) {
            if (!_initialised) {
              for (final g in catalog.groups) {
                _selected[g.key] = widget.destructive
                    ? catalog.defaultClear.contains(g.key)
                    : true;
              }
              _initialised = true;
            }
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => setState(() {
                          for (final g in catalog.groups) {
                            _selected[g.key] = true;
                          }
                        }),
                        icon: const Icon(Icons.select_all, size: 18),
                        label: const Text('Все'),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(() {
                          for (final g in catalog.groups) {
                            _selected[g.key] = false;
                          }
                        }),
                        icon: const Icon(Icons.deselect, size: 18),
                        label: const Text('Снять'),
                      ),
                      if (widget.destructive)
                        TextButton.icon(
                          onPressed: () => setState(() {
                            for (final g in catalog.groups) {
                              _selected[g.key] =
                                  catalog.defaultClear.contains(g.key);
                            }
                          }),
                          icon: const Icon(Icons.shield_outlined, size: 18),
                          label: const Text('По умолчанию'),
                        ),
                    ],
                  ),
                  const Divider(height: 1),
                  for (final g in catalog.groups)
                    _GroupTile(
                      group: g,
                      value: _selected[g.key] ?? false,
                      destructive: widget.destructive,
                      onChanged: (v) =>
                          setState(() => _selected[g.key] = v ?? false),
                    ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () {
            final keys = _selected.entries
                .where((e) => e.value)
                .map((e) => e.key)
                .toList();
            if (keys.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Выберите хотя бы одну группу')));
              return;
            }
            Navigator.of(context).pop(keys);
          },
          style: widget.destructive
              ? FilledButton.styleFrom(backgroundColor: AppColors.danger)
              : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({
    required this.group,
    required this.value,
    required this.destructive,
    required this.onChanged,
  });

  final BackupGroup group;
  final bool value;
  final bool destructive;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    final dangerHint = destructive && !group.safeToClear;
    return CheckboxListTile(
      value: value,
      onChanged: onChanged,
      controlAffinity: ListTileControlAffinity.leading,
      dense: true,
      title: Row(
        children: [
          Expanded(child: Text(group.label)),
          if (dangerHint)
            const Tooltip(
              message: 'Опасная группа: содержит пользователей/меню/настройки. '
                  'Очистка снесёт справочники и учётные записи.',
              child: Icon(Icons.warning_amber_rounded,
                  size: 18, color: AppColors.danger),
            ),
        ],
      ),
      subtitle: Text(
        '${group.description}\n'
        'таблицы: ${group.tables.join(", ")}',
        style: AppTextStyles.caption,
      ),
    );
  }
}
