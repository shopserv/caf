import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/orders_api.dart';
import '../../core/api/receipts_api.dart';
import '../../core/api/settings_api.dart';
import '../../core/models/models.dart';
import '../../core/pdf_export.dart';
import '../../core/providers/dashboard_providers.dart';
import '../../core/providers/orders_providers.dart';
import '../../core/providers/shift_providers.dart';
import '../../core/theme.dart';
import '../orders/receipt_view_dialog.dart';
import '../../core/layout.dart';

/// Полноценный диалог закрытия заказа:
/// — показывает состав, подытог, скидку, итого;
/// — выбор способа оплаты;
/// — для наличных/карты/перевода — поле «Получено от клиента» и расчёт сдачи;
/// — для долга — имя/телефон клиента;
/// — после успешной оплаты открывает чек и обновляет активные заказы/дашборд.
class PayDialog extends ConsumerStatefulWidget {
  const PayDialog({super.key, required this.order});

  final OrderDTO order;

  @override
  ConsumerState<PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends ConsumerState<PayDialog> {
  PaymentMethod _method = PaymentMethod.cash;
  final _received = TextEditingController();
  final _debtName = TextEditingController();
  final _debtPhone = TextEditingController();
  final _discountCtrl = TextEditingController();
  bool _busy = false;
  // Режим ручной скидки: null — не включена; 'amount' — в m; 'percent' — в %.
  String? _discountMode;

  /// Эффективная скидка в m, посчитанная из поля ввода.
  /// Возвращает 0, если ручная скидка не включена или введено некорректно.
  double get _manualDiscount {
    if (_discountMode == null) return 0;
    final raw = double.tryParse(_discountCtrl.text.trim().replaceAll(',', '.'));
    if (raw == null || raw <= 0) return 0;
    if (_discountMode == 'percent') {
      final p = raw.clamp(0, 100);
      return (widget.order.totalAmount * p / 100.0);
    }
    // amount, ограничиваем суммой заказа
    return raw > widget.order.totalAmount
        ? widget.order.totalAmount
        : raw;
  }

  double get _effectiveDiscount {
    // Если пользователь включил ручную скидку — она побеждает промо-скидку.
    return _discountMode != null
        ? _manualDiscount
        : widget.order.discountAmount;
  }

  double get _total => widget.order.totalAmount - _effectiveDiscount;

  double get _totalCeil => _total.ceilToDouble();

  double get _effective {
    switch (_method) {
      case PaymentMethod.cash:
      case PaymentMethod.card:
      case PaymentMethod.transfer:
        return _totalCeil;
      case PaymentMethod.debt:
      case PaymentMethod.free:
      case PaymentMethod.split:
        return _totalCeil;
    }
  }

  @override
  void dispose() {
    _received.dispose();
    _debtName.dispose();
    _debtPhone.dispose();
    _discountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final order = widget.order;
    final items = order.items.where((e) => !e.isCancelled).toList();
    final subtotal = items.fold<double>(0, (a, i) => a + i.subtotal);
    final discount = _effectiveDiscount;

    final receivedVal = double.tryParse(_received.text.trim()) ?? 0;
    final change = math.max(0.0, receivedVal - _effective);
    final notEnough = _needsReceived && receivedVal + 0.01 < _effective;

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 560, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Заказ #${order.orderNumber}'
                      '${order.table != null ? '  ·  ${order.table!.displayLabel}' : order.type == OrderType.takeaway ? '  ·  Навынос' : ''}',
                      style: AppTextStyles.h2,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Прокручиваемая область внутри диалога. Без неё блок
              // «Скидка» (особенно вместе с «Получено от клиента») не
              // помещался в высоту 720, и Flutter рисовал полосатую
              // жёлтую полоску overflow. Flexible (а не Expanded), чтобы
              // диалог не растягивался при коротком составе.
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
              Container(
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cs.outlineVariant),
                ),
                constraints: const BoxConstraints(maxHeight: 260),
                child: Scrollbar(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    children: [
                      Text('СОСТАВ ЗАКАЗА',
                          style: AppTextStyles.captionOf(context)
                              .copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      for (final it in items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '×${_qty(it.quantity)}  ${it.name}',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              Text(
                                formatMoney(it.subtotal),
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      const Divider(height: 18),
                      _row('Подытог:', formatMoney(subtotal)),
                      if (discount > 0)
                        _row('Скидка:', '-${formatMoney(discount)}',
                            color: AppColors.success),
                      const Divider(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('ИТОГО К ОПЛАТЕ:',
                              style: TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700)),
                          Text(
                            formatMoney(_totalCeil),
                            style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: cs.primary),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('СПОСОБ ОПЛАТЫ',
                  style: AppTextStyles.captionOf(context)
                      .copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (m, label, icon) in const [
                    (PaymentMethod.cash, 'Наличные', Icons.payments_outlined),
                    (PaymentMethod.card, 'Карта', Icons.credit_card_outlined),
                    (PaymentMethod.transfer, 'Перевод',
                        Icons.mobile_friendly_outlined),
                    (PaymentMethod.debt, 'В долг',
                        Icons.assignment_late_outlined),
                    (PaymentMethod.free, 'Бесплатно',
                        Icons.card_giftcard_outlined),
                  ])
                    _MethodChip(
                      icon: icon,
                      label: label,
                      selected: _method == m,
                      onTap: _busy
                          ? null
                          : () => setState(() {
                                _method = m;
                                if (!_needsReceived) _received.clear();
                              }),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _buildDiscountBlock(),
              const SizedBox(height: 12),
              if (_method == PaymentMethod.debt) _buildDebtBlock() else
              if (_needsReceived) _buildCashBlock(change, notEnough),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => Navigator.of(context).pop(),
                      child: const Text('Отмена'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _busy || notEnough ? null : _confirm,
                      icon: _busy
                          ? const SizedBox(
                              width: 16, height: 16,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.check),
                      label: Text(
                          _busy ? 'Оплата…' : 'Оплатить ${formatMoney(_effective)}'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool get _needsReceived =>
      _method == PaymentMethod.cash ||
      _method == PaymentMethod.card ||
      _method == PaymentMethod.transfer;

  Widget _buildCashBlock(double change, bool notEnough) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('ПОЛУЧЕНО ОТ КЛИЕНТА',
            style: AppTextStyles.captionOf(context)
                .copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        TextField(
          controller: _received,
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true, signed: false),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
          ],
          textInputAction: TextInputAction.done,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: '0',
            prefixIcon: const Icon(Icons.attach_money),
            suffix: Text(currencySymbol),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => !notEnough ? _confirm() : null,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(notEnough ? '⚠ Недостаточно' : 'Сдача',
                style: TextStyle(
                    fontSize: 13,
                    color: notEnough
                        ? AppColors.danger
                        : Theme.of(context).colorScheme.onSurfaceVariant)),
            Text(
              notEnough
                  ? '—'
                  : formatMoney(change),
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: notEnough
                      ? AppColors.danger
                      : Theme.of(context).colorScheme.primary),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          children: [
            for (final q in _quickAmounts)
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => setState(
                        () => _received.text = q.toStringAsFixed(0)),
                child: Text('${q.toStringAsFixed(0)} $currencySymbol'),
              ),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => setState(
                      () => _received.text = _totalCeil.toStringAsFixed(0)),
              child: const Text('Без сдачи'),
            ),
          ],
        ),
      ],
    );
  }

  List<double> get _quickAmounts {
    final total = _totalCeil;
    final ceil5 = ((total / 5).ceil() * 5).toDouble();
    final ceil10 = ((total / 10).ceil() * 10).toDouble();
    final ceil50 = ((total / 50).ceil() * 50).toDouble();
    final ceil100 = ((total / 100).ceil() * 100).toDouble();
    final set = <double>{};
    for (final v in [ceil5, ceil10, ceil50, ceil100]) {
      if (v >= total && v > 0) set.add(v);
    }
    final sorted = set.toList()..sort();
    return sorted.take(3).toList();
  }

  Widget _buildDiscountBlock() {
    final cs = Theme.of(context).colorScheme;
    if (_discountMode == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: _busy ? null : _openDiscount,
          icon: const Icon(Icons.percent_outlined, size: 18),
          label: const Text('Скидка'),
        ),
      );
    }
    final symbol = currencySymbol.isNotEmpty ? currencySymbol : 'm';
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('СКИДКА',
                  style: AppTextStyles.captionOf(context)
                      .copyWith(fontWeight: FontWeight.w700)),
              const Spacer(),
              if (_manualDiscount > 0)
                Text(
                  '−${formatMoney(_manualDiscount)}',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.success),
                ),
              IconButton(
                tooltip: 'Убрать скидку',
                onPressed: _busy ? null : _closeDiscount,
                icon: const Icon(Icons.close, size: 18),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                    minWidth: 28, minHeight: 28),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // m / % переключатель — компактный, без лишних отступов.
              SegmentedButton<String>(
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 10)),
                ),
                segments: <ButtonSegment<String>>[
                  ButtonSegment(value: 'amount', label: Text(symbol)),
                  const ButtonSegment(value: 'percent', label: Text('%')),
                ],
                selected: <String>{_discountMode ?? 'amount'},
                onSelectionChanged: _busy
                    ? null
                    : (s) => setState(() {
                          _discountMode = s.first;
                        }),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _discountCtrl,
                  enabled: !_busy,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true, signed: false),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'^\d+[\.,]?\d{0,2}')),
                  ],
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    hintText:
                        _discountMode == 'percent' ? '0..100' : '0',
                    suffixText:
                        _discountMode == 'percent' ? '%' : symbol,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openDiscount() {
    setState(() {
      _discountMode = 'amount';
      _discountCtrl.clear();
    });
  }

  void _closeDiscount() {
    setState(() {
      _discountMode = null;
      _discountCtrl.clear();
    });
  }

  Widget _buildDebtBlock() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border:
            Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('⚠ Заказ будет записан как долг',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _debtName,
            decoration: const InputDecoration(
              labelText: 'Имя клиента *',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _debtPhone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Телефон',
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: color)),
          Text(value,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }

  String _qty(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  Future<void> _confirm() async {
    if (_method == PaymentMethod.debt && _debtName.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Укажите имя клиента для долга')));
      return;
    }
    setState(() => _busy = true);
    try {
      double? discAmount;
      double? discPercent;
      if (_discountMode != null) {
        final raw = double.tryParse(
            _discountCtrl.text.trim().replaceAll(',', '.'));
        if (raw != null && raw > 0) {
          if (_discountMode == 'percent') {
            discPercent = raw.clamp(0, 100).toDouble();
          } else {
            discAmount = raw;
          }
        }
      }
      await ref.read(ordersApiProvider).pay(
            id: widget.order.id,
            method: _method,
            clientName: _method == PaymentMethod.debt
                ? _debtName.text.trim()
                : null,
            clientPhone: _method == PaymentMethod.debt
                ? (_debtPhone.text.trim().isEmpty
                    ? null
                    : _debtPhone.text.trim())
                : null,
            discountAmount: discAmount,
            discountPercent: discPercent,
          );
      if (!mounted) return;
      // Захватываем rootNavigator/Messenger до pop(), чтобы потом
      // открыть чек или показать ошибку даже после закрытия
      // PayDialog (State<PayDialog> к тому моменту уже утилизируется).
      final rootNav = Navigator.of(context, rootNavigator: true);
      final messenger = ScaffoldMessenger.of(context);
      final orderId = widget.order.id;
      final showReceipt = _method != PaymentMethod.free;

      // Заранее (до pop()) читаем настройки печати, чтобы решить, как
      // показывать чек: молча распечатать (auto_print=on) или открыть
      // диалог-просмотр для ручной печати/сохранения PDF.
      Map<String, String> prefsKv = const {};
      bool autoPrint = false;
      if (showReceipt) {
        try {
          prefsKv = await ref.read(receiptPrefsProvider.future);
          final raw = (prefsKv['auto_print'] ?? '').toLowerCase();
          autoPrint = raw == '1' ||
              raw == 'true' ||
              raw == 'yes' ||
              raw == 'on';
        } catch (_) {
          // Если настройки не подгрузились — поведение по-умолчанию:
          // показать диалог чека, чтобы пользователь сам нажал «Печать».
          autoPrint = false;
        }
      }

      // Сначала закрываем диалог, затем отложенно инвалидируем
      // провайдеры: если инвалидировать до pop(), родительский экран
      // (Дашборд) начинает rebuild во время анимации закрытия, что
      // на Windows вызывало подвисания UI.
      Navigator.of(context).pop(true);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      ref.invalidate(activeOrdersProvider);
      ref.invalidate(allOrdersProvider);
      ref.invalidate(dashboardProvider);
      ref.invalidate(shiftStatusProvider);

      if (!showReceipt) return;

      if (autoPrint) {
        // «Печать без подтверждения»: тихо отправляем чек на принтер
        // (или в системный диалог печати, если printer_url не задан).
        // Никаких лишних диалогов — после оплаты закрылся PayDialog,
        // печать ушла в фон, дашборд уже обновился.
        try {
          final receipt =
              await ref.read(receiptsApiProvider).byOrder(orderId);
          if (receipt != null) {
            await PdfExport.printReceipt(
              receipt: receipt,
              orgName: (prefsKv['cafe_name']?.isNotEmpty ?? false)
                  ? prefsKv['cafe_name']!
                  : 'CaféOS',
              prefs: ReceiptPrefs.fromKv(prefsKv),
            );
          }
        } catch (e) {
          messenger.showSnackBar(
              SnackBar(content: Text('Ошибка печати чека: $e')));
        }
      } else {
        // Старый сценарий: показать просмотр чека с кнопками
        // «Печать» / «Сохранить PDF» / «Закрыть».
        await rootNav.push(
          DialogRoute<void>(
            context: rootNav.context,
            builder: (_) => ReceiptViewDialog(orderId: orderId),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка оплаты: $e')));
    }
  }
}

class _MethodChip extends StatelessWidget {
  const _MethodChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 118,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withValues(alpha: 0.10)
              : cs.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? cs.primary : cs.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 22, color: selected ? cs.primary : cs.onSurfaceVariant),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? cs.primary : cs.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}
