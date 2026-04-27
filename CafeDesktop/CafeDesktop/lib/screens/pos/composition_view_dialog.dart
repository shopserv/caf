import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/menu_api.dart';
import '../../core/models/models.dart';
import '../../core/theme.dart';

/// Просмотр состава блюда (без граммовок). Если у блюда есть калькуляция —
/// берём из неё, иначе из ручного поля `composition`.
Future<void> showCompositionDialog(BuildContext context, MenuItem item) {
  return showDialog<void>(
    context: context,
    builder: (_) => _CompositionViewDialog(item: item),
  );
}

class _CompositionViewDialog extends ConsumerWidget {
  const _CompositionViewDialog({required this.item});
  final MenuItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final fut = ref.watch(_compositionProvider(item.id));
    return AlertDialog(
      title: Row(children: [
        Text(item.emoji, style: const TextStyle(fontSize: 22)),
        const SizedBox(width: 8),
        Expanded(
          child: Text('Состав: ${item.nameRu}',
              maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
      ]),
      content: SizedBox(
        width: 360,
        child: fut.when(
          loading: () => const SizedBox(
            height: 80,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(8),
            child: Text('Ошибка загрузки состава: $e',
                style: TextStyle(color: cs.error)),
          ),
          data: (c) {
            if (c.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Состав не указан. Добавьте его на вкладке «Меню» →\nкнопка «Состав».',
                  style: AppTextStyles.bodyMuted,
                ),
              );
            }
            final hint = c.source == 'recipe'
                ? 'Из калькуляции (без граммовок)'
                : 'Указано вручную';
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hint, style: AppTextStyles.captionOf(context)),
                const SizedBox(height: 8),
                ...c.ingredients.map((name) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(children: [
                        Icon(Icons.fiber_manual_record,
                            size: 8, color: cs.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(name)),
                      ]),
                    )),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Закрыть'),
        ),
      ],
    );
  }
}

final _compositionProvider = FutureProvider.autoDispose
    .family<MenuItemComposition, int>((ref, id) {
  return ref.watch(menuApiProvider).getComposition(id);
});
