import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/orders_api.dart';
import '../../core/models/models.dart';
import '../../core/theme.dart';

/// Диалог отмены одной позиции с выбором действия:
/// `return` (вернуть ингредиенты на склад) или `spoilage` (списать в порчу).
class CancelItemDialog extends ConsumerStatefulWidget {
  const CancelItemDialog({
    super.key,
    required this.orderId,
    required this.item,
  });

  final int orderId;
  final OrderItemDTO item;

  @override
  ConsumerState<CancelItemDialog> createState() => _CancelItemDialogState();
}

class _CancelItemDialogState extends ConsumerState<CancelItemDialog> {
  String _action = 'return';
  final _noteCtl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _noteCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Отменить: ${widget.item.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RadioListTile<String>(
            value: 'return',
            groupValue: _action,
            onChanged: (v) => setState(() => _action = v!),
            title: const Text('Вернуть на склад'),
            subtitle: const Text(
                'Ингредиенты по рецепту вернутся на остатки'),
          ),
          RadioListTile<String>(
            value: 'spoilage',
            groupValue: _action,
            onChanged: (v) => setState(() => _action = v!),
            title: const Text('Списать в порчу'),
            subtitle: const Text(
                'Ингредиенты уйдут со склада как списание'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _noteCtl,
            decoration: const InputDecoration(
              labelText: 'Комментарий (необязательно)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Отмена'),
        ),
        FilledButton.icon(
          icon: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.remove_circle_outline,
                  color: AppColors.danger),
          label: const Text('Отменить позицию'),
          onPressed: _saving ? null : _submit,
        ),
      ],
    );
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      await ref.read(ordersApiProvider).cancelItem(
            widget.orderId,
            widget.item.id,
            action: _action,
            note: _noteCtl.text.trim().isEmpty ? null : _noteCtl.text.trim(),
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
