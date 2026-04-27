import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/ru.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/virtual_keyboard.dart';

class StockScreen extends StatefulWidget {
  const StockScreen({super.key});
  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  List<StockItemInfo> _items = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _items = await context.read<AppState>().api.getStock();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(L.navStock,
                  style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 22,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              ElevatedButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Добавить'),
                onPressed: _add,
              ),
              const SizedBox(width: 6),
              IconButton(
                  onPressed: _load,
                  icon: Icon(Icons.refresh, color: AppColors.text)),
            ],
          ),
          const SizedBox(height: 10),
          if (_loading) const LinearProgressIndicator(color: AppColors.gold),
          Expanded(
            child: _items.isEmpty
                ? Center(
                    child: Text('Склад пуст',
                        style: TextStyle(color: AppColors.textMuted)))
                : ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final it = _items[i];
                      final low = it.minQuantity != null &&
                          it.quantity <= it.minQuantity!;
                      return Panel(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        child: Row(
                          children: [
                            Icon(Icons.inventory_2_outlined,
                                color: low ? AppColors.red : AppColors.gold),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Text(it.name,
                                    style: TextStyle(
                                        color: AppColors.text, fontSize: 15))),
                            SizedBox(
                              width: 120,
                              child: Text(
                                '${it.quantity.toStringAsFixed(2)} ${it.unit}',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                    color: low ? AppColors.red : AppColors.text,
                                    fontSize: 14),
                              ),
                            ),
                            SizedBox(
                              width: 120,
                              child: Text(
                                '${it.pricePerKg.toStringAsFixed(2)} m/${it.unit}',
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                    color: AppColors.gold, fontSize: 14),
                              ),
                            ),
                            IconButton(
                              onPressed: () => _delete(it),
                              icon: const Icon(Icons.delete_outline,
                                  color: AppColors.red, size: 20),
                            ),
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
    final name = TextEditingController();
    final unit = TextEditingController(text: 'кг');
    final qty = TextEditingController();
    final price = TextEditingController();
    final minQ = TextEditingController();

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Новая позиция',
            style: TextStyle(color: AppColors.gold)),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VirtualKeyboardField(controller: name, hint: 'Название'),
              const SizedBox(height: 8),
              VirtualKeyboardField(
                  controller: unit, hint: 'Ед. измерения (кг/л/шт)'),
              const SizedBox(height: 8),
              VirtualKeyboardField(
                  controller: qty, hint: 'Количество', numeric: true),
              const SizedBox(height: 8),
              VirtualKeyboardField(
                  controller: price, hint: 'Цена за единицу', numeric: true),
              const SizedBox(height: 8),
              VirtualKeyboardField(
                  controller: minQ, hint: 'Мин. остаток', numeric: true),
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
                await context.read<AppState>().api.createStockItem({
                  'name': name.text.trim(),
                  'unit': unit.text.trim(),
                  'quantity': double.tryParse(qty.text) ?? 0,
                  'price_per_kg': double.tryParse(price.text) ?? 0,
                  'min_quantity': double.tryParse(minQ.text),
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

  Future<void> _delete(StockItemInfo it) async {
    try {
      await context.read<AppState>().api.deleteStockItem(it.id);
      await _load();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }
}
