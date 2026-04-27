import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/receipts_api.dart';
import '../../core/models/models.dart';
import '../../core/theme.dart';
import 'receipt_view_dialog.dart';
import '../../core/layout.dart';

/// Журнал чеков за выбранный день с поиском и открытием любого чека.
class ReceiptsListDialog extends ConsumerStatefulWidget {
  const ReceiptsListDialog({super.key});

  @override
  ConsumerState<ReceiptsListDialog> createState() =>
      _ReceiptsListDialogState();
}

class _ReceiptsListDialogState extends ConsumerState<ReceiptsListDialog> {
  DateTime _date = DateTime.now();
  String _search = '';
  Future<ReceiptsList>? _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final api = ref.read(receiptsApiProvider);
    _future = api.list(day: DateFormat('yyyy-MM-dd').format(_date));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 820, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Журнал чеков', style: AppTextStyles.h2),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(DateFormat('dd.MM.yyyy').format(_date)),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(2023),
                        lastDate: DateTime.now()
                            .add(const Duration(days: 1)),
                      );
                      if (picked != null) {
                        _date = picked;
                        _reload();
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: _reload,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Поиск по номеру / клиенту / официанту',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (v) =>
                          setState(() => _search = v.trim().toLowerCase()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(child: _body()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    return FutureBuilder<ReceiptsList>(
      future: _future,
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(child: Text('Ошибка: ${snap.error}'));
        }
        final list = snap.data!;
        final filtered = list.receipts.where((r) {
          if (_search.isEmpty) return true;
          return r.receiptNumber.toLowerCase().contains(_search) ||
              (r.clientName?.toLowerCase().contains(_search) ?? false) ||
              (r.waiterName?.toLowerCase().contains(_search) ?? false) ||
              r.orderId.toString().contains(_search);
        }).toList();
        if (filtered.isEmpty) {
          return const Center(child: Text('За этот день чеков нет'));
        }
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Всего чеков: ${list.count}',
                      style: AppTextStyles.bodyMuted),
                  Text(
                    'Сумма: ${formatMoney(list.totalSum)}'
                    '${list.totalDiscount > 0 ? "  •  скидки ${formatMoney(list.totalDiscount)}" : ""}',
                    style: AppTextStyles.h3,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Scrollbar(
                child: ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final r = filtered[i];
                    final t = r.createdAt != null
                        ? DateFormat('HH:mm').format(r.createdAt!.toLocal())
                        : '';
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            AppColors.primary.withValues(alpha: 0.1),
                        child: Text('#${r.orderId}',
                            style: const TextStyle(fontSize: 12)),
                      ),
                      title: Text(r.receiptNumber),
                      subtitle: Text(
                        '$t  •  ${r.waiterName ?? "—"}'
                        '${r.clientName != null && r.clientName!.isNotEmpty ? "  •  ${r.clientName}" : ""}',
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(formatMoney(r.total),
                              style: AppTextStyles.h3),
                          Text(_payLabel(r.paymentMethod),
                              style: AppTextStyles.caption),
                        ],
                      ),
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (_) =>
                              ReceiptViewDialog(receiptId: r.id),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  String _payLabel(String m) {
    switch (m) {
      case 'cash':
        return 'Наличные';
      case 'card':
        return 'Карта';
      case 'transfer':
        return 'Перевод';
      case 'debt':
        return 'В долг';
      case 'free':
        return 'Бесплатно';
      default:
        return m;
    }
  }
}
