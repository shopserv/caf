import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/finance_api.dart';
import '../../core/models/models.dart';
import '../../core/providers/finance_providers.dart';
import '../../core/theme.dart';
import '../../widgets/skeleton.dart';

class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late DateTime _from;
  late DateTime _to;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    final now = DateTime.now();
    _from = DateTime(now.year, now.month, 1);
    _to = now;
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  FinancePeriod get _period => FinancePeriod(
        from: _fmtDay(_from),
        to: _fmtDay(_to),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Финансы'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Прибыль и убытки'),
            Tab(text: 'Движение денег'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Обновить',
            onPressed: () {
              ref.invalidate(pnlProvider(_period));
              ref.invalidate(cashflowProvider(_period));
            },
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          _PeriodBar(
            from: _from,
            to: _to,
            onPickFrom: () => _pickDate(true),
            onPickTo: () => _pickDate(false),
            onPreset: _applyPreset,
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _PnlTab(period: _period),
                _CashflowTab(period: _period),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate(bool pickFrom) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: pickFrom ? _from : _to,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      locale: const Locale('ru'),
    );
    if (picked == null) return;
    setState(() {
      if (pickFrom) {
        _from = picked;
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = picked;
        if (_from.isAfter(_to)) _from = _to;
      }
    });
  }

  void _applyPreset(_PeriodPreset p) {
    final now = DateTime.now();
    setState(() {
      switch (p) {
        case _PeriodPreset.today:
          _from = DateTime(now.year, now.month, now.day);
          _to = _from;
          break;
        case _PeriodPreset.last7:
          _from = now.subtract(const Duration(days: 6));
          _to = now;
          break;
        case _PeriodPreset.thisMonth:
          _from = DateTime(now.year, now.month, 1);
          _to = now;
          break;
        case _PeriodPreset.lastMonth:
          final first = DateTime(now.year, now.month, 1);
          _to = first.subtract(const Duration(days: 1));
          _from = DateTime(_to.year, _to.month, 1);
          break;
      }
    });
  }
}

enum _PeriodPreset { today, last7, thisMonth, lastMonth }

class _PeriodBar extends StatelessWidget {
  const _PeriodBar({
    required this.from,
    required this.to,
    required this.onPickFrom,
    required this.onPickTo,
    required this.onPreset,
  });

  final DateTime from;
  final DateTime to;
  final VoidCallback onPickFrom;
  final VoidCallback onPickTo;
  final ValueChanged<_PeriodPreset> onPreset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            onPressed: onPickFrom,
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text('С: ${_fmtDay(from)}'),
          ),
          OutlinedButton.icon(
            onPressed: onPickTo,
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text('По: ${_fmtDay(to)}'),
          ),
          ActionChip(
            label: const Text('Сегодня'),
            onPressed: () => onPreset(_PeriodPreset.today),
          ),
          ActionChip(
            label: const Text('7 дней'),
            onPressed: () => onPreset(_PeriodPreset.last7),
          ),
          ActionChip(
            label: const Text('Этот месяц'),
            onPressed: () => onPreset(_PeriodPreset.thisMonth),
          ),
          ActionChip(
            label: const Text('Прошлый месяц'),
            onPressed: () => onPreset(_PeriodPreset.lastMonth),
          ),
        ],
      ),
    );
  }
}

// ── P&L ────────────────────────────────────────────────────────────────
class _PnlTab extends ConsumerWidget {
  const _PnlTab({required this.period});
  final FinancePeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(pnlProvider(period));
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: async.when(
        skipLoadingOnReload: true,
          loading: () => const ListSkeleton(),
        error: (err, _) => _ErrorState(
          error: '$err',
          onRetry: () => ref.invalidate(pnlProvider(period)),
        ),
        data: (p) => _PnlBody(p: p),
      ),
    );
  }
}

class _PnlBody extends StatelessWidget {
  const _PnlBody({required this.p});
  final PnlReport p;

  @override
  Widget build(BuildContext context) {
    final profitColor = p.netProfit >= 0 ? AppColors.success : AppColors.danger;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _headlineCard(
          title: 'Чистая прибыль',
          value: formatMoney(p.netProfit),
          color: profitColor,
          subtitle: 'Выручка ${formatMoney(p.totalRevenue)} − '
              'себестоимость ${formatMoney(p.cogs)} − '
              'расходы ${formatMoney(p.opex)}',
        ),
        const SizedBox(height: 12),
        _section(
          title: 'Выручка',
          rows: [
            _Row('Валовая выручка', p.grossRevenue),
            _Row('Скидки', -p.discounts),
            _Row('Чистая выручка', p.revenue, bold: true),
            _Row('В долг (дебиторка)', p.debtRevenue),
            _Row('ИТОГО выручка', p.totalRevenue,
                bold: true, color: AppColors.info),
          ],
        ),
        const SizedBox(height: 12),
        _section(
          title: 'Себестоимость и валовая прибыль',
          rows: [
            _Row('Себестоимость (COGS)', -p.cogs),
            _Row('Валовая прибыль', p.grossProfit,
                bold: true,
                color: p.grossProfit >= 0 ? AppColors.success : AppColors.danger),
          ],
        ),
        const SizedBox(height: 12),
        _section(
          title: 'Операционные расходы',
          rows: [
            _Row('Расходы (expenses)', p.opexExpenses),
            _Row('Зарплаты и премии', p.salaryExpense),
            _Row('Оплата поставщикам', p.supplierPayments,
                muted: 'справочно, не входит в OPEX'),
            _Row('ИТОГО OPEX', p.opex, bold: true, color: AppColors.danger),
          ],
        ),
        const SizedBox(height: 12),
        _section(
          title: 'По способам оплаты',
          rows: [
            _Row('Наличные', p.cash),
            _Row('Карта', p.card),
            _Row('Перевод', p.transfer),
          ],
        ),
        if (p.ownerWithdrawals > 0) ...[
          const SizedBox(height: 12),
          _section(
            title: 'Личные изъятия владельца',
            rows: [
              _Row('Не влияет на прибыль', p.ownerWithdrawals,
                  color: AppColors.warning),
            ],
          ),
        ],
      ],
    );
  }

  Widget _headlineCard(
      {required String title,
      required String value,
      required Color color,
      required String subtitle}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTextStyles.bodyMuted),
            const SizedBox(height: 4),
            Text(value,
                style: TextStyle(
                    fontSize: 34, fontWeight: FontWeight.w700, color: color)),
            const SizedBox(height: 6),
            Text(subtitle, style: AppTextStyles.caption),
          ],
        ),
      ),
    );
  }

  Widget _section({required String title, required List<_Row> rows}) {
    return Builder(builder: (context) {
      // В тёмной теме нельзя использовать AppColors.textPrimary (#1F2430) —
      // строки сливаются с фоном. Берём цвет из текущей темы.
      final onSurface = Theme.of(context).colorScheme.onSurface;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.h3),
              const SizedBox(height: 8),
              ...rows.map((r) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(r.label,
                              style: r.bold
                                  ? TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: onSurface)
                                  : AppTextStyles.body
                                      .copyWith(color: onSurface)),
                        ),
                        if (r.muted != null) ...[
                          Text(r.muted!,
                              style: AppTextStyles.captionOf(context)),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          formatMoney(r.value),
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight:
                                  r.bold ? FontWeight.w700 : FontWeight.w500,
                              color: r.color ?? onSurface),
                        ),
                      ],
                    ),
                  )),
            ],
          ),
        ),
      );
    });
  }
}

class _Row {
  const _Row(this.label, this.value,
      {this.bold = false, this.color, this.muted});
  final String label;
  final double value;
  final bool bold;
  final Color? color;
  final String? muted;
}

// ── Cashflow ───────────────────────────────────────────────────────────
class _CashflowTab extends ConsumerStatefulWidget {
  const _CashflowTab({required this.period});
  final FinancePeriod period;

  @override
  ConsumerState<_CashflowTab> createState() => _CashflowTabState();
}

class _CashflowTabState extends ConsumerState<_CashflowTab> {
  String _typeFilter = 'all'; // all | income | expense
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(cashflowProvider(widget.period));
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: async.when(
        skipLoadingOnReload: true,
          loading: () => const ListSkeleton(),
        error: (err, _) => _ErrorState(
          error: '$err',
          onRetry: () =>
              ref.invalidate(cashflowProvider(widget.period)),
        ),
        data: (c) => _cashflowBody(context, c),
      ),
    );
  }

  Widget _cashflowBody(BuildContext context, CashflowReport c) {
    final filtered = c.transactions.where((t) {
      if (_typeFilter != 'all' && t.type != _typeFilter) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return [
        t.details ?? '',
        t.category,
        t.comment ?? '',
        t.employeeName ?? '',
        t.supplier ?? '',
        t.clientName ?? '',
        if (t.orderNumber != null) '#${t.orderNumber}',
      ].any((s) => s.toLowerCase().contains(q));
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _balanceCard(c),
        const SizedBox(height: 12),
        _byCategoryCard('Приход по категориям', c.incomeByCategory,
            AppColors.success),
        const SizedBox(height: 12),
        _byCategoryCard('Расход по категориям', c.expenseByCategory,
            AppColors.danger),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
              child: Text('Транзакции (${filtered.length})',
                  style: AppTextStyles.h3)),
          FilledButton.tonalIcon(
            onPressed: () => _recalculate(),
            icon: const Icon(Icons.calculate_outlined, size: 18),
            label: const Text('Пересчитать остатки'),
          ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(
            label: const Text('Все'),
            selected: _typeFilter == 'all',
            onSelected: (_) => setState(() => _typeFilter = 'all'),
          ),
          ChoiceChip(
            label: const Text('Приход'),
            selected: _typeFilter == 'income',
            onSelected: (_) => setState(() => _typeFilter = 'income'),
          ),
          ChoiceChip(
            label: const Text('Расход'),
            selected: _typeFilter == 'expense',
            onSelected: (_) => setState(() => _typeFilter = 'expense'),
          ),
          SizedBox(
            width: 260,
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search, size: 20),
                hintText: 'Поиск по деталям…',
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
                child:
                    Text('Транзакций нет', style: AppTextStyles.bodyMuted)),
          )
        else
          ...filtered.map(_txRow),
      ],
    );
  }

  Widget _balanceCard(CashflowReport c) {
    final netColor =
        c.netCashflow >= 0 ? AppColors.success : AppColors.danger;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Баланс кассы', style: AppTextStyles.h3),
                ),
                TextButton.icon(
                  onPressed: _openSetOpeningDialog,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Установить остаток'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 16, runSpacing: 12, children: [
              _balanceItem('Начальный', c.openingBalance,
                  AppColors.textSecondary),
              _balanceItem('Приход', c.totalIncome, AppColors.success),
              _balanceItem('Расход', c.totalExpense, AppColors.danger),
              _balanceItem('Чистый поток', c.netCashflow, netColor),
              _balanceItem('Конечный', c.closingBalance, AppColors.info),
            ]),
          ],
        ),
      ),
    );
  }

  Future<void> _openSetOpeningDialog() async {
    final ctl = TextEditingController(text: '0');
    final today = DateTime.now();
    final day =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Начальный остаток на сегодня'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Дата: $day', style: AppTextStyles.bodyMuted),
            const SizedBox(height: 10),
            TextField(
              controller: ctl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                  signed: true, decimal: true),
              decoration: const InputDecoration(
                labelText: 'Сумма',
                suffixText: 'm',
                helperText: 'Может быть отрицательным или нулём',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Установить'),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    final txt = ctl.text.trim().replaceAll(',', '.');
    final amount = double.tryParse(txt);
    if (amount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите число')),
      );
      return;
    }
    try {
      await ref
          .read(financeApiProvider)
          .setOpeningBalance(day: day, amount: amount);
      if (!mounted) return;
      ref.invalidate(cashflowProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Остаток на $day установлен: ${formatMoney(amount)}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    }
  }

  Widget _balanceItem(String label, double value, Color color) => SizedBox(
        width: 160,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTextStyles.caption),
            const SizedBox(height: 2),
            Text(formatMoney(value),
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: color)),
          ],
        ),
      );

  Widget _byCategoryCard(
      String title, Map<String, double> data, Color color) {
    if (data.isEmpty) return const SizedBox.shrink();
    final entries = data.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTextStyles.h3),
            const SizedBox(height: 6),
            ...entries.map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                          child: Text(_categoryLabel(e.key),
                              style: AppTextStyles.body)),
                      Text(formatMoney(e.value),
                          style: TextStyle(
                              color: color, fontWeight: FontWeight.w600)),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _txRow(FinanceTransaction t) {
    final color = t.isIncome ? AppColors.success : AppColors.danger;
    final sign = t.isIncome ? '+' : '−';
    return Card(
      clipBehavior: Clip.hardEdge,
      child: InkWell(
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) => _TxDetailDialog(tx: t),
        ),
        child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                  t.isIncome
                      ? Icons.south_west
                      : Icons.north_east,
                  size: 18,
                  color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.details ?? _categoryLabel(t.category),
                      style: AppTextStyles.body,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(
                    [
                      _categoryLabel(t.category),
                      if (t.createdAt != null) _fmtDateTime(t.createdAt!),
                    ].join(' · '),
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text('$sign${formatMoney(t.amount)}',
                style: TextStyle(
                    color: color,
                    fontSize: 15,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    ),
    );
  }

  Future<void> _recalculate() async {
    try {
      await ref
          .read(financeApiProvider)
          .recalculate(fromDate: widget.period.from);
      if (!mounted) return;
      ref.invalidate(cashflowProvider(widget.period));
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Остатки пересчитаны')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    }
  }
}

// ── Утилиты ────────────────────────────────────────────────────────────
class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.error, required this.onRetry});
  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  size: 40, color: AppColors.danger),
              const SizedBox(height: 8),
              Text(error,
                  style: AppTextStyles.bodyMuted,
                  textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
}

String _fmtDay(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String _fmtDateTime(DateTime d) => DateFormat('dd.MM HH:mm').format(d);

String _categoryLabel(String c) {
  switch (c) {
    case 'order_payment':
      return 'Оплата заказа';
    case 'debt_repayment':
    case 'debt_payment':
      return 'Погашение долга';
    case 'expense':
      return 'Расход';
    case 'product':
      return 'Закупка товара';
    case 'supplier_payment':
      return 'Оплата поставщику';
    case 'advance':
      return 'Аванс';
    case 'salary':
      return 'Зарплата';
    case 'bonus':
      return 'Премия';
    case 'penalty':
      return 'Штраф';
    case 'service_fee':
      return 'Сервисный сбор';
    case 'owner_withdrawal':
      return 'Изъятие владельца';
    default:
      return c;
  }
}

// Не используется в текущей версии, но оставлено на будущее:
// ignore: unused_element
void _unused(FilteringTextInputFormatter _) {}

/// Детали финансовой транзакции (клик по строке в журнале).
class _TxDetailDialog extends StatelessWidget {
  const _TxDetailDialog({required this.tx});
  final FinanceTransaction tx;

  @override
  Widget build(BuildContext context) {
    final color = tx.isIncome ? AppColors.success : AppColors.danger;
    final sign = tx.isIncome ? '+' : '−';
    final rows = <(String, String?)>[
      ('Сумма', '$sign${formatMoney(tx.amount)}'),
      ('Тип', tx.isIncome ? 'Поступление' : 'Списание'),
      ('Категория', _categoryLabel(tx.category)),
      if (tx.createdAt != null)
        ('Дата', _fmtDateTime(tx.createdAt!)),
      if ((tx.details ?? '').isNotEmpty) ('Описание', tx.details),
      if ((tx.comment ?? '').isNotEmpty) ('Комментарий', tx.comment),
      if ((tx.employeeName ?? '').isNotEmpty)
        ('Сотрудник', tx.employeeName),
      if ((tx.supplier ?? '').isNotEmpty) ('Поставщик', tx.supplier),
      if ((tx.invoiceNumber ?? '').isNotEmpty)
        ('Счёт', tx.invoiceNumber),
      if ((tx.clientName ?? '').isNotEmpty) ('Клиент', tx.clientName),
      if (tx.orderNumber != null) ('Заказ №', '${tx.orderNumber}'),
      ('ID транзакции', '#${tx.id}'),
    ];
    return AlertDialog(
      title: Row(children: [
        Icon(tx.isIncome ? Icons.south_west : Icons.north_east,
            color: color),
        const SizedBox(width: 8),
        const Expanded(child: Text('Детали транзакции')),
      ]),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (k, v) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 130,
                      child: Text(k,
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textMuted)),
                    ),
                    Expanded(
                      child: SelectableText(v ?? '—',
                          style: AppTextStyles.body),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Закрыть'),
        ),
      ],
    );
  }
}
