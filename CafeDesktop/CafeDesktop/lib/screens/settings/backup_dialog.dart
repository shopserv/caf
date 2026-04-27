import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/api/backup_api.dart';
import '../../core/theme.dart';
import '../../widgets/password_field.dart';
import 'backup_group_selector.dart';
import '../../core/layout.dart';

/// Достаёт человекочитаемое сообщение из ошибки Dio:
/// если в response.data.detail есть текст — берём его, иначе e.toString().
String _extractError(Object e) {
  if (e is DioException) {
    final data = e.response?.data;
    if (data is Map && data['detail'] is String) {
      return data['detail'] as String;
    }
    if (data is String && data.isNotEmpty) return data;
    final code = e.response?.statusCode;
    if (code != null) return 'HTTP $code: ${e.message ?? e.type.name}';
  }
  return e.toString();
}

/// Диалог «Бекап и безопасность» — полный порт PyQt-вкладки.
/// Возможности:
///   • Создать резервную копию БД (pg_dump на сервере)
///   • Список доступных бекапов, скачивание, восстановление
///   • Загрузить .sql-файл с компьютера на сервер
///   • Полная очистка БД (TRUNCATE основных таблиц)
/// Все операции требуют пароль администратора.
class BackupDialog extends ConsumerStatefulWidget {
  const BackupDialog({super.key});

  @override
  ConsumerState<BackupDialog> createState() => _BackupDialogState();
}

class _BackupDialogState extends ConsumerState<BackupDialog> {
  bool _busy = false;

  Future<String?> _askPassword(String title) async {
    final ctrl = TextEditingController();
    final pwd = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: PasswordField(
          controller: ctrl,
          autofocus: true,
          label: 'Пароль администратора',
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text),
              child: const Text('Подтвердить')),
        ],
      ),
    );
    return (pwd == null || pwd.isEmpty) ? null : pwd;
  }

  Future<void> _createBackup() async {
    final groups = await showBackupGroupSelector(
      context,
      ref,
      title: 'Что включить в бэкап?',
      confirmLabel: 'Далее',
    );
    if (groups == null) return;
    if (!mounted) return;
    final pwd = await _askPassword('Создать бекап');
    if (pwd == null) return;
    setState(() => _busy = true);
    try {
      final file = await ref
          .read(backupApiProvider)
          .create(adminPassword: pwd, groups: groups);
      if (!mounted) return;
      ref.invalidate(backupListProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Бекап создан: ${file.filename} · ${file.sizeMb} МБ')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: ${_extractError(e)}'), duration: const Duration(seconds: 12)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(BackupFile f) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Восстановить бекап?'),
        content: Text(
            'Все текущие данные будут заменены содержимым «${f.filename}». '
            'Продолжить?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style:
                  FilledButton.styleFrom(backgroundColor: AppColors.danger),
              child: const Text('Восстановить')),
        ],
      ),
    );
    if (confirm != true) return;
    final pwd = await _askPassword('Восстановить бекап');
    if (pwd == null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(backupApiProvider)
          .restore(filename: f.filename, adminPassword: pwd);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Бекап «${f.filename}» восстановлен')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: ${_extractError(e)}'), duration: const Duration(seconds: 12)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download(BackupFile f) async {
    setState(() => _busy = true);
    try {
      final bytes = await ref.read(backupApiProvider).download(f.filename);
      final dir = await getDownloadsDirectory() ??
          await getApplicationDocumentsDirectory();
      final path = '${dir.path}${Platform.pathSeparator}${f.filename}';
      await File(path).writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Сохранено в $path')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: ${_extractError(e)}'), duration: const Duration(seconds: 12)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upload() async {
    final result = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['sql']);
    if (result == null || result.files.isEmpty) return;
    final f = result.files.single;
    final bytes = f.bytes ??
        (f.path != null ? await File(f.path!).readAsBytes() : null);
    if (bytes == null) return;
    setState(() => _busy = true);
    try {
      final uploaded = await ref
          .read(backupApiProvider)
          .upload(filename: f.name, bytes: bytes);
      if (!mounted) return;
      ref.invalidate(backupListProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Загружено: ${uploaded.filename} · ${uploaded.sizeMb} МБ')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: ${_extractError(e)}'), duration: const Duration(seconds: 12)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clearDb() async {
    final groups = await showBackupGroupSelector(
      context,
      ref,
      title: 'Что очистить?',
      confirmLabel: 'Очистить',
      destructive: true,
    );
    if (groups == null) return;
    if (!mounted) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Подтвердить очистку'),
        content: Text(
          'Будут безвозвратно удалены данные в группах:\n• ${groups.join("\n• ")}\n\n'
          'Действие необратимо. Рекомендуется заранее создать бэкап.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style:
                  FilledButton.styleFrom(backgroundColor: AppColors.danger),
              child: const Text('Очистить')),
        ],
      ),
    );
    if (confirm != true) return;
    if (!mounted) return;
    final pwd = await _askPassword('Очистка БД');
    if (pwd == null) return;
    setState(() => _busy = true);
    try {
      final msg = await ref
          .read(backupApiProvider)
          .clearDatabase(adminPassword: pwd, groups: groups);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: ${_extractError(e)}'), duration: const Duration(seconds: 12)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(backupListProvider);
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 640, maxHeight: 720),
        child: Column(
          children: [
            AppBar(
              title: const Text('Бекап и безопасность'),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                    icon: const Icon(Icons.close),
                    onPressed:
                        _busy ? null : () => Navigator.of(context).pop()),
              ],
            ),
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : _createBackup,
                    icon: const Icon(Icons.backup_outlined),
                    label: const Text('Создать бекап'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _upload,
                    icon: const Icon(Icons.upload_file_outlined),
                    label: const Text('Загрузить .sql'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => ref.invalidate(backupListProvider),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Обновить'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _clearDb,
                    icon: const Icon(Icons.delete_sweep_outlined,
                        color: AppColors.danger),
                    label: const Text('Очистить БД',
                        style: TextStyle(color: AppColors.danger)),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: async.when(
                skipLoadingOnReload: true,
          loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(
                    child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text('Ошибка: $err',
                            style: AppTextStyles.bodyMuted))),
                data: (files) {
                  if (files.isEmpty) {
                    return const Center(
                        child: Text('Бекапов пока нет',
                            style: AppTextStyles.bodyMuted));
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: files.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final f = files[i];
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.description_outlined),
                          title: SelectableText(f.filename),
                          subtitle: Text('${f.sizeMb} МБ'),
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              IconButton(
                                tooltip: 'Скачать',
                                onPressed:
                                    _busy ? null : () => _download(f),
                                icon: const Icon(Icons.download_outlined),
                              ),
                              IconButton(
                                tooltip: 'Восстановить',
                                onPressed:
                                    _busy ? null : () => _restore(f),
                                icon: const Icon(Icons.restore_outlined),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Ensure `services` import is retained if needed for clipboard in future.
// ignore: unused_element
void _keep() => Clipboard.getData(Clipboard.kTextPlain);
