import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/ru.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  Map<String, dynamic>? _data;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _data = await context.read<AppState>().api.getDayReport();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    double n(Object? v) => v is num ? v.toDouble() : 0;
    final revenue = n(_data?['revenue']);
    final cash = n(_data?['cash_revenue']);
    final card = n(_data?['card_revenue']);
    final debt = n(_data?['debt_total']);
    final discount = n(_data?['discount_total']);
    final orders = _data?['orders_count'] ?? 0;

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(L.navReport,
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
          LayoutBuilder(
            builder: (ctx, c) {
              final cols = (c.maxWidth / 240).floor().clamp(1, 3);
              return GridView.count(
                crossAxisCount: cols,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _Stat('Выручка за день',
                      '${revenue.toStringAsFixed(2)} m', AppColors.green),
                  _Stat('Наличные', '${cash.toStringAsFixed(2)} m',
                      AppColors.gold),
                  _Stat('Карты', '${card.toStringAsFixed(2)} m',
                      AppColors.blue),
                  _Stat('Заказов', '$orders', AppColors.gold),
                  _Stat('В долг', '${debt.toStringAsFixed(2)} m',
                      AppColors.red),
                  _Stat('Скидки', '${discount.toStringAsFixed(2)} m',
                      AppColors.textDim),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Stat(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label,
              style: TextStyle(color: AppColors.textDim, fontSize: 13)),
          const SizedBox(height: 6),
          Text(value,
              style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 22)),
        ],
      ),
    );
  }
}
