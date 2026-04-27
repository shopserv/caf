import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/ru.dart';
import '../models/models.dart';
import '../services/receipt_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/virtual_keyboard.dart';

/// Экран закрытия (оплаты) активных заказов.
///
/// Логика и набор полей повторяют десктопный `pay_dialog.dart`, но
/// разметка адаптирована под сенсорный POS-терминал произвольного
/// размера (Windows POS 1024×768 / 1366×768 / 15"–22"):
/// - крупные «нажимаемые пальцем» кнопки 56–72 px,
/// - чипы способов оплаты в Wrap (переносятся при узком экране),
/// - суммы и поле «Получено» открывают цифровую клавиатуру,
/// - правая колонка прокручивается, чтобы блок скидки/долга всегда
///   помещался на экранах с маленькой высотой.
class CloseOrderScreen extends StatefulWidget {
  const CloseOrderScreen({super.key});

  @override
  State<CloseOrderScreen> createState() => _CloseOrderScreenState();
}

class _CloseOrderScreenState extends State<CloseOrderScreen> {
  OrderInfo? _selected;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => context.read<AppState>().refreshActiveOrders());
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final orders = app.activeOrders
        .where((o) =>
            o.status == 'ready' ||
            o.status == 'new' ||
            o.status == 'cooking')
        .toList();

    // Если выбранный заказ исчез из активных (оплачен/отменён) — снимаем выбор.
    if (_selected != null &&
        !orders.any((o) => o.id == _selected!.id)) {
      _selected = null;
    }

    return Row(
      children: [
        SizedBox(
          width: 340,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                color: AppColors.surface,
                width: double.infinity,
                child: const Text(
                  'Активные заказы',
                  style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 16,
                      fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(
                child: orders.isEmpty
                    ? Center(
                        child: Text('Нет заказов для закрытия',
                            style: TextStyle(color: AppColors.textMuted)))
                    : ListView.separated(
                        itemCount: orders.length,
                        separatorBuilder: (_, __) => Divider(
                            height: 1, color: AppColors.border2),
                        itemBuilder: (_, i) {
                          final o = orders[i];
                          final active = _selected?.id == o.id;
                          return ListTile(
                            selected: active,
                            selectedTileColor: AppColors.surface3,
                            leading: CircleAvatar(
                              backgroundColor: AppColors.surface2,
                              child: Text('#${o.orderNumber}',
                                  style: const TextStyle(
                                      color: AppColors.gold, fontSize: 12)),
                            ),
                            title: Text(
                              o.tableNumber == null
                                  ? '${L.noTable} · ${o.waiterName ?? '—'}'
                                  : '${L.table} ${o.tableNumber} · ${o.waiterName ?? '—'}',
                              style: TextStyle(color: AppColors.text),
                            ),
                            subtitle: Text(
                              '${o.items.length} поз. · '
                              '${o.payable.toStringAsFixed(2)} m',
                              style: TextStyle(
                                  color: AppColors.textMuted),
                            ),
                            trailing: StatusChip(
                              label: o.status,
                              color: o.status == 'ready'
                                  ? AppColors.green
                                  : AppColors.blue,
                            ),
                            onTap: () => setState(() => _selected = o),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        Container(width: 1, color: AppColors.border2),
        Expanded(
          child: _selected == null
              ? Center(
                  child: Text('Выберите заказ слева',
                      style: TextStyle(
                          color: AppColors.textMuted, fontSize: 16)))
              : OrderPayDetail(
                  // ValueKey — пересоздавать стейт при смене заказа,
                  // иначе вводы (скидка/имя должника) утекали из
                  // предыдущего заказа в новый.
                  key: ValueKey('pay_${_selected!.id}'),
                  order: _selected!,
                  onDone: () {
                    setState(() => _selected = null);
                    app.refreshActiveOrders();
                  },
                ),
        ),
      ],
    );
  }
}

/// Способ оплаты — порт `PaymentMethod` из десктопа.
enum _Method { cash, card, transfer, debt, free }

extension _MethodApi on _Method {
  String get api => switch (this) {
        _Method.cash => 'cash',
        _Method.card => 'card',
        _Method.transfer => 'transfer',
        _Method.debt => 'debt',
        _Method.free => 'free',
      };
  String get label => switch (this) {
        _Method.cash => 'Наличные',
        _Method.card => 'Карта',
        _Method.transfer => 'Перевод',
        _Method.debt => 'В долг',
        _Method.free => 'Бесплатно',
      };
  IconData get icon => switch (this) {
        _Method.cash => Icons.payments_outlined,
        _Method.card => Icons.credit_card_outlined,
        _Method.transfer => Icons.mobile_friendly_outlined,
        _Method.debt => Icons.assignment_late_outlined,
        _Method.free => Icons.card_giftcard_outlined,
      };
}

class OrderPayDetail extends StatefulWidget {
  final OrderInfo order;
  final VoidCallback onDone;
  const OrderPayDetail({
    super.key,
    required this.order,
    required this.onDone,
  });

  @override
  State<OrderPayDetail> createState() => OrderPayDetailState();
}

class OrderPayDetailState extends State<OrderPayDetail> {
  _Method _method = _Method.cash;
  bool _busy = false;

  // Скидка: null — выключена; 'amount' — в m; 'percent' — в %.
  String? _discountMode;
  final _discountCtrl = TextEditingController();

  // Получено наличными / по карте — для расчёта сдачи.
  final _receivedCtrl = TextEditingController();

  // Должник.
  final _debtName = TextEditingController();
  final _debtPhone = TextEditingController();

  @override
  void dispose() {
    _discountCtrl.dispose();
    _receivedCtrl.dispose();
    _debtName.dispose();
    _debtPhone.dispose();
    super.dispose();
  }

  // ---------- Расчёты ----------

  double get _manualDiscount {
    if (_discountMode == null) return 0;
    final raw = double.tryParse(
        _discountCtrl.text.trim().replaceAll(',', '.'));
    if (raw == null || raw <= 0) return 0;
    if (_discountMode == 'percent') {
      final p = raw.clamp(0, 100);
      return widget.order.totalAmount * p / 100.0;
    }
    return raw > widget.order.totalAmount
        ? widget.order.totalAmount
        : raw;
  }

  double get _effectiveDiscount =>
      _discountMode != null ? _manualDiscount : widget.order.discountAmount;

  double get _total => widget.order.totalAmount - _effectiveDiscount;
  double get _totalCeil => _total.ceilToDouble();

  bool get _needsReceived =>
      _method == _Method.cash ||
      _method == _Method.card ||
      _method == _Method.transfer;

  List<double> get _quickAmounts {
    final t = _totalCeil;
    final ceil5 = ((t / 5).ceil() * 5).toDouble();
    final ceil10 = ((t / 10).ceil() * 10).toDouble();
    final ceil50 = ((t / 50).ceil() * 50).toDouble();
    final ceil100 = ((t / 100).ceil() * 100).toDouble();
    final s = <double>{};
    for (final v in [ceil5, ceil10, ceil50, ceil100]) {
      if (v >= t && v > 0) s.add(v);
    }
    final sorted = s.toList()..sort();
    return sorted.take(3).toList();
  }

  // ---------- Build ----------

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final items = order.items.where((e) => !e.isCancelled).toList();
    final subtotal = items.fold<double>(0, (a, i) => a + i.subtotal);

    final receivedVal =
        double.tryParse(_receivedCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    final change = math.max(0.0, receivedVal - _totalCeil);
    final notEnough = _needsReceived && receivedVal + 0.01 < _totalCeil;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Заказ #${order.orderNumber}'
                  '${order.tableNumber != null ? '  ·  ${L.table} ${order.tableNumber}' : order.orderType == 'takeaway' ? '  ·  Навынос' : ''}',
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              StatusChip(label: order.status, color: AppColors.gold),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildItemsBlock(items, subtotal),
                  const SizedBox(height: 14),
                  _buildMethodBlock(),
                  const SizedBox(height: 14),
                  _buildDiscountBlock(),
                  const SizedBox(height: 12),
                  if (_method == _Method.debt)
                    _buildDebtBlock()
                  else if (_needsReceived)
                    _buildCashBlock(change, notEnough),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 60,
                  child: OutlinedButton(
                    onPressed: _busy ? null : widget.onDone,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.text,
                      side: BorderSide(color: AppColors.border2),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text(L.cancel,
                        style: TextStyle(fontSize: 16)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 60,
                  child: FilledButton.icon(
                    onPressed: _busy || notEnough ? null : _confirm,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.black))
                        : const Icon(Icons.check),
                    label: Text(
                      _busy
                          ? 'Оплата…'
                          : 'Оплатить ${_totalCeil.toStringAsFixed(2)} m',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildItemsBlock(List<OrderItemInfo> items, double subtotal) {
    final discount = _effectiveDiscount;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'СОСТАВ ЗАКАЗА',
            style: AppTextStyles.captionOf(context)
                .copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: Scrollbar(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final it in items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: Text('×${it.quantity}',
                                style: TextStyle(
                                    color: AppColors.text,
                                    fontWeight: FontWeight.w700)),
                          ),
                          Expanded(
                            child: Text(it.name,
                                style: TextStyle(
                                    color: AppColors.text, fontSize: 14)),
                          ),
                          Text('${it.subtotal.toStringAsFixed(2)} m',
                              style: const TextStyle(
                                  color: AppColors.gold,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          Divider(color: AppColors.border2, height: 18),
          _kv(L.subtotal, '${subtotal.toStringAsFixed(2)} m'),
          if (discount > 0)
            _kv('${L.discount}:', '−${discount.toStringAsFixed(2)} m',
                valueColor: AppColors.success),
          Divider(color: AppColors.border2, height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('ИТОГО К ОПЛАТЕ',
                  style: TextStyle(
                      color: AppColors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
              Text(
                '${_totalCeil.toStringAsFixed(2)} m',
                style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 24,
                    fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMethodBlock() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('СПОСОБ ОПЛАТЫ',
            style: AppTextStyles.captionOf(context)
                .copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in _Method.values)
              _MethodChip(
                icon: m.icon,
                label: m.label,
                selected: _method == m,
                onTap: _busy
                    ? null
                    : () => setState(() {
                          _method = m;
                          if (!_needsReceived) _receivedCtrl.clear();
                        }),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildDiscountBlock() {
    if (_discountMode == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () => setState(() {
                      _discountMode = 'amount';
                      _discountCtrl.clear();
                    }),
            icon: const Icon(Icons.percent_outlined),
            label: const Text('Скидка'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.text,
              side: BorderSide(color: AppColors.border2),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border2),
      ),
      child: Column(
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
                  '−${_manualDiscount.toStringAsFixed(2)} m',
                  style: const TextStyle(
                      color: AppColors.success,
                      fontSize: 13,
                      fontWeight: FontWeight.w600),
                ),
              IconButton(
                tooltip: 'Убрать скидку',
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _discountMode = null;
                          _discountCtrl.clear();
                        }),
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'amount', label: Text('m')),
                  ButtonSegment(value: 'percent', label: Text('%')),
                ],
                selected: {_discountMode ?? 'amount'},
                onSelectionChanged: _busy
                    ? null
                    : (s) => setState(() => _discountMode = s.first),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: VirtualKeyboardField(
                  controller: _discountCtrl,
                  hint: _discountMode == 'percent' ? '0..100' : '0',
                  numeric: true,
                  decimal: true,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCashBlock(double change, bool notEnough) {
    final symbol = 'm';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('ПОЛУЧЕНО ОТ КЛИЕНТА',
            style: AppTextStyles.captionOf(context)
                .copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        VirtualKeyboardField(
          controller: _receivedCtrl,
          hint: '0',
          numeric: true,
          decimal: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              notEnough ? '⚠ Недостаточно' : 'Сдача',
              style: TextStyle(
                color: notEnough ? AppColors.danger : AppColors.textMuted,
                fontSize: 13,
              ),
            ),
            Text(
              notEnough ? '—' : '${change.toStringAsFixed(2)} $symbol',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: notEnough ? AppColors.danger : AppColors.gold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final q in _quickAmounts)
              SizedBox(
                height: 44,
                child: OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() =>
                          _receivedCtrl.text = q.toStringAsFixed(0)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.text,
                    side: BorderSide(color: AppColors.border2),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text('${q.toStringAsFixed(0)} $symbol'),
                ),
              ),
            SizedBox(
              height: 44,
              child: OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => setState(() => _receivedCtrl.text =
                        _totalCeil.toStringAsFixed(0)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.gold,
                  side: const BorderSide(color: AppColors.gold),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Без сдачи'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDebtBlock() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('⚠ Заказ будет записан как долг',
              style: TextStyle(
                  color: AppColors.text, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          VirtualKeyboardField(
            controller: _debtName,
            hint: '${L.clientName} *',
            icon: Icons.person_outline,
          ),
          const SizedBox(height: 10),
          VirtualKeyboardField(
            controller: _debtPhone,
            hint: L.clientPhone,
            icon: Icons.phone_outlined,
            numeric: true,
            decimal: false,
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v, {Color? valueColor}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: TextStyle(color: AppColors.textMuted)),
            Text(v,
                style: TextStyle(
                    color: valueColor ?? AppColors.text,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      );

  // ---------- Действия ----------

  Future<void> _confirm() async {
    if (_method == _Method.debt && _debtName.text.trim().isEmpty) {
      showToast(context, 'Укажите имя клиента для долга', error: true);
      return;
    }
    final app = context.read<AppState>();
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
      await app.api.payOrder(
        widget.order.id,
        _method.api,
        clientName: _method == _Method.debt ? _debtName.text.trim() : null,
        clientPhone: _method == _Method.debt
            ? (_debtPhone.text.trim().isEmpty
                ? null
                : _debtPhone.text.trim())
            : null,
        discountAmount: discAmount,
        discountPercent: discPercent,
      );

      // Печать чека — fire-and-forget. Раньше тут был `await
      // ReceiptPrinter.handlePayment(...)`, и пользователь видел
      // «зависание» на 1-3 секунды между нажатием «Оплатить» и
      // закрытием карточки: PDF генерируется, шрифты Noto Sans
      // подгружаются, принтер отвечает не мгновенно. Теперь печать
      // отправляется в фон, а карточка закрывается сразу.
      // Сама оплата уже зафиксирована на сервере выше.
      if (_method != _Method.free) {
        final receivedRaw = _needsReceived
            ? double.tryParse(
                _receivedCtrl.text.trim().replaceAll(',', '.'))
            : null;
        final discount = _effectiveDiscount;
        final method = _method.api;
        unawaited(() async {
          try {
            final settings = await ReceiptSettings.load();
            final receipt = ReceiptData.fromOrder(
              widget.order,
              paymentMethod: method,
              discountAmount: discount,
              received: receivedRaw,
            );
            await ReceiptPrinter.handlePayment(receipt, settings);
          } catch (_) {
            // Печать — best-effort. Сам факт оплаты уже в БД.
          }
        }());
      }

      if (!mounted) return;
      showToast(context, 'Заказ #${widget.order.orderNumber} оплачен');
      widget.onDone();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context, e.message, error: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context, 'Ошибка оплаты: $e', error: true);
    }
  }
}

/// Чип способа оплаты — крупный, удобный для пальца.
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
    final fg = selected ? AppColors.accent : AppColors.text;
    final border = selected ? AppColors.accent : AppColors.border2;
    final bg = selected
        ? AppColors.accent.withValues(alpha: 0.14)
        : AppColors.surface;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 138,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border, width: selected ? 1.5 : 1),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: fg, size: 26),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
