import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/receipts_api.dart';
import '../../core/api/settings_api.dart';
import '../../core/models/models.dart';
import '../../core/pdf_export.dart';
import '../../core/theme.dart';
import '../../core/layout.dart';

/// Просмотр чека оплаченного заказа с возможностью повторной печати.
class ReceiptViewDialog extends ConsumerStatefulWidget {
  const ReceiptViewDialog({super.key, this.orderId, this.receiptId});

  final int? orderId;
  final int? receiptId;

  @override
  ConsumerState<ReceiptViewDialog> createState() => _ReceiptViewDialogState();
}

class _ReceiptViewDialogState extends ConsumerState<ReceiptViewDialog> {
  late final Future<Receipt?> _future;
  bool _printing = false;

  @override
  void initState() {
    super.initState();
    final api = ref.read(receiptsApiProvider);
    if (widget.receiptId != null) {
      _future = api.byId(widget.receiptId!);
    } else if (widget.orderId != null) {
      _future = api.byOrder(widget.orderId!);
    } else {
      _future = Future.value(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Receipt?>(
      future: _future,
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _Frame(
            child: SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        final receipt = snap.data;
        if (receipt == null) {
          return const _Frame(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Чек не найден'),
            ),
          );
        }
        return _Frame(child: _body(context, receipt));
      },
    );
  }

  Widget _body(BuildContext context, Receipt r) {
    final df = DateFormat('dd.MM.yyyy HH:mm');
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Чек ${r.receiptNumber}',
                    style: AppTextStyles.h2),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('Заказ №${r.orderId}', style: AppTextStyles.bodyMuted),
          if (r.createdAt != null)
            Text(df.format(r.createdAt!.toLocal()),
                style: AppTextStyles.caption),
          const SizedBox(height: 12),
          if (r.waiterName != null)
            _kv('Официант', r.waiterName!),
          if (r.clientName != null && r.clientName!.isNotEmpty)
            _kv('Клиент', r.clientName!),
          _kv('Оплата', _payLabel(r.paymentMethod)),
          const Divider(height: 20),
          Flexible(
            child: Scrollbar(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: r.items.length,
                separatorBuilder: (_, __) => const Divider(height: 6),
                itemBuilder: (_, i) {
                  final it = r.items[i];
                  return Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Text(it.name, style: AppTextStyles.body),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text('×${_qty(it.quantity)}',
                            textAlign: TextAlign.right,
                            style: AppTextStyles.body),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(formatMoney(it.subtotal),
                            textAlign: TextAlign.right,
                            style: AppTextStyles.body),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const Divider(height: 20),
          _total('Подытог', formatMoney(r.subtotal)),
          if (r.discount > 0)
            _total('Скидка', '− ${formatMoney(r.discount)}'),
          if (r.serviceFee > 0)
            _total('Сервисный сбор', '+ ${formatMoney(r.serviceFee)}'),
          const SizedBox(height: 4),
          _total('ИТОГО', formatMoney(r.total), big: true),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _printing ? null : () => Navigator.of(context).pop(),
                child: const Text('Закрыть'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('Сохранить PDF'),
                onPressed: _printing
                    ? null
                    : () => _doPrint(r, saveAsPdf: true),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                icon: _printing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print_outlined, size: 18),
                label: const Text('Печать'),
                onPressed: _printing ? null : () => _doPrint(r),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _doPrint(Receipt r, {bool saveAsPdf = false}) async {
    setState(() => _printing = true);
    bool success = false;
    try {
      final kv = await ref.read(receiptPrefsProvider.future);
      final prefs = ReceiptPrefs.fromKv(kv);
      await PdfExport.printReceipt(
        receipt: r,
        orgName: (kv['cafe_name']?.isNotEmpty ?? false)
            ? kv['cafe_name']!
            : 'CaféOS',
        prefs: prefs,
        saveAsPdf: saveAsPdf,
      );
      success = true;
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка печати: $e')));
    } finally {
      if (mounted) setState(() => _printing = false);
    }
    // После успешной печати закрываем окно автоматически — как в
    // современных POS. Для «Сохранить PDF» окно тоже закрываем,
    // чтобы пользователь сразу вернулся к работе.
    if (success && mounted) {
      Navigator.of(context).pop();
    }
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            SizedBox(width: 100, child: Text(k, style: AppTextStyles.bodyMuted)),
            Expanded(child: Text(v, style: AppTextStyles.body)),
          ],
        ),
      );

  Widget _total(String k, String v, {bool big = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: big ? AppTextStyles.h3 : AppTextStyles.body),
            Text(v, style: big ? AppTextStyles.h3 : AppTextStyles.body),
          ],
        ),
      );

  String _qty(double q) =>
      q.truncateToDouble() == q ? q.toStringAsFixed(0) : q.toStringAsFixed(2);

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

class _Frame extends StatelessWidget {
  const _Frame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 560, maxHeight: 720),
        child: child,
      ),
    );
  }
}
