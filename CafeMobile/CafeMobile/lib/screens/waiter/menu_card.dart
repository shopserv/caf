import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/menu_api.dart';
import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models/menu.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';

/// Карточка блюда с фото/эмодзи и ценой.
///
/// Тап — добавляет блюдо в корзину. Если в настройках сервера включен
/// `show_composition`, на карточке появляется кнопка-иконка «Состав»
/// (как на десктопе) — она открывает модалку с составом без добавления
/// блюда в корзину. Long-press также открывает состав.
class MenuItemCard extends ConsumerWidget {
  const MenuItemCard({
    super.key,
    required this.item,
    required this.compositionEnabled,
    required this.onPick,
  });

  final MenuItem item;
  final bool compositionEnabled;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = absoluteUrl(ref, item.imageUrl);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: item.isAvailable ? onPick : null,
        onLongPress: compositionEnabled
            ? () => showCompositionDialog(context, item)
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 1.4,
                  child: ColoredBox(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    child: url != null && url.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: url,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => const Center(
                              child:
                                  CircularProgressIndicator(strokeWidth: 1.5),
                            ),
                            errorWidget: (_, __, ___) =>
                                _EmojiHero(emoji: item.emoji),
                          )
                        : _EmojiHero(emoji: item.emoji),
                  ),
                ),
                if (compositionEnabled)
                  // Явная кнопка «Состав» (как на десктопе). Не блокирует
                  // тап по карточке — за счёт `Material(type: transparency)`.
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.45),
                      shape: const StadiumBorder(),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => showCompositionDialog(context, item),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.restaurant_menu,
                                  size: 14, color: Colors.white),
                              SizedBox(width: 4),
                              Text('Состав',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.nameRu,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      )),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(formatMoney(item.price),
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary)),
                      ),
                    ],
                  ),
                  if (!item.isAvailable)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text('нет в наличии',
                          style: TextStyle(
                              color: AppColors.danger, fontSize: 11)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmojiHero extends StatelessWidget {
  const _EmojiHero({required this.emoji});
  final String emoji;
  @override
  Widget build(BuildContext context) =>
      Center(child: Text(emoji, style: const TextStyle(fontSize: 56)));
}

Future<void> showCompositionDialog(BuildContext context, MenuItem item) {
  return showDialog<void>(
    context: context,
    builder: (_) => _CompositionDialog(item: item),
  );
}

class _CompositionDialog extends ConsumerWidget {
  const _CompositionDialog({required this.item});
  final MenuItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fut = ref.watch(_compositionProvider(item.id));
    return AlertDialog(
      title: Row(children: [
        Text(item.emoji, style: const TextStyle(fontSize: 22)),
        const SizedBox(width: 8),
        Expanded(
            child: Text('Состав: ${item.nameRu}',
                maxLines: 2, overflow: TextOverflow.ellipsis)),
      ]),
      content: SizedBox(
        width: context.dialogWidth(max: 360),
        child: fut.when(
          loading: () => const SizedBox(
            height: 80,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(8),
            child: Text('Ошибка загрузки состава: $e',
                style: const TextStyle(color: AppColors.danger)),
          ),
          data: (c) {
            if (c.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Состав не указан в системе.',
                  style: AppText.muted(context),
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
                Text(hint, style: AppText.muted(context)),
                const SizedBox(height: 8),
                if (c.ingredients.isNotEmpty)
                  ...c.ingredients.map((name) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(children: [
                          const Icon(Icons.fiber_manual_record,
                              size: 8, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(child: Text(name)),
                        ]),
                      ))
                else if (c.text.trim().isNotEmpty)
                  Text(c.text),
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
  return ref.watch(menuApiProvider).composition(id);
});

/// Грид категорий — стартовый экран добавления блюд (новый заказ или
/// редактирование активного). Эмодзи + название категории, тап
/// открывает блюда выбранной категории. Используется и в
/// `WaiterNewOrderScreen`, и в `WaiterOrderEditScreen` — благодаря
/// этому при добавлении нового блюда в активном заказе UI выглядит
/// идентично.
class CategoriesGrid extends ConsumerWidget {
  const CategoriesGrid({
    super.key,
    required this.catsAsync,
    required this.onPick,
  });
  final AsyncValue<List<MenuCategory>> catsAsync;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return catsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Ошибка: $e',
              textAlign: TextAlign.center, style: AppText.muted(context)),
        ),
      ),
      data: (cats) {
        final sorted = [...cats]
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        if (sorted.isEmpty) {
          return Center(
              child: Text('Категории не настроены',
                  style: AppText.muted(context)));
        }
        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 200,
            mainAxisExtent: 140,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: sorted.length,
          itemBuilder: (ctx, i) {
            final c = sorted[i];
            return Card(
              clipBehavior: Clip.antiAlias,
              elevation: 1,
              child: InkWell(
                onTap: () => onPick(c.key),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(c.emoji, style: const TextStyle(fontSize: 44)),
                      const SizedBox(height: 8),
                      Text(c.name,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14)),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Полоска «хлебные крошки» с кнопкой «назад к категориям» и
/// возможностью переключать активную категорию через popup-меню.
class CategoryBreadcrumb extends StatelessWidget {
  const CategoryBreadcrumb({
    super.key,
    required this.catsAsync,
    required this.activeCategory,
    required this.search,
    required this.onBack,
    required this.onCategorySelected,
  });

  final AsyncValue<List<MenuCategory>> catsAsync;
  final String activeCategory;
  final String search;
  final VoidCallback onBack;
  final ValueChanged<String> onCategorySelected;

  @override
  Widget build(BuildContext context) {
    final activeName = catsAsync.maybeWhen(
      data: (cats) {
        final m = cats.where((c) => c.key == activeCategory).toList();
        return m.isEmpty ? null : '${m.first.emoji} ${m.first.name}';
      },
      orElse: () => null,
    );
    final title = search.isNotEmpty
        ? 'Поиск: «$search»'
        : (activeName ?? 'Категория');
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Назад к категориям',
            icon: const Icon(Icons.arrow_back),
            onPressed: onBack,
          ),
          Expanded(
            child: Text(
              title,
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (activeCategory.isNotEmpty)
            catsAsync.maybeWhen(
              data: (cats) {
                final list = [...cats]
                  ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
                return PopupMenuButton<String>(
                  tooltip: 'Сменить категорию',
                  icon: const Icon(Icons.swap_horiz),
                  onSelected: onCategorySelected,
                  itemBuilder: (_) => [
                    for (final c in list)
                      PopupMenuItem<String>(
                        value: c.key,
                        child: Row(
                          children: [
                            Text(c.emoji),
                            const SizedBox(width: 8),
                            Expanded(child: Text(c.name)),
                          ],
                        ),
                      ),
                  ],
                );
              },
              orElse: () => const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }
}
