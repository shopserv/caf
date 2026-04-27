import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/terminals_api.dart';
import '../../core/theme.dart';
import '../../core/layout.dart';

/// Диалог «Активные терминалы» — список текущих сессий (порт PyQt-вкладки
/// `Терминалы`). Эндпоинт `GET /auth/active-sessions`.
class TerminalsDialog extends ConsumerWidget {
  const TerminalsDialog({super.key});

  String _fmt(DateTime d) => DateFormat('dd.MM.yy HH:mm').format(d);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(activeTerminalsProvider);
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 560, maxHeight: 520),
        child: Column(
          children: [
            AppBar(
              title: const Text('Активные терминалы'),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  tooltip: 'Обновить',
                  onPressed: () => ref.invalidate(activeTerminalsProvider),
                  icon: const Icon(Icons.refresh),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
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
                data: (list) {
                  if (list.isEmpty) {
                    return const Center(
                        child: Text('Нет активных терминалов',
                            style: AppTextStyles.bodyMuted));
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final s = list[i];
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.desktop_windows_outlined),
                          title:
                              Text(s.clientId ?? 'terminal #${s.sessionId}'),
                          subtitle: Text([
                            s.user,
                            s.role,
                            if ((s.ip ?? '').isNotEmpty) 'IP: ${s.ip}',
                          ].join('  ·  ')),
                          trailing: s.since != null
                              ? Text(_fmt(s.since!),
                                  style: AppTextStyles.caption)
                              : null,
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
