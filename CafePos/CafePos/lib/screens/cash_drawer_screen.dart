import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/ru.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/virtual_keyboard.dart';

/// Касса — открытие/закрытие смены, текущий статус.
class CashDrawerScreen extends StatefulWidget {
  const CashDrawerScreen({super.key});
  @override
  State<CashDrawerScreen> createState() => _CashDrawerScreenState();
}

class _CashDrawerScreenState extends State<CashDrawerScreen> {
  Map<String, dynamic>? _dayReport;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final app = context.read<AppState>();
    await app.refreshCashbox();
    try {
      _dayReport = await app.api.getDayReport();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cashbox = app.cashbox;
    final isOpen = cashbox?.isOpen == true;

    final revenue = _dayReport?['revenue'] ?? 0;
    final debt = _dayReport?['debt_total'] ?? 0;
    final ordersCount = _dayReport?['orders_count'] ?? 0;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(L.cashbox,
                  style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 22,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              IconButton(
                onPressed: _load,
                icon: Icon(Icons.refresh, color: AppColors.text),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Panel(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(isOpen ? Icons.lock_open : Icons.lock,
                        color: isOpen ? AppColors.green : AppColors.red,
                        size: 28),
                    const SizedBox(width: 10),
                    Text(
                      isOpen ? L.cashboxIsOpen : L.cashboxIsClosed,
                      style: TextStyle(
                        color: isOpen ? AppColors.green : AppColors.red,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (isOpen && cashbox?.openedBy != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Открыл: ${cashbox!.openedBy} · ${cashbox.openedAt != null ? DateFormat('HH:mm').format(cashbox.openedAt!.toLocal()) : ''}',
                    style: TextStyle(color: AppColors.textDim),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                  child: _Stat(
                label: 'Выручка',
                value: '${(revenue as num).toDouble().toStringAsFixed(2)} m',
                color: AppColors.green,
              )),
              const SizedBox(width: 10),
              Expanded(
                  child: _Stat(
                label: 'В долг',
                value: '${(debt as num).toDouble().toStringAsFixed(2)} m',
                color: AppColors.red,
              )),
              const SizedBox(width: 10),
              Expanded(
                  child: _Stat(
                label: 'Заказов',
                value: '$ordersCount',
                color: AppColors.gold,
              )),
            ],
          ),
          const Spacer(),
          if (app.hasPermission('cashbox_open') && !isOpen)
            SizedBox(
              height: 64,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.green),
                icon: const Icon(Icons.lock_open, size: 24, color: Colors.black),
                label: const Text(L.cashboxOpen,
                    style: TextStyle(fontSize: 18, color: Colors.black)),
                onPressed: _openCashbox,
              ),
            ),
          if (app.hasPermission('cashbox_close') && isOpen)
            SizedBox(
              height: 64,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
                icon: const Icon(Icons.lock, size: 24, color: Colors.white),
                label: const Text(L.cashboxClose,
                    style: TextStyle(fontSize: 18, color: Colors.white)),
                onPressed: _closeCashbox,
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(8),
              child: LinearProgressIndicator(color: AppColors.gold),
            ),
        ],
      ),
    );
  }

  Future<void> _openCashbox() async {
    final amount = await showNumericKeyboard(context,
        title: L.openingCash, initial: '0');
    if (amount == null) return;
    final v = double.tryParse(amount) ?? 0;
    try {
      await context.read<AppState>().api.cashboxOpen(v);
      await _load();
      if (mounted) showToast(context, 'Касса открыта');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  Future<void> _closeCashbox() async {
    final amount = await showNumericKeyboard(context,
        title: L.closingCash, initial: '0');
    if (amount == null) return;
    final v = double.tryParse(amount) ?? 0;
    try {
      await context.read<AppState>().api.cashboxClose(v);
      await _load();
      if (mounted) showToast(context, 'Касса закрыта');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Stat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  color: AppColors.textDim, fontSize: 13)),
          const SizedBox(height: 6),
          Text(value,
              style: TextStyle(
                  color: color,
                  fontSize: 22,
                  fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
