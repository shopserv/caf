import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/ru.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/virtual_keyboard.dart';

class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});
  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  List<DebtInfo> _debts = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _debts = await context.read<AppState>().api.getClientDebts();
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
              const Text(L.navDebts,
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
          if (_loading) const LinearProgressIndicator(color: AppColors.gold),
          const SizedBox(height: 8),
          Expanded(
            child: _debts.isEmpty
                ? Center(
                    child: Text('Нет непогашенных долгов',
                        style: TextStyle(color: AppColors.textMuted)),
                  )
                : ListView.separated(
                    itemCount: _debts.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final d = _debts[i];
                      return Panel(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: AppColors.surface3,
                              child: Icon(Icons.person_outline,
                                  color: AppColors.gold),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(d.clientName,
                                      style: TextStyle(
                                          color: AppColors.text,
                                          fontWeight: FontWeight.w700)),
                                  if (d.clientPhone != null &&
                                      d.clientPhone!.isNotEmpty)
                                    Text(d.clientPhone!,
                                        style: TextStyle(
                                            color: AppColors.textMuted,
                                            fontSize: 12)),
                                  Text('Сумма: ${d.amount.toStringAsFixed(2)} · оплачено: ${d.paidAmount.toStringAsFixed(2)}',
                                      style: TextStyle(
                                          color: AppColors.textDim,
                                          fontSize: 12)),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('${d.remaining.toStringAsFixed(2)} m',
                                    style: const TextStyle(
                                        color: AppColors.red,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 18)),
                                const SizedBox(height: 6),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.green,
                                      foregroundColor: Colors.black),
                                  icon: const Icon(Icons.payments_outlined,
                                      size: 18),
                                  label: const Text('Оплатить'),
                                  onPressed: () => _pay(d),
                                ),
                              ],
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

  Future<void> _pay(DebtInfo d) async {
    final amount = await showNumericKeyboard(context,
        title: 'Сколько оплачено? (остаток ${d.remaining.toStringAsFixed(2)})',
        initial: d.remaining.toStringAsFixed(2));
    if (amount == null) return;
    final v = double.tryParse(amount);
    if (v == null || v <= 0) {
      showToast(context, 'Некорректная сумма', error: true);
      return;
    }
    try {
      await context.read<AppState>().api.payClientDebt(d.id, v);
      await _load();
      if (mounted) showToast(context, 'Платёж принят');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }
}
