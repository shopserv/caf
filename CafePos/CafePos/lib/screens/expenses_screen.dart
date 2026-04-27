import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/ru.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/virtual_keyboard.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  List<ExpenseInfo> _items = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _items = await context.read<AppState>().api.getExpenses();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final total = _items.fold<double>(0, (a, b) => a + b.amount);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(L.navExpenses,
                  style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 22,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('Итого: ${total.toStringAsFixed(2)} m',
                  style: const TextStyle(
                      color: AppColors.red, fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              if (context.read<AppState>().hasPermission('expenses_create'))
                ElevatedButton.icon(
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Добавить'),
                  onPressed: _add,
                ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: _load,
                icon: Icon(Icons.refresh, color: AppColors.text),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_loading) const LinearProgressIndicator(color: AppColors.gold),
          Expanded(
            child: _items.isEmpty
                ? Center(
                    child: Text('Нет расходов',
                        style: TextStyle(color: AppColors.textMuted)))
                : ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final e = _items[i];
                      return Panel(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        child: Row(
                          children: [
                            const Icon(Icons.money_off,
                                color: AppColors.red, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(e.title ?? e.category,
                                      style: TextStyle(
                                          color: AppColors.text, fontSize: 14)),
                                  Text(
                                    [
                                      e.category,
                                      if (e.createdAt != null)
                                        DateFormat('dd.MM.yyyy HH:mm')
                                            .format(e.createdAt!.toLocal()),
                                      if (e.isDebt) 'В долг',
                                    ].join(' · '),
                                    style: TextStyle(
                                        color: AppColors.textMuted,
                                        fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            Text('${e.amount.toStringAsFixed(2)} m',
                                style: const TextStyle(
                                    color: AppColors.red,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15)),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _add() async {
    final category = TextEditingController(text: 'Прочее');
    final title = TextEditingController();
    final amount = TextEditingController();
    final comment = TextEditingController();

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title:
            const Text('Новый расход', style: TextStyle(color: AppColors.gold)),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VirtualKeyboardField(controller: category, hint: 'Категория'),
              const SizedBox(height: 8),
              VirtualKeyboardField(controller: title, hint: 'Название'),
              const SizedBox(height: 8),
              VirtualKeyboardField(
                  controller: amount, hint: 'Сумма', numeric: true),
              const SizedBox(height: 8),
              VirtualKeyboardField(controller: comment, hint: 'Комментарий'),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(L.cancel)),
          ElevatedButton(
            onPressed: () async {
              try {
                await context.read<AppState>().api.createExpense({
                  'category': category.text.trim(),
                  'title': title.text.trim(),
                  'amount': double.tryParse(amount.text) ?? 0,
                  'comment': comment.text.trim(),
                });
                if (ctx.mounted) Navigator.pop(ctx);
                await _load();
              } on ApiException catch (e) {
                if (ctx.mounted) showToast(ctx, e.message, error: true);
              }
            },
            child: const Text(L.save),
          ),
        ],
      ),
    );
  }
}
