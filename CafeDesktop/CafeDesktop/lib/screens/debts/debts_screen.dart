import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/debts_api.dart';
import '../../core/api/orders_api.dart';
import '../../core/layout.dart';
import '../../core/models/models.dart';
import '../../core/providers/debts_providers.dart';
import '../../core/theme.dart';
import '../../widgets/search_field.dart';
import '../../widgets/skeleton.dart';

class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _includePaid = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Долги'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Клиенты'),
            Tab(text: 'Поставщики'),
            Tab(text: 'Прочие'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Обновить',
            onPressed: () {
              ref.invalidate(debtsSummaryProvider);
              ref.invalidate(clientDebtsProvider(_includePaid));
              ref.invalidate(supplierDebtsProvider(_includePaid));
              ref.invalidate(expenseDebtsProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          _SummaryBar(),
          _FiltersBar(
            includePaid: _includePaid,
            query: _query,
            onIncludePaid: (v) => setState(() => _includePaid = v),
            onQuery: (q) => setState(() => _query = q),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _ClientsTab(includePaid: _includePaid, query: _query),
                _SuppliersTab(includePaid: _includePaid, query: _query),
                _ExpenseDebtsTab(query: _query),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryBar extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(debtsSummaryProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: s.when(
        skipLoadingOnReload: true,
          loading: () => const SizedBox(height: 40, child: Skeleton()),
        error: (err, _) => Text('Ошибка: $err',
            style: AppTextStyles.bodyMuted),
        data: (d) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _chip('Клиенты нам: ${formatMoney(d.clientDebts)}',
                AppColors.success),
            _chip('Мы поставщикам: ${formatMoney(d.supplierDebts)}',
                AppColors.danger),
            _chip('Прочие: ${formatMoney(d.expenseDebts)}', AppColors.warning),
            _chip(
                'Всего наших: ${formatMoney(d.ourDebts)}',
                AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Text(text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      );
}

class _FiltersBar extends StatelessWidget {
  const _FiltersBar({
    required this.includePaid,
    required this.query,
    required this.onIncludePaid,
    required this.onQuery,
  });

  final bool includePaid;
  final String query;
  final ValueChanged<bool> onIncludePaid;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          FilterChip(
            label: const Text('Включая погашенные'),
            selected: includePaid,
            onSelected: onIncludePaid,
          ),
          SizedBox(
            width: 320,
            child: SearchField(
              hint: 'Поиск по имени / телефону…',
              initialValue: query,
              onChanged: onQuery,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Клиенты ─────────────────────────────────────────────────────────────
class _ClientsTab extends ConsumerWidget {
  const _ClientsTab({required this.includePaid, required this.query});
  final bool includePaid;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clients = ref.watch(clientDebtsProvider(includePaid));
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: clients.when(
        skipLoadingOnReload: true,
          loading: () => const ListSkeleton(),
        error: (err, _) => _ErrorState(
          error: '$err',
          onRetry: () => ref.invalidate(clientDebtsProvider(includePaid)),
        ),
        data: (list) {
          final filtered = _apply(list, query);
          if (filtered.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Нет долгов клиентов',
                    style: AppTextStyles.bodyMuted),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final c = filtered[i];
              return Card(
                child: InkWell(
                  onTap: c.clientId == null
                      ? null
                      : () => _openClientCard(context, c.clientId!),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 260,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.name,
                                  style: AppTextStyles.h3,
                                  overflow: TextOverflow.ellipsis),
                              if ((c.phone ?? '').isNotEmpty)
                                Text(c.phone!,
                                    style: AppTextStyles.caption),
                            ],
                          ),
                        ),
                        _chip('Долг: ${formatMoney(c.remaining)}',
                            c.hasUnpaid
                                ? AppColors.danger
                                : AppColors.success),
                        _chip('Чеков: ${c.debtsCount}',
                            AppColors.textSecondary),
                        if (c.lastDebtAt != null)
                          _chip(
                              _fmtDate(c.lastDebtAt!), AppColors.textMuted),
                        if (c.clientId != null)
                          FilledButton.icon(
                            onPressed: () => _openClientCard(
                                context, c.clientId!),
                            icon: const Icon(Icons.folder_open_outlined,
                                size: 18),
                            label: const Text('Карточка'),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  List<ClientDebtAgg> _apply(List<ClientDebtAgg> src, String q) {
    if (q.isEmpty) return src;
    final ql = q.toLowerCase();
    return src
        .where((c) =>
            c.name.toLowerCase().contains(ql) ||
            (c.phone?.toLowerCase().contains(ql) ?? false))
        .toList();
  }

  Future<void> _openClientCard(BuildContext context, int id) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ClientDebtCardScreen(clientId: id),
    ));
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Text(text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      );
}

class ClientDebtCardScreen extends ConsumerWidget {
  const ClientDebtCardScreen({super.key, required this.clientId});
  final int clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = ref.watch(clientCardProvider(clientId));
    return Scaffold(
      appBar: AppBar(title: const Text('Карточка клиента')),
      body: card.when(
        skipLoadingOnReload: true,
          loading: () => const ListSkeleton(),
        error: (err, _) => _ErrorState(
          error: '$err',
          onRetry: () => ref.invalidate(clientCardProvider(clientId)),
        ),
        data: (c) => _CardBody(
          header: _cardHeader(context, ref, c),
          unpaidTitle: 'Непогашенные долги',
          unpaidItems: c.debts.where((d) => !d.isPaid).toList(),
          paidItems: c.debts.where((d) => d.isPaid).toList(),
          payments: c.payments,
          buildDebtTile: (d) => _clientDebtTile(context, ref, c, d as ClientDebt),
        ),
      ),
    );
  }

  Widget _cardHeader(BuildContext context, WidgetRef ref, ClientCard c) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.name, style: AppTextStyles.h2),
            if ((c.phone ?? '').isNotEmpty)
              Text(c.phone!, style: AppTextStyles.bodyMuted),
            if ((c.note ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(c.note!, style: AppTextStyles.caption),
              ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _chip('Всего: ${formatMoney(c.totalAmount)}', AppColors.info),
              _chip('Оплачено: ${formatMoney(c.totalPaid)}',
                  AppColors.textSecondary),
              _chip('Остаток: ${formatMoney(c.remaining)}',
                  c.remaining > 0 ? AppColors.danger : AppColors.success),
              _chip('${c.unpaidCount} из ${c.debtsCount} чеков',
                  AppColors.textMuted),
            ]),
            const SizedBox(height: 12),
            if (c.remaining > 0)
              FilledButton.icon(
                onPressed: () => _payFifo(context, ref, c),
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Погасить общую сумму (FIFO)'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _clientDebtTile(
      BuildContext context, WidgetRef ref, ClientCard card, ClientDebt d) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 240,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      d.orderNumber != null
                          ? 'Чек №${d.orderNumber}'
                          : 'Долг #${d.id}',
                      style: AppTextStyles.h3),
                  if (d.createdAt != null)
                    Text(_fmtDate(d.createdAt!),
                        style: AppTextStyles.caption),
                  if ((d.note ?? '').isNotEmpty)
                    Text(d.note!, style: AppTextStyles.caption),
                ],
              ),
            ),
            _chip('Сумма: ${formatMoney(d.amount)}', AppColors.textSecondary),
            _chip('Оплачено: ${formatMoney(d.paidAmount)}', AppColors.info),
            _chip('Остаток: ${formatMoney(d.remaining)}',
                d.isPaid ? AppColors.success : AppColors.danger),
            if (d.orderId != null)
              OutlinedButton.icon(
                onPressed: () => _showOrderItems(context, ref, d),
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: const Text('Состав заказа'),
              ),
            if (!d.isPaid)
              OutlinedButton.icon(
                onPressed: () => _payOne(context, ref, card, d),
                icon: const Icon(Icons.payments_outlined, size: 18),
                label: const Text('Оплатить'),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showOrderItems(
      BuildContext context, WidgetRef ref, ClientDebt d) async {
    if (d.orderId == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _OrderItemsDialog(orderId: d.orderId!),
    );
  }

  Future<void> _payOne(BuildContext context, WidgetRef ref, ClientCard card,
      ClientDebt d) async {
    // Сетевой вызов выполняется ВНУТРИ диалога (с прогресс-индикатором),
    // чтобы пользователь сразу видел прогресс и не считал, что программа
    // «зависла». После успеха диалог возвращает _PayResult; карточку
    // клиента не закрываем — это позволяет гасить долг частями без
    // лишних переходов. Инвалидация провайдеров отложена до конца
    // анимации закрытия диалога, чтобы избежать rebuild-гонки на
    // ClientDebtCardScreen.
    final messenger = ScaffoldMessenger.of(context);
    final result = await showAdaptiveSheet<_PayResult>(
      context,
      builder: (_) => _PayDialog(
        title: 'Оплата долга',
        maxAmount: d.remaining,
        onSubmit: (r) => ref.read(debtsApiProvider).payClientDebt(d.id,
            amount: r.amount, method: r.method, note: r.note),
      ),
    );
    if (result == null) return;
    // Дать диалогу полностью уйти с экрана до перестройки фона.
    await Future<void>.delayed(const Duration(milliseconds: 280));
    ref.invalidate(clientCardProvider(card.id));
    ref.invalidate(debtsSummaryProvider);
    ref.invalidate(clientDebtsProvider(false));
    ref.invalidate(clientDebtsProvider(true));
    ref.invalidate(clientsWithDebtCountProvider);
    final extra = result.extra ?? const <String, dynamic>{};
    final remaining = (extra['remaining'] as num?)?.toDouble() ?? 0.0;
    final isPaid = extra['is_paid'] == true || remaining <= 0;
    messenger.showSnackBar(SnackBar(
      content: Text(isPaid
          ? 'Долг полностью погашен'
          : 'Принято ${formatMoney(result.amount)}. Остаток: ${formatMoney(remaining)}'),
    ));
  }

  Future<void> _payFifo(
      BuildContext context, WidgetRef ref, ClientCard c) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await showAdaptiveSheet<_PayResult>(
      context,
      builder: (_) => _PayDialog(
        title: 'Погашение (FIFO)',
        maxAmount: c.remaining,
        subtitle:
            'Сумма распределится от самых старых чеков к новым автоматически.',
        onSubmit: (r) async {
          final resp = await ref.read(debtsApiProvider).payClientTotalFifo(c.id,
              amount: r.amount, method: r.method, note: r.note);
          return resp;
        },
      ),
    );
    if (result == null) return;
    await Future<void>.delayed(const Duration(milliseconds: 280));
    ref.invalidate(clientCardProvider(c.id));
    ref.invalidate(debtsSummaryProvider);
    ref.invalidate(clientDebtsProvider(false));
    ref.invalidate(clientDebtsProvider(true));
    ref.invalidate(clientsWithDebtCountProvider);
    final r = result.extra ?? const <String, dynamic>{};
    final applied = (r['applied'] as num?)?.toDouble() ?? 0;
    final notApplied = (r['not_applied'] as num?)?.toDouble() ?? 0;
    messenger.showSnackBar(SnackBar(
      content: Text(notApplied > 0
          ? 'Принято: ${formatMoney(applied)}. Остаток: ${formatMoney(notApplied)}'
          : 'Принято полностью: ${formatMoney(applied)}'),
    ));
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Text(text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      );
}

// ── Поставщики ──────────────────────────────────────────────────────────
class _SuppliersTab extends ConsumerWidget {
  const _SuppliersTab({required this.includePaid, required this.query});
  final bool includePaid;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suppliers = ref.watch(supplierDebtsProvider(includePaid));
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: suppliers.when(
        skipLoadingOnReload: true,
          loading: () => const ListSkeleton(),
        error: (err, _) => _ErrorState(
          error: '$err',
          onRetry: () => ref.invalidate(supplierDebtsProvider(includePaid)),
        ),
        data: (list) {
          final filtered = _apply(list, query);
          if (filtered.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Нет долгов поставщикам',
                    style: AppTextStyles.bodyMuted),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final s = filtered[i];
              return Card(
                child: InkWell(
                  onTap: s.supplierId == null
                      ? null
                      : () =>
                          _openSupplierCard(context, s.supplierId!),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 260,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.name,
                                  style: AppTextStyles.h3,
                                  overflow: TextOverflow.ellipsis),
                              if ((s.phone ?? '').isNotEmpty)
                                Text(s.phone!,
                                    style: AppTextStyles.caption),
                            ],
                          ),
                        ),
                        _chip('Долг: ${formatMoney(s.remaining)}',
                            s.hasUnpaid
                                ? AppColors.danger
                                : AppColors.success),
                        _chip('Счетов: ${s.invoicesCount}',
                            AppColors.textSecondary),
                        if (s.lastInvoiceAt != null)
                          _chip(_fmtDate(s.lastInvoiceAt!),
                              AppColors.textMuted),
                        if (s.supplierId != null)
                          FilledButton.icon(
                            onPressed: () => _openSupplierCard(
                                context, s.supplierId!),
                            icon: const Icon(Icons.folder_open_outlined,
                                size: 18),
                            label: const Text('Карточка'),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  List<SupplierDebtAgg> _apply(List<SupplierDebtAgg> src, String q) {
    if (q.isEmpty) return src;
    final ql = q.toLowerCase();
    return src
        .where((c) =>
            c.name.toLowerCase().contains(ql) ||
            (c.phone?.toLowerCase().contains(ql) ?? false))
        .toList();
  }

  Future<void> _openSupplierCard(BuildContext context, int id) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SupplierDebtCardScreen(supplierId: id),
    ));
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Text(text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      );
}

class SupplierDebtCardScreen extends ConsumerWidget {
  const SupplierDebtCardScreen({super.key, required this.supplierId});
  final int supplierId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = ref.watch(supplierCardProvider(supplierId));
    return Scaffold(
      appBar: AppBar(title: const Text('Карточка поставщика')),
      body: card.when(
        skipLoadingOnReload: true,
          loading: () => const ListSkeleton(),
        error: (err, _) => _ErrorState(
          error: '$err',
          onRetry: () => ref.invalidate(supplierCardProvider(supplierId)),
        ),
        data: (c) => _CardBody(
          header: _cardHeader(context, ref, c),
          unpaidTitle: 'Непогашенные счета',
          unpaidItems: c.invoices.where((i) => !i.isPaid).toList(),
          paidItems: c.invoices.where((i) => i.isPaid).toList(),
          payments: c.payments,
          buildDebtTile: (inv) =>
              _invoiceTile(context, ref, c, inv as SupplierInvoice),
        ),
      ),
    );
  }

  Widget _cardHeader(BuildContext context, WidgetRef ref, SupplierCard c) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.name, style: AppTextStyles.h2),
            if ((c.phone ?? '').isNotEmpty)
              Text(c.phone!, style: AppTextStyles.bodyMuted),
            if ((c.note ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(c.note!, style: AppTextStyles.caption),
              ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _chip('Всего: ${formatMoney(c.totalAmount)}', AppColors.info),
              _chip('Оплачено: ${formatMoney(c.totalPaid)}',
                  AppColors.textSecondary),
              _chip('Остаток: ${formatMoney(c.remaining)}',
                  c.remaining > 0 ? AppColors.danger : AppColors.success),
              _chip('${c.unpaidCount} из ${c.invoicesCount} счетов',
                  AppColors.textMuted),
            ]),
            const SizedBox(height: 12),
            if (c.remaining > 0)
              FilledButton.icon(
                onPressed: () => _payFifo(context, ref, c),
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Погасить общую сумму (FIFO)'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _invoiceTile(BuildContext context, WidgetRef ref, SupplierCard card,
      SupplierInvoice inv) {
    final summary = Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 240,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  inv.invoiceNumber != null
                      ? 'Счёт №${inv.invoiceNumber}'
                      : 'Счёт #${inv.id}',
                  style: AppTextStyles.h3),
              if (inv.createdAt != null)
                Text(_fmtDate(inv.createdAt!), style: AppTextStyles.caption),
              if ((inv.note ?? '').isNotEmpty)
                Text(inv.note!, style: AppTextStyles.caption),
            ],
          ),
        ),
        _chip('Сумма: ${formatMoney(inv.amount)}', AppColors.textSecondary),
        _chip('Оплачено: ${formatMoney(inv.paidAmount)}', AppColors.info),
        _chip('Остаток: ${formatMoney(inv.remaining)}',
            inv.isPaid ? AppColors.success : AppColors.danger),
        if (!inv.isPaid)
          OutlinedButton.icon(
            onPressed: () => _payOne(context, ref, card, inv),
            icon: const Icon(Icons.payments_outlined, size: 18),
            label: const Text('Оплатить'),
          ),
      ],
    );
    if (inv.receipts.isEmpty) {
      return Card(
          child: Padding(
              padding: const EdgeInsets.all(14), child: summary));
    }
    return Card(
      clipBehavior: Clip.hardEdge,
      child: Theme(
        data: Theme.of(context)
            .copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          childrenPadding:
              const EdgeInsets.fromLTRB(14, 0, 14, 14),
          title: summary,
          children: [
            const Divider(height: 1),
            const SizedBox(height: 6),
            const Text('Состав счёта',
                style: AppTextStyles.h3),
            const SizedBox(height: 6),
            Table(
              columnWidths: const {
                0: FlexColumnWidth(3),
                1: FlexColumnWidth(1),
                2: FlexColumnWidth(1),
                3: FlexColumnWidth(1),
              },
              defaultVerticalAlignment:
                  TableCellVerticalAlignment.middle,
              children: [
                const TableRow(children: [
                  _TableHead('Товар'),
                  _TableHead('Кол-во'),
                  _TableHead('Цена'),
                  _TableHead('Итого'),
                ]),
                ...inv.receipts.map((r) => TableRow(children: [
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(vertical: 4),
                        child: Text(r.stockItemName),
                      ),
                      Text(r.quantity.toStringAsFixed(2),
                          style: AppTextStyles.bodyMuted),
                      Text(formatMoney(r.pricePerUnit),
                          style: AppTextStyles.bodyMuted),
                      Text(formatMoney(r.total),
                          style: AppTextStyles.body
                              .copyWith(fontWeight: FontWeight.w600)),
                    ])),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _payOne(BuildContext context, WidgetRef ref, SupplierCard card,
      SupplierInvoice inv) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await showAdaptiveSheet<_PayResult>(
      context,
      builder: (_) => _PayDialog(
        title: 'Оплата счёта',
        maxAmount: inv.remaining,
        onSubmit: (r) => ref.read(debtsApiProvider).paySupplierInvoice(inv.id,
            amount: r.amount, method: r.method, note: r.note),
      ),
    );
    if (result == null) return;
    await Future<void>.delayed(const Duration(milliseconds: 280));
    ref.invalidate(supplierCardProvider(card.id));
    ref.invalidate(debtsSummaryProvider);
    ref.invalidate(supplierDebtsProvider(false));
    ref.invalidate(supplierDebtsProvider(true));
    final extra = result.extra ?? const <String, dynamic>{};
    final remaining = (extra['remaining'] as num?)?.toDouble() ?? 0.0;
    final isPaid = extra['is_paid'] == true || remaining <= 0;
    messenger.showSnackBar(SnackBar(
      content: Text(isPaid
          ? 'Счёт полностью оплачен'
          : 'Принято ${formatMoney(result.amount)}. Остаток: ${formatMoney(remaining)}'),
    ));
  }

  Future<void> _payFifo(
      BuildContext context, WidgetRef ref, SupplierCard c) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await showAdaptiveSheet<_PayResult>(
      context,
      builder: (_) => _PayDialog(
        title: 'Погашение (FIFO)',
        maxAmount: c.remaining,
        subtitle:
            'Сумма распределится от старых счетов к новым автоматически.',
        onSubmit: (r) => ref.read(debtsApiProvider).paySupplierTotalFifo(c.id,
            amount: r.amount, method: r.method, note: r.note),
      ),
    );
    if (result == null) return;
    await Future<void>.delayed(const Duration(milliseconds: 280));
    ref.invalidate(supplierCardProvider(c.id));
    ref.invalidate(debtsSummaryProvider);
    ref.invalidate(supplierDebtsProvider(false));
    ref.invalidate(supplierDebtsProvider(true));
    final extra = result.extra ?? const <String, dynamic>{};
    final applied = (extra['applied'] as num?)?.toDouble() ?? 0;
    final notApplied = (extra['not_applied'] as num?)?.toDouble() ?? 0;
    messenger.showSnackBar(SnackBar(
      content: Text(notApplied > 0
          ? 'Принято: ${formatMoney(applied)}. Остаток: ${formatMoney(notApplied)}'
          : 'Принято полностью: ${formatMoney(applied)}'),
    ));
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Text(text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      );
}

// ── Прочие долги (расходы в долг) ───────────────────────────────────────
class _ExpenseDebtsTab extends ConsumerWidget {
  const _ExpenseDebtsTab({required this.query});
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(expenseDebtsProvider);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: items.when(
        skipLoadingOnReload: true,
          loading: () => const ListSkeleton(),
        error: (err, _) => _ErrorState(
          error: '$err',
          onRetry: () => ref.invalidate(expenseDebtsProvider),
        ),
        data: (list) {
          final q = query.toLowerCase();
          final filtered = q.isEmpty
              ? list
              : list
                  .where((e) =>
                      e.title.toLowerCase().contains(q) ||
                      (e.supplier?.toLowerCase().contains(q) ?? false))
                  .toList();
          if (filtered.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Нет прочих долгов',
                    style: AppTextStyles.bodyMuted),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final e = filtered[i];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 260,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.title, style: AppTextStyles.h3),
                            if ((e.supplier ?? '').isNotEmpty)
                              Text(e.supplier!,
                                  style: AppTextStyles.caption),
                          ],
                        ),
                      ),
                      _chip('Сумма: ${formatMoney(e.amount)}',
                          AppColors.textSecondary),
                      _chip('Оплачено: ${formatMoney(e.paidAmount)}',
                          AppColors.info),
                      _chip('Остаток: ${formatMoney(e.remaining)}',
                          AppColors.danger),
                      OutlinedButton.icon(
                        onPressed: () => _pay(context, ref, e),
                        icon: const Icon(Icons.payments_outlined, size: 18),
                        label: const Text('Оплатить'),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _pay(
      BuildContext context, WidgetRef ref, ExpenseDebt e) async {
    final messenger = ScaffoldMessenger.of(context);
    final r = await showAdaptiveSheet<_PayResult>(
      context,
      builder: (_) => _PayDialog(
        title: 'Оплата: ${e.title}',
        maxAmount: e.remaining,
        onSubmit: (p) => ref.read(debtsApiProvider).payExpenseDebt(e.id,
            amount: p.amount, method: p.method, note: p.note),
      ),
    );
    if (r == null) return;
    await Future<void>.delayed(const Duration(milliseconds: 280));
    ref.invalidate(expenseDebtsProvider);
    ref.invalidate(debtsSummaryProvider);
    final extra = r.extra ?? const <String, dynamic>{};
    final remaining = (extra['remaining'] as num?)?.toDouble() ?? 0.0;
    final isPaid = extra['is_paid'] == true || remaining <= 0;
    messenger.showSnackBar(SnackBar(
      content: Text(isPaid
          ? 'Долг полностью погашен'
          : 'Принято ${formatMoney(r.amount)}. Остаток: ${formatMoney(remaining)}'),
    ));
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Text(text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      );
}

// ── Общий каркас карточки (клиент/поставщик) ─────────────────────────────
class _CardBody extends StatelessWidget {
  const _CardBody({
    required this.header,
    required this.unpaidTitle,
    required this.unpaidItems,
    required this.paidItems,
    required this.payments,
    required this.buildDebtTile,
  });

  final Widget header;
  final String unpaidTitle;
  final List<Object> unpaidItems;
  final List<Object> paidItems;
  final List<DebtPayment> payments;
  final Widget Function(Object item) buildDebtTile;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        header,
        const SizedBox(height: 16),
        Text(unpaidTitle, style: AppTextStyles.h3),
        const SizedBox(height: 8),
        if (unpaidItems.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('Нет непогашенных', style: AppTextStyles.bodyMuted),
          )
        else
          ...unpaidItems.map((it) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: buildDebtTile(it),
              )),
        if (paidItems.isNotEmpty) ...[
          const SizedBox(height: 12),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text('Погашенные (${paidItems.length})',
                style: AppTextStyles.h3),
            children: paidItems
                .map((it) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: buildDebtTile(it),
                    ))
                .toList(),
          ),
        ],
        const SizedBox(height: 16),
        const Text('Журнал платежей', style: AppTextStyles.h3),
        const SizedBox(height: 8),
        if (payments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('Платежей пока нет', style: AppTextStyles.bodyMuted),
          )
        else
          ...payments.map((p) => Card(
                child: ListTile(
                  leading: const Icon(Icons.payments_outlined),
                  title: Text(
                      '${formatMoney(p.amount)} · ${_methodLabel(p.method)}'),
                  subtitle: Text([
                    if (p.createdAt != null) _fmtDateTime(p.createdAt!),
                    if ((p.paidBy ?? '').isNotEmpty) p.paidBy!,
                    if ((p.note ?? '').isNotEmpty) p.note!,
                  ].join(' · ')),
                ),
              )),
      ],
    );
  }
}

// ── Диалог оплаты ────────────────────────────────────────────────────────
class _PayResult {
  const _PayResult(
      {required this.amount,
      required this.method,
      this.note,
      this.extra});
  final double amount;
  final String method;
  final String? note;

  /// Данные, возвращённые сервером после успешной оплаты
  /// (например, applied/not_applied при FIFO-погашении).
  final Map<String, dynamic>? extra;
}

/// Подпись обработчика оплаты. Если возвращает Future — диалог показывает
/// прогресс-индикатор и блокирует повторный клик, пока запрос не завершится.
/// Если колбэк бросил исключение — диалог остаётся открытым, показывает
/// ошибку и даёт повторить.
typedef _PayOnSubmit = Future<Object?> Function(_PayResult draft);

class _PayDialog extends StatefulWidget {
  const _PayDialog({
    required this.title,
    required this.maxAmount,
    required this.onSubmit,
    this.subtitle,
  });

  final String title;
  final double maxAmount;
  final String? subtitle;
  final _PayOnSubmit onSubmit;

  @override
  State<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends State<_PayDialog> {
  late final TextEditingController _amount;
  final _note = TextEditingController();
  String _method = 'cash';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amount =
        TextEditingController(text: widget.maxAmount.toStringAsFixed(2));
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final amount = double.tryParse(_amount.text.replaceAll(',', '.')) ?? 0;
    if (amount <= 0) {
      setState(() => _error = 'Введите сумму больше 0');
      return;
    }
    final draft = _PayResult(
      amount: amount,
      method: _method,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final extra = await widget.onSubmit(draft);
      if (!mounted) return;
      Navigator.of(context).pop(_PayResult(
        amount: draft.amount,
        method: draft.method,
        note: draft.note,
        extra: extra is Map<String, dynamic> ? extra : null,
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: Text(widget.title, style: AppTextStyles.h2)),
              IconButton(
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ]),
            if ((widget.subtitle ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(widget.subtitle!, style: AppTextStyles.bodyMuted),
            ],
            const SizedBox(height: 12),
            Text('Максимум: ${formatMoney(widget.maxAmount)}',
                style: AppTextStyles.caption),
            const SizedBox(height: 8),
            TextField(
              controller: _amount,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: 'Сумма'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _method,
              decoration: const InputDecoration(labelText: 'Метод оплаты'),
              isDense: true,
              items: const [
                DropdownMenuItem(value: 'cash', child: Text('Наличные')),
                DropdownMenuItem(value: 'card', child: Text('Карта')),
                DropdownMenuItem(value: 'transfer', child: Text('Перевод')),
              ],
              onChanged: _busy
                  ? null
                  : (v) => setState(() => _method = v ?? 'cash'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: 'Комментарий'),
              maxLines: 2,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  style: const TextStyle(color: AppColors.danger)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Провести оплату'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Общие утилиты ────────────────────────────────────────────────────────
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

String _fmtDate(DateTime dt) => DateFormat('dd.MM.yyyy').format(dt);
String _fmtDateTime(DateTime dt) => DateFormat('dd.MM.yyyy HH:mm').format(dt);

String _methodLabel(String m) {
  switch (m) {
    case 'cash':
      return 'Наличные';
    case 'card':
      return 'Карта';
    case 'transfer':
      return 'Перевод';
    default:
      return m;
  }
}

class _TableHead extends StatelessWidget {
  const _TableHead(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text,
            style: AppTextStyles.caption.copyWith(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w700)),
      );
}

/// Диалог «Состав заказа» — показывает позиции заказа, связанного с долгом
/// клиента (портирует PyQt-попап «Детали чека»).
class _OrderItemsDialog extends ConsumerStatefulWidget {
  const _OrderItemsDialog({required this.orderId});
  final int orderId;

  @override
  ConsumerState<_OrderItemsDialog> createState() => _OrderItemsDialogState();
}

class _OrderItemsDialogState extends ConsumerState<_OrderItemsDialog> {
  late final Future<OrderDTO> _future =
      ref.read(ordersApiProvider).byId(widget.orderId);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 560, maxHeight: 600),
        child: FutureBuilder<OrderDTO>(
          future: _future,
          builder: (_, snap) {
            return Column(
              children: [
                AppBar(
                  title: Text(snap.hasData
                      ? 'Заказ №${snap.data!.orderNumber}'
                      : 'Заказ'),
                  automaticallyImplyLeading: false,
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                Expanded(
                  child: Builder(builder: (_) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(
                          child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return Center(
                          child: Text('${snap.error}',
                              style: AppTextStyles.bodyMuted));
                    }
                    final order = snap.data!;
                    final items = order.items
                        .where((i) => !i.isCancelled)
                        .toList();
                    if (items.isEmpty) {
                      return const Center(
                          child: Text('Заказ пустой',
                              style: AppTextStyles.bodyMuted));
                    }
                    final total = items.fold<double>(
                        0, (s, i) => s + i.price * i.quantity);
                    return Column(children: [
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final it = items[i];
                            return ListTile(
                              dense: true,
                              title: Text(it.name),
                              subtitle: Text(
                                  '${it.quantity} × ${formatMoney(it.price)}'),
                              trailing: Text(
                                  formatMoney(it.price * it.quantity),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary)),
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        child: Row(
                          children: [
                            const Text('Итого:',
                                style: AppTextStyles.body),
                            const Spacer(),
                            Text(formatMoney(total),
                                style: AppTextStyles.h3
                                    .copyWith(color: AppColors.primary)),
                          ],
                        ),
                      ),
                    ]);
                  }),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
