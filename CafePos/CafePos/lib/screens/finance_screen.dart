import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/ru.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class FinanceScreen extends StatefulWidget {
  const FinanceScreen({super.key});
  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen> {
  Map<String, dynamic>? _pnl;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _pnl = await context.read<AppState>().api.getPnl();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    double n(Object? v) => v is num ? v.toDouble() : 0;
    final revenue = n(_pnl?['revenue']);
    final expenses = n(_pnl?['expenses']);
    final profit = n(_pnl?['profit']);

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(L.navFinance,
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
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                  child: _Stat('Выручка', revenue, AppColors.green)),
              const SizedBox(width: 10),
              Expanded(
                  child: _Stat('Расходы', expenses, AppColors.red)),
              const SizedBox(width: 10),
              Expanded(
                  child: _Stat('Прибыль', profit,
                      profit >= 0 ? AppColors.green : AppColors.red)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _Stat(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(color: AppColors.textDim, fontSize: 13)),
          const SizedBox(height: 8),
          Text('${value.toStringAsFixed(2)} m',
              style: TextStyle(
                  color: color,
                  fontSize: 28,
                  fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
