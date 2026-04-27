import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/ru.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/virtual_keyboard.dart';

class MenuMgmtScreen extends StatefulWidget {
  const MenuMgmtScreen({super.key});
  @override
  State<MenuMgmtScreen> createState() => _MenuMgmtScreenState();
}

class _MenuMgmtScreenState extends State<MenuMgmtScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().refreshMenu();
      context.read<AppState>().refreshCategories();
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(L.navMenuMgmt,
                  style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 22,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              ElevatedButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Добавить блюдо'),
                onPressed: () => _edit(null),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: () => app.refreshMenu(),
                icon: Icon(Icons.refresh, color: AppColors.text),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: app.menu.isEmpty
                ? Center(
                    child: Text('Меню пусто',
                        style: TextStyle(color: AppColors.textMuted)))
                : ListView.separated(
                    itemCount: app.menu.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, i) => _row(app.menu[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _row(MenuItem item) {
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Text(item.emoji, style: const TextStyle(fontSize: 24)),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: Text(item.nameRu,
                style: TextStyle(color: AppColors.text, fontSize: 15)),
          ),
          Expanded(
            flex: 2,
            child: Text(item.category,
                style: TextStyle(color: AppColors.textDim, fontSize: 12)),
          ),
          SizedBox(
            width: 100,
            child: Text('${item.price.toStringAsFixed(2)} m',
                textAlign: TextAlign.right,
                style: const TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.w700,
                    fontSize: 14)),
          ),
          const SizedBox(width: 12),
          Switch(
            value: item.isAvailable,
            activeColor: AppColors.green,
            onChanged: (_) async {
              await context.read<AppState>().api.toggleMenuItem(item.id);
              await context.read<AppState>().refreshMenu();
            },
          ),
          IconButton(
            onPressed: () => _edit(item),
            icon: Icon(Icons.edit, color: AppColors.textDim, size: 20),
          ),
          IconButton(
            onPressed: () async {
              final ok = await _confirm(context, 'Удалить «${item.nameRu}»?');
              if (ok) {
                try {
                  await context.read<AppState>().api.deleteMenuItem(item.id);
                  await context.read<AppState>().refreshMenu();
                } on ApiException catch (e) {
                  if (mounted) showToast(context, e.message, error: true);
                }
              }
            },
            icon: const Icon(Icons.delete_outline, color: AppColors.red, size: 20),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(MenuItem? item) async {
    final name = TextEditingController(text: item?.nameRu ?? '');
    final price = TextEditingController(text: item?.price.toStringAsFixed(2) ?? '');
    final emoji = TextEditingController(text: item?.emoji ?? '🍽️');
    final description = TextEditingController(text: item?.descriptionRu ?? '');
    final app = context.read<AppState>();
    String category = item?.category ?? (app.categories.isNotEmpty ? app.categories.first.key : 'food');

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(item == null ? 'Новое блюдо' : 'Редактирование',
              style: const TextStyle(color: AppColors.gold)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                VirtualKeyboardField(
                    controller: name, hint: 'Название (русский)'),
                const SizedBox(height: 8),
                VirtualKeyboardField(
                    controller: price,
                    hint: 'Цена',
                    numeric: true),
                const SizedBox(height: 8),
                VirtualKeyboardField(controller: emoji, hint: 'Эмодзи'),
                const SizedBox(height: 8),
                VirtualKeyboardField(
                    controller: description, hint: 'Описание'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: category,
                  dropdownColor: AppColors.surface,
                  style: TextStyle(color: AppColors.text),
                  decoration: const InputDecoration(labelText: 'Категория'),
                  items: [
                    for (final c in app.categories)
                      DropdownMenuItem(value: c.key, child: Text(c.name)),
                  ],
                  onChanged: (v) =>
                      setModal(() => category = v ?? category),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(L.cancel),
            ),
            ElevatedButton(
              onPressed: () async {
                final data = {
                  'name_ru': name.text.trim(),
                  'price': double.tryParse(price.text) ?? 0,
                  'emoji': emoji.text.trim().isEmpty ? '🍽️' : emoji.text.trim(),
                  'description_ru': description.text.trim(),
                  'category': category,
                };
                try {
                  if (item == null) {
                    await app.api.createMenuItem(data);
                  } else {
                    await app.api.updateMenuItem(item.id, data);
                  }
                  await app.refreshMenu();
                  if (ctx.mounted) Navigator.pop(ctx);
                } on ApiException catch (e) {
                  if (ctx.mounted) showToast(ctx, e.message, error: true);
                }
              },
              child: const Text(L.save),
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> _confirm(BuildContext context, String message) async {
  return (await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Подтвердите',
              style: TextStyle(color: AppColors.gold)),
          content: Text(message, style: TextStyle(color: AppColors.text)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text(L.no)),
            ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
                child: const Text(L.yes)),
          ],
        ),
      )) ??
      false;
}
