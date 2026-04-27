import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/menu_api.dart';
import '../../core/api_client.dart';
import '../../core/layout.dart';
import '../../core/models/models.dart';
import '../../core/providers/menu_providers.dart';
import '../../core/providers/stock_providers.dart';
import '../../core/theme.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/search_field.dart';
import '../../widgets/skeleton.dart';

class MenuMgmtScreen extends ConsumerStatefulWidget {
  const MenuMgmtScreen({super.key});

  @override
  ConsumerState<MenuMgmtScreen> createState() => _MenuMgmtScreenState();
}

class _MenuMgmtScreenState extends ConsumerState<MenuMgmtScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String? _category;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Меню'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Блюда'),
            Tab(text: 'Категории'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Обновить',
            onPressed: () {
              ref.invalidate(menuItemsProvider);
              ref.invalidate(menuCategoriesProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _MenuItemsTab(
            category: _category,
            query: _query,
            onCategory: (v) => setState(() => _category = v),
            onQuery: (q) => setState(() => _query = q),
          ),
          const _CategoriesTab(),
        ],
      ),
    );
  }
}

// ── Вкладка «Блюда» ───────────────────────────────────────────────────────
class _MenuItemsTab extends ConsumerWidget {
  const _MenuItemsTab({
    required this.category,
    required this.query,
    required this.onCategory,
    required this.onQuery,
  });

  final String? category;
  final String query;
  final ValueChanged<String?> onCategory;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(menuItemsProvider);
    final cats = ref.watch(menuCategoriesProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String?>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'Категория'),
                  isDense: true,
                  items: <DropdownMenuItem<String?>>[
                    const DropdownMenuItem(value: null, child: Text('Все')),
                    ...((cats.valueOrNull ?? const []).map((c) =>
                        DropdownMenuItem(
                            value: c.key, child: Text('${c.emoji} ${c.name}')))),
                  ],
                  onChanged: onCategory,
                ),
              ),
              SizedBox(
                width: 300,
                child: SearchField(
                  hint: 'Поиск по названию…',
                  initialValue: query,
                  onChanged: onQuery,
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openEditor(context, ref,
                    cats: cats.valueOrNull ?? const []),
                icon: const Icon(Icons.add),
                label: const Text('Блюдо'),
              ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: items.when(
              skipLoadingOnReload: true,
          loading: () => const ListSkeleton(),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('$err', style: AppTextStyles.bodyMuted),
                ),
              ),
              data: (list) {
                final filtered = list.where((m) {
                  if (category != null && m.category != category) return false;
                  if (query.isNotEmpty &&
                      !m.name.toLowerCase().contains(query.toLowerCase())) {
                    return false;
                  }
                  return true;
                }).toList();
                if (filtered.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Нет блюд', style: AppTextStyles.bodyMuted),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final m = filtered[i];
                    return _MenuItemCard(
                      item: m,
                      onEdit: () => _openEditor(context, ref,
                          cats: cats.valueOrNull ?? const [], edit: m),
                      onRecipe: () => _openRecipe(context, ref, m),
                      onComposition: () => _openComposition(context, ref, m),
                      onToggle: () async {
                        try {
                          await ref.read(menuApiProvider).toggle(m.id);
                          ref.invalidate(menuItemsProvider);
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Ошибка: $e')));
                        }
                      },
                      onDelete: () async {
                        final ok = await showConfirmDialog(context,
                            title: 'Удалить блюдо?',
                            message: m.name,
                            destructive: true);
                        if (!ok) return;
                        try {
                          await ref.read(menuApiProvider).delete(m.id);
                          if (!context.mounted) return;
                          ref.invalidate(menuItemsProvider);
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Ошибка: $e')));
                        }
                      },
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openEditor(BuildContext context, WidgetRef ref,
      {required List<MenuCategory> cats, MenuItem? edit}) async {
    final saved = await showAdaptiveSheet<bool>(
      context,
      builder: (_) => _MenuItemEditorSheet(item: edit, categories: cats),
    );
    if (saved == true) ref.invalidate(menuItemsProvider);
  }

  Future<void> _openRecipe(
      BuildContext context, WidgetRef ref, MenuItem item) async {
    await showAdaptiveSheet<void>(
      context,
      builder: (_) => _RecipeEditorSheet(item: item),
    );
    ref.invalidate(menuItemsProvider);
  }

  /// Ручной ввод состава блюда — используется, если калькуляция не ведётся.
  /// Сохраняется в `MenuItem.composition`. См. `routers/menu.py:set_composition`.
  Future<void> _openComposition(
      BuildContext context, WidgetRef ref, MenuItem item) async {
    final ctl = TextEditingController(text: item.composition ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Состав: ${item.nameRu}'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Перечислите ингредиенты через запятую или каждый с новой строки. '
                'Если у блюда есть калькуляция (Рецепт), состав в форме заказа '
                'будет браться из неё автоматически.',
                style: AppTextStyles.bodyMuted,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctl,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Состав',
                  hintText: 'курица, рис, морковь, специи',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена')),
          FilledButton(
            onPressed: () async {
              try {
                await ref
                    .read(menuApiProvider)
                    .setComposition(item.id, ctl.text.trim());
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text('Ошибка: $e')));
                }
              }
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    ctl.dispose();
    if (saved == true) ref.invalidate(menuItemsProvider);
  }
}

enum _MenuAction { edit, delete }

class _MenuItemCard extends StatelessWidget {
  const _MenuItemCard({
    required this.item,
    required this.onEdit,
    required this.onRecipe,
    required this.onComposition,
    required this.onToggle,
    required this.onDelete,
  });

  final MenuItem item;
  final VoidCallback onEdit;
  final VoidCallback onRecipe;
  final VoidCallback onComposition;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    // Структурированный layout: слева emoji+название, в центре чипы+тогл,
    // справа компактный блок кнопок (Рецепт, Состав, ⋮ Изменить/Удалить).
    // Раньше всё было в Wrap'е и при сужении окна разбегалось.
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: LayoutBuilder(builder: (_, c) {
          final compact = c.maxWidth < 760;
          final leading = Row(mainAxisSize: MainAxisSize.min, children: [
            Text(item.emoji, style: const TextStyle(fontSize: 26)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.nameRu,
                      style: AppTextStyles.h3,
                      overflow: TextOverflow.ellipsis),
                  if ((item.descriptionRu ?? '').isNotEmpty)
                    Text(item.descriptionRu!,
                        style: AppTextStyles.caption,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    _chip(item.category, AppColors.primary),
                    _chip(formatMoney(item.price), AppColors.info),
                  ]),
                ],
              ),
            ),
          ]);

          final toggle = Row(mainAxisSize: MainAxisSize.min, children: [
            Switch(value: item.isAvailable, onChanged: (_) => onToggle()),
            const SizedBox(width: 4),
            Text(item.isAvailable ? 'В продаже' : 'Скрыто',
                style: AppTextStyles.caption),
          ]);

          final actions = Row(mainAxisSize: MainAxisSize.min, children: [
            OutlinedButton.icon(
              onPressed: onRecipe,
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('Рецепт'),
            ),
            const SizedBox(width: 6),
            // Кнопка ручного ввода состава. Это НЕ замена «Рецепта»:
            // Рецепт нужен для калькуляции себестоимости, а состав
            // показывается клиенту в форме заказа (без граммовок).
            OutlinedButton.icon(
              onPressed: onComposition,
              icon: Icon(Icons.list_alt_outlined,
                  size: 18,
                  color: (item.composition ?? '').trim().isNotEmpty
                      ? AppColors.success
                      : null),
              label: const Text('Состав'),
            ),
            const SizedBox(width: 4),
            // Изменение/удаление прячем в меню — освобождает горизонталь.
            PopupMenuButton<_MenuAction>(
              tooltip: 'Действия',
              icon: const Icon(Icons.more_vert),
              onSelected: (a) {
                switch (a) {
                  case _MenuAction.edit:
                    onEdit();
                    break;
                  case _MenuAction.delete:
                    onDelete();
                    break;
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: _MenuAction.edit,
                  child: ListTile(
                    leading: Icon(Icons.edit_outlined),
                    title: Text('Изменить'),
                    dense: true,
                  ),
                ),
                PopupMenuItem(
                  value: _MenuAction.delete,
                  child: ListTile(
                    leading: Icon(Icons.delete_outline,
                        color: AppColors.danger),
                    title: Text('Удалить',
                        style: TextStyle(color: AppColors.danger)),
                    dense: true,
                  ),
                ),
              ],
            ),
          ]);

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                leading,
                const SizedBox(height: 8),
                Row(children: [toggle, const Spacer()]),
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight, child: actions),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: leading),
              const SizedBox(width: 12),
              toggle,
              const SizedBox(width: 12),
              actions,
            ],
          );
        }),
      ),
    );
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Text(text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      );
}

// ── Редактор блюда ───────────────────────────────────────────────────────
class _MenuItemEditorSheet extends ConsumerStatefulWidget {
  const _MenuItemEditorSheet({this.item, required this.categories});
  final MenuItem? item;
  final List<MenuCategory> categories;

  @override
  ConsumerState<_MenuItemEditorSheet> createState() =>
      _MenuItemEditorSheetState();
}

class _MenuItemEditorSheetState extends ConsumerState<_MenuItemEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _descr;
  late final TextEditingController _price;
  late final TextEditingController _emoji;
  String _category = 'food';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _name = TextEditingController(text: it?.nameRu ?? '');
    _descr = TextEditingController(text: it?.descriptionRu ?? '');
    _price =
        TextEditingController(text: it == null ? '' : it.price.toStringAsFixed(2));
    _emoji = TextEditingController(text: it?.emoji ?? '🍽️');
    _category = it?.category ??
        (widget.categories.isNotEmpty ? widget.categories.first.key : 'food');
  }

  @override
  void dispose() {
    _name.dispose();
    _descr.dispose();
    _price.dispose();
    _emoji.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Введите название')));
      return;
    }
    final price = double.tryParse(_price.text.replaceAll(',', '.')) ?? -1;
    if (price < 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Некорректная цена')));
      return;
    }
    setState(() => _saving = true);
    try {
      final api = ref.read(menuApiProvider);
      if (widget.item == null) {
        await api.create(
          nameRu: _name.text.trim(),
          category: _category,
          price: price,
          descriptionRu: _descr.text.trim().isEmpty ? null : _descr.text.trim(),
          emoji: _emoji.text.trim().isEmpty ? '🍽️' : _emoji.text.trim(),
        );
      } else {
        await api.update(
          widget.item!.id,
          nameRu: _name.text.trim(),
          category: _category,
          price: price,
          descriptionRu: _descr.text.trim().isEmpty ? null : _descr.text.trim(),
          emoji: _emoji.text.trim().isEmpty ? '🍽️' : _emoji.text.trim(),
          sortOrder: widget.item!.sortOrder,
          // PUT /menu/{id} перезаписывает все поля целиком, поэтому
          // сохраняем существующий composition, чтобы не потерять состав
          // при простом редактировании названия/цены.
          composition: widget.item!.composition,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
            child: Row(children: [
              Expanded(
                child: Text(widget.item == null ? 'Новое блюдо' : 'Редактирование',
                    style: AppTextStyles.h2),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ]),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              children: [
                Row(children: [
                  SizedBox(
                    width: 80,
                    child: TextField(
                        controller: _emoji,
                        textAlign: TextAlign.center,
                        decoration: const InputDecoration(labelText: 'Emoji')),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                        controller: _name,
                        decoration:
                            const InputDecoration(labelText: 'Название')),
                  ),
                ]),
                const SizedBox(height: 12),
                TextField(
                    controller: _descr,
                    decoration: const InputDecoration(labelText: 'Описание'),
                    maxLines: 2),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _category,
                      decoration: const InputDecoration(labelText: 'Категория'),
                      isDense: true,
                      items: widget.categories
                          .map((c) => DropdownMenuItem(
                              value: c.key,
                              child: Text('${c.emoji} ${c.name}')))
                          .toList(),
                      onChanged: (v) => setState(() => _category = v ?? _category),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _price,
                      decoration: const InputDecoration(labelText: 'Цена'),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                    ),
                  ),
                ]),
                if (widget.item != null) ...[
                  const SizedBox(height: 20),
                  _PhotoUploader(itemId: widget.item!.id),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Сохранить'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoUploader extends ConsumerStatefulWidget {
  const _PhotoUploader({required this.itemId});
  final int itemId;

  @override
  ConsumerState<_PhotoUploader> createState() => _PhotoUploaderState();
}

class _PhotoUploaderState extends ConsumerState<_PhotoUploader> {
  String? _currentUrl;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    final items = ref.read(menuItemsProvider).valueOrNull ?? const [];
    final it = items.where((x) => x.id == widget.itemId).firstOrNull;
    _currentUrl = it?.imageUrl;
  }

  @override
  Widget build(BuildContext context) {
    final base = ref
        .read(apiConfigProvider)
        .baseUrl
        .replaceAll(RegExp(r'/api/?$'), '');
    final full = _currentUrl == null ? null : '$base$_currentUrl';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          if (full != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.network(full,
                  width: 80, height: 80, fit: BoxFit.cover),
            )
          else
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(Icons.image_outlined, size: 32),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Фото блюда', style: AppTextStyles.h3),
                Text(
                  _currentUrl == null
                      ? 'Не загружено'
                      : 'Загружено',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: _uploading ? null : _upload,
            icon: _uploading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.upload, size: 18),
            label: const Text('Выбрать'),
          ),
        ],
      ),
    );
  }

  Future<void> _upload() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
      withData: false,
    );
    if (picked == null || picked.files.single.path == null) return;
    setState(() => _uploading = true);
    try {
      final url = await ref
          .read(menuApiProvider)
          .uploadImage(widget.itemId, picked.files.single.path!);
      setState(() => _currentUrl = url);
      ref.invalidate(menuItemsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Фото загружено')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Ошибка загрузки: $e')));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }
}

// ── Вкладка «Категории» ──────────────────────────────────────────────────
class _CategoriesTab extends ConsumerWidget {
  const _CategoriesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(menuCategoriesProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            FilledButton.icon(
              onPressed: () async {
                final saved = await showAdaptiveSheet<bool>(
                  context,
                  builder: (_) => const _CategoryEditorSheet(),
                );
                if (saved == true) ref.invalidate(menuCategoriesProvider);
              },
              icon: const Icon(Icons.add),
              label: const Text('Категория'),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: () async {
                try {
                  final n =
                      await ref.read(categoriesApiProvider).seedDefaults();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Создано стандартных: $n')));
                  ref.invalidate(menuCategoriesProvider);
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
                }
              },
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('Стандартные'),
            ),
          ]),
        ),
        Expanded(
          child: cats.when(
            skipLoadingOnReload: true,
          loading: () => const ListSkeleton(count: 4),
            error: (err, _) => Center(child: Text('$err')),
            data: (list) {
              if (list.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Нет категорий',
                        style: AppTextStyles.bodyMuted),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final c = list[i];
                  return Card(
                    child: ListTile(
                      leading:
                          Text(c.emoji, style: const TextStyle(fontSize: 22)),
                      title: Text(c.name),
                      subtitle: Text('key: ${c.key} · sort: ${c.sortOrder}',
                          style: AppTextStyles.caption),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Изменить',
                          onPressed: () async {
                            final saved = await showAdaptiveSheet<bool>(
                              context,
                              builder: (_) => _CategoryEditorSheet(edit: c),
                            );
                            if (saved == true) {
                              ref.invalidate(menuCategoriesProvider);
                            }
                          },
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Удалить',
                          onPressed: () async {
                            final ok = await showConfirmDialog(context,
                                title: 'Удалить категорию?',
                                message:
                                    'Категория «${c.name}» будет деактивирована.',
                                destructive: true);
                            if (!ok) return;
                            try {
                              await ref
                                  .read(categoriesApiProvider)
                                  .delete(c.id);
                              if (!context.mounted) return;
                              ref.invalidate(menuCategoriesProvider);
                            } catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Ошибка: $e')));
                            }
                          },
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ]),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CategoryEditorSheet extends ConsumerStatefulWidget {
  const _CategoryEditorSheet({this.edit});
  final MenuCategory? edit;

  @override
  ConsumerState<_CategoryEditorSheet> createState() =>
      _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends ConsumerState<_CategoryEditorSheet> {
  late final TextEditingController _key;
  late final TextEditingController _name;
  late final TextEditingController _emoji;
  late final TextEditingController _sort;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _key = TextEditingController(text: widget.edit?.key ?? '');
    _name = TextEditingController(text: widget.edit?.name ?? '');
    _emoji = TextEditingController(text: widget.edit?.emoji ?? '🍽️');
    _sort = TextEditingController(text: '${widget.edit?.sortOrder ?? 0}');
  }

  @override
  void dispose() {
    _key.dispose();
    _name.dispose();
    _emoji.dispose();
    _sort.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final api = ref.read(categoriesApiProvider);
      final sort = int.tryParse(_sort.text.trim()) ?? 0;
      if (widget.edit == null) {
        if (_key.text.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Введите ключ категории')));
          setState(() => _saving = false);
          return;
        }
        await api.create(
            key: _key.text.trim(),
            name: _name.text.trim(),
            emoji: _emoji.text.trim().isEmpty ? '🍽️' : _emoji.text.trim(),
            sortOrder: sort);
      } else {
        await api.update(widget.edit!.id,
            name: _name.text.trim(),
            emoji: _emoji.text.trim(),
            sortOrder: sort);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
              child: Text(
                  widget.edit == null
                      ? 'Новая категория'
                      : 'Редактирование: ${widget.edit!.key}',
                  style: AppTextStyles.h2),
            ),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
            ),
          ]),
          const SizedBox(height: 8),
          if (widget.edit == null)
            TextField(
                controller: _key,
                decoration:
                    const InputDecoration(labelText: 'Ключ (food/drinks/…)')),
          if (widget.edit == null) const SizedBox(height: 12),
          TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Название')),
          const SizedBox(height: 12),
          Row(children: [
            SizedBox(
              width: 100,
              child: TextField(
                  controller: _emoji,
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(labelText: 'Emoji')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _sort,
                decoration: const InputDecoration(labelText: 'Сортировка'),
                keyboardType: TextInputType.number,
              ),
            ),
          ]),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Сохранить'),
          ),
        ]),
      ),
    );
  }
}

// ── Редактор рецепта ─────────────────────────────────────────────────────
class _RecipeEditorSheet extends ConsumerStatefulWidget {
  const _RecipeEditorSheet({required this.item});
  final MenuItem item;

  @override
  ConsumerState<_RecipeEditorSheet> createState() => _RecipeEditorSheetState();
}

class _RecipeIngredientDraft {
  _RecipeIngredientDraft({
    this.stockItemId,
    this.stockName = '',
    this.quantity = 0,
    this.unit = 'г',
  });

  int? stockItemId;
  String stockName;
  double quantity;
  String unit;
}

class _RecipeEditorSheetState extends ConsumerState<_RecipeEditorSheet> {
  final _markupCtl = TextEditingController(text: '30');
  List<_RecipeIngredientDraft> _ings = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _markupCtl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await ref.read(calcApiProvider).getRecipe(widget.item.id);
      if (!mounted) return;
      setState(() {
        if (r != null) {
          _markupCtl.text = r.markupPct.toStringAsFixed(0);
          _ings = r.ingredients
              .map((e) => _RecipeIngredientDraft(
                    stockItemId: e.stockItemId,
                    stockName: e.name,
                    quantity: e.quantity,
                    unit: e.unit,
                  ))
              .toList();
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка загрузки рецепта: $e')));
    }
  }

  Future<void> _save() async {
    final markup = double.tryParse(_markupCtl.text.replaceAll(',', '.')) ?? 30;
    final ings = _ings
        .where((e) => e.stockItemId != null && e.quantity > 0)
        .map((e) => {
              'stock_item_id': e.stockItemId,
              'quantity': e.quantity,
              'unit': e.unit,
            })
        .toList();
    setState(() => _saving = true);
    try {
      await ref.read(calcApiProvider).saveRecipe(widget.item.id,
          markupPct: markup, ingredients: ings);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addIngredient() async {
    final stockAsync = ref.read(stockItemsProvider);
    final list = stockAsync.valueOrNull;
    if (list == null || list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Сначала добавьте продукты на склад')));
      return;
    }
    final picked = await showDialog<StockItem>(
      context: context,
      builder: (_) => _PickStockItemDialog(items: list),
    );
    if (picked != null) {
      setState(() {
        _ings.add(_RecipeIngredientDraft(
          stockItemId: picked.id,
          stockName: picked.name,
          quantity: 0,
          unit: picked.unit,
        ));
      });
    }
  }

  double get _totalCost {
    final stockAsync = ref.read(stockItemsProvider);
    final stock = {
      for (final s in (stockAsync.valueOrNull ?? const <StockItem>[])) s.id: s
    };
    double total = 0;
    for (final i in _ings) {
      if (i.stockItemId == null) continue;
      final s = stock[i.stockItemId!];
      if (s == null) continue;
      total += _calcCost(
          quantity: i.quantity,
          recipeUnit: i.unit,
          stockUnit: s.unit,
          pricePerUnit: s.pricePerKg);
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    // Убедимся, что склад загружен — нужен и для добавления, и для себестоимости.
    ref.watch(stockItemsProvider);
    final cost = _totalCost;
    final markup =
        double.tryParse(_markupCtl.text.replaceAll(',', '.')) ?? 30;
    final suggestedPrice = cost * (1 + markup / 100);

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
            child: Row(children: [
              Expanded(
                child: Text('Рецепт: ${widget.item.nameRu}',
                    style: AppTextStyles.h2,
                    overflow: TextOverflow.ellipsis),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ]),
          ),
          Flexible(
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()))
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Row(children: [
                        SizedBox(
                          width: 160,
                          child: TextField(
                            controller: _markupCtl,
                            decoration: const InputDecoration(
                                labelText: 'Наценка, %'),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9.,]')),
                            ],
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color:
                                      AppColors.primary.withValues(alpha: 0.2)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Себестоимость: ${formatMoney(cost)}',
                                    style: AppTextStyles.body),
                                Text(
                                    'Рекомендуемая цена: ${formatMoney(suggestedPrice)}',
                                    style: AppTextStyles.body.copyWith(
                                        fontWeight: FontWeight.w600)),
                                Text(
                                    'Текущая цена меню: ${formatMoney(widget.item.price)}',
                                    style: AppTextStyles.caption),
                              ],
                            ),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 16),
                      Row(children: [
                        const Text('Ингредиенты', style: AppTextStyles.h3),
                        const Spacer(),
                        OutlinedButton.icon(
                          onPressed: _addIngredient,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Добавить'),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      ..._ings.asMap().entries.map((e) =>
                          _buildIngredientRow(e.key, e.value)),
                      if (_ings.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Text('Нет ингредиентов',
                              style: AppTextStyles.bodyMuted),
                        ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Сохранить рецепт'),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildIngredientRow(int index, _RecipeIngredientDraft ing) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Expanded(
          flex: 3,
          child: Text(ing.stockName, overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 90,
          child: TextFormField(
            initialValue: ing.quantity == 0
                ? ''
                : ing.quantity.toString().replaceAll(RegExp(r'\.0$'), ''),
            decoration: const InputDecoration(labelText: 'Кол-во'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            onChanged: (v) {
              ing.quantity = double.tryParse(v.replaceAll(',', '.')) ?? 0;
              setState(() {});
            },
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 80,
          child: DropdownButtonFormField<String>(
            value: ing.unit,
            decoration: const InputDecoration(labelText: 'Ед.'),
            isDense: true,
            items: const [
              DropdownMenuItem(value: 'г', child: Text('г')),
              DropdownMenuItem(value: 'кг', child: Text('кг')),
              DropdownMenuItem(value: 'мл', child: Text('мл')),
              DropdownMenuItem(value: 'л', child: Text('л')),
              DropdownMenuItem(value: 'шт', child: Text('шт')),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() => ing.unit = v);
              }
            },
          ),
        ),
        IconButton(
          tooltip: 'Убрать',
          onPressed: () => setState(() => _ings.removeAt(index)),
          icon: const Icon(Icons.close),
        ),
      ]),
    );
  }
}

double _calcCost({
  required double quantity,
  required String recipeUnit,
  required String stockUnit,
  required double pricePerUnit,
}) {
  const grams = {'г', 'g'};
  const kgs = {'кг', 'kg'};
  const ml = {'мл', 'ml'};
  const l = {'л', 'l'};
  const pcs = {'шт', 'pc', 'pcs'};

  final r = recipeUnit.trim().toLowerCase();
  final s = stockUnit.trim().toLowerCase();

  if (pcs.contains(s)) return quantity * pricePerUnit;
  if (kgs.contains(s)) {
    if (grams.contains(r)) return (quantity / 1000) * pricePerUnit;
    if (kgs.contains(r)) return quantity * pricePerUnit;
  }
  if (grams.contains(s)) {
    if (grams.contains(r)) return quantity * pricePerUnit;
    if (kgs.contains(r)) return quantity * 1000 * pricePerUnit;
  }
  if (l.contains(s)) {
    if (ml.contains(r)) return (quantity / 1000) * pricePerUnit;
    if (l.contains(r)) return quantity * pricePerUnit;
  }
  if (ml.contains(s)) {
    if (ml.contains(r)) return quantity * pricePerUnit;
    if (l.contains(r)) return quantity * 1000 * pricePerUnit;
  }
  return quantity * pricePerUnit;
}

class _PickStockItemDialog extends StatefulWidget {
  const _PickStockItemDialog({required this.items});
  final List<StockItem> items;

  @override
  State<_PickStockItemDialog> createState() => _PickStockItemDialogState();
}

class _PickStockItemDialogState extends State<_PickStockItemDialog> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final filtered = _q.isEmpty
        ? widget.items
        : widget.items
            .where((e) => e.name.toLowerCase().contains(_q.toLowerCase()))
            .toList();
    return Dialog(
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 480, maxHeight: 560),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SearchField(
              hint: 'Поиск продукта…',
              autofocus: true,
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: filtered.length,
              itemBuilder: (_, i) {
                final it = filtered[i];
                return ListTile(
                  title: Text(it.name),
                  subtitle: Text(
                      '${it.quantity.toStringAsFixed(2)} ${it.unit} · ${formatMoney(it.pricePerKg)} / ${it.unit}'),
                  onTap: () => Navigator.of(context).pop(it),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}
