import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/orders_api.dart';
import '../../core/models/models.dart';
import '../../core/providers/tables_providers.dart';
import '../../core/theme.dart';
import '../../widgets/grouped_table_picker.dart';
import '../../core/layout.dart';

/// Диалог смены стола / переключения на «Навынос».
class ChangeTableDialog extends ConsumerStatefulWidget {
  const ChangeTableDialog({super.key, required this.order});

  final OrderDTO order;

  @override
  ConsumerState<ChangeTableDialog> createState() =>
      _ChangeTableDialogState();
}

class _ChangeTableDialogState extends ConsumerState<ChangeTableDialog> {
  OrderType _type = OrderType.dine;
  int? _tableId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _type = widget.order.type;
    _tableId = widget.order.table?.id;
  }

  @override
  Widget build(BuildContext context) {
    final tables = ref.watch(tablesProvider);
    return Dialog(
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 720, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Сменить стол — заказ №${widget.order.orderNumber}',
                  style: AppTextStyles.h2),
              const SizedBox(height: 16),
              SegmentedButton<OrderType>(
                segments: const [
                  ButtonSegment(
                      value: OrderType.dine,
                      label: Text('В зале'),
                      icon: Icon(Icons.table_restaurant)),
                  ButtonSegment(
                      value: OrderType.takeaway,
                      label: Text('Навынос'),
                      icon: Icon(Icons.shopping_bag_outlined)),
                ],
                selected: {_type},
                onSelectionChanged: (s) {
                  setState(() {
                    _type = s.first;
                    if (_type == OrderType.takeaway) _tableId = null;
                  });
                },
              ),
              const SizedBox(height: 16),
              if (_type == OrderType.dine)
                Flexible(
                  child: tables.when(
                    skipLoadingOnReload: true,
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Center(child: Text('Ошибка: $e')),
                    data: (all) => GroupedTablePicker(
                      tables: all,
                      currentTableId: widget.order.table?.id,
                      selectedTableId: _tableId,
                      onSelected: (id) => setState(() => _tableId = id),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Отмена'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child:
                                CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.check, size: 18),
                    label: const Text('Применить'),
                    onPressed: _saving ? null : _save,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_type == OrderType.dine && _tableId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Выберите стол')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(ordersApiProvider).changeTable(
            widget.order.id,
            tableId: _type == OrderType.dine ? _tableId : null,
            type: _type,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Ошибка: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
