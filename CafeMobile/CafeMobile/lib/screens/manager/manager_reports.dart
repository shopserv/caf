import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/expenses_api.dart';
import '../../core/api/reports_api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/error_view.dart';

class ManagerReportsScreen extends ConsumerStatefulWidget {
  const ManagerReportsScreen({super.key});

  @override
  ConsumerState<ManagerReportsScreen> createState() =>
      _ManagerReportsScreenState();
}

class _ManagerReportsScreenState extends ConsumerState<ManagerReportsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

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
        title: const Text('Отчёты'),
        actions: [
          // «Добавить расход» — повторяет поведение десктопа
          // (`screens/expenses/expenses_screen.dart`). Позволяет
          // менеджеру быстро занести новый расход прямо из отчётов,
          // без перехода в отдельный раздел.
          IconButton(
            tooltip: 'Добавить расход',
            icon: const Icon(Icons.add_card),
            onPressed: () => _openExpenseEditor(context, ref),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(icon: Icon(Icons.today), text: 'День'),
            Tab(
                icon: Icon(Icons.trending_up),
                text: 'Доходы и расходы'),
            Tab(
                icon: Icon(Icons.account_balance),
                text: 'Движение денег'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _DayReport(),
          _PnLReport(),
          _CashflowReport(),
        ],
      ),
    );
  }
}

/// Открыть редактор нового расхода в стиле десктопа. После успешного
/// сохранения инвалидируем все отчёты — чтобы плитки «Расходы за день»
/// и движение денег обновились.
Future<void> _openExpenseEditor(BuildContext context, WidgetRef ref) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _ExpenseEditorSheet(),
  );
  if (saved == true) {
    ref.invalidate(_dayReportProvider);
    ref.invalidate(_pnlProvider);
    ref.invalidate(_cashflowProvider);
  }
}

final _dayReportProvider =
    FutureProvider.autoDispose.family((ref, String date) {
  return ref.watch(reportsApiProvider).day(date: date);
});

final _pnlProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, ({String from, String to})>((ref, p) {
  return ref.watch(reportsApiProvider).pnl(dateFrom: p.from, dateTo: p.to);
});

final _cashflowProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, ({String from, String to})>((ref, p) {
  return ref
      .watch(reportsApiProvider)
      .cashflow(dateFrom: p.from, dateTo: p.to);
});

class _DayReport extends ConsumerStatefulWidget {
  const _DayReport();
  @override
  ConsumerState<_DayReport> createState() => _DayReportState();
}

class _DayReportState extends ConsumerState<_DayReport> {
  DateTime _date = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final fut = ref.watch(_dayReportProvider(isoDate(_date)));
    return Column(
      children: [
        _DateBar(
          label: 'Дата',
          date: _date,
          onChanged: (d) => setState(() => _date = d),
          onRefresh: () => ref.invalidate(_dayReportProvider(isoDate(_date))),
        ),
        Expanded(
          child: fut.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ErrorView(
                error: e,
                onRetry: () =>
                    ref.invalidate(_dayReportProvider(isoDate(_date)))),
            data: (d) => _KvList(d: d),
          ),
        ),
      ],
    );
  }
}

class _PnLReport extends ConsumerStatefulWidget {
  const _PnLReport();
  @override
  ConsumerState<_PnLReport> createState() => _PnLReportState();
}

class _PnLReportState extends ConsumerState<_PnLReport> {
  DateTime _from = DateTime.now().subtract(const Duration(days: 7));
  DateTime _to = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final p = (from: isoDate(_from), to: isoDate(_to));
    final fut = ref.watch(_pnlProvider(p));
    return Column(
      children: [
        _RangeBar(
          from: _from,
          to: _to,
          onChanged: (f, t) => setState(() {
            _from = f;
            _to = t;
          }),
          onRefresh: () => ref.invalidate(_pnlProvider(p)),
        ),
        Expanded(
          child: fut.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ErrorView(
                error: e, onRetry: () => ref.invalidate(_pnlProvider(p))),
            data: (d) => _KvList(d: d),
          ),
        ),
      ],
    );
  }
}

class _CashflowReport extends ConsumerStatefulWidget {
  const _CashflowReport();
  @override
  ConsumerState<_CashflowReport> createState() => _CashflowReportState();
}

class _CashflowReportState extends ConsumerState<_CashflowReport> {
  DateTime _from = DateTime.now().subtract(const Duration(days: 7));
  DateTime _to = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final p = (from: isoDate(_from), to: isoDate(_to));
    final fut = ref.watch(_cashflowProvider(p));
    return Column(
      children: [
        _RangeBar(
          from: _from,
          to: _to,
          onChanged: (f, t) => setState(() {
            _from = f;
            _to = t;
          }),
          onRefresh: () => ref.invalidate(_cashflowProvider(p)),
        ),
        Expanded(
          child: fut.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ErrorView(
                error: e,
                onRetry: () => ref.invalidate(_cashflowProvider(p))),
            data: (d) => _KvList(d: d),
          ),
        ),
      ],
    );
  }
}

/// Универсальный рендер «ключ-значение». Для деньгоподобных значений
/// вызывает `formatMoney`. Для вложенных map/list — разворачивается.
class _KvList extends StatelessWidget {
  const _KvList({required this.d});
  final Map<String, dynamic> d;

  static const _moneyKeys = {
    'revenue', 'total_revenue', 'today_revenue', 'gross_revenue',
    'debt_revenue', 'discounts', 'freebies', 'total_free',
    'cogs', 'gross_profit', 'net_profit',
    'opex', 'opex_expenses', 'salary_expense', 'supplier_payments',
    'owner_withdrawals',
    'cash', 'card', 'transfer',
    'expense', 'expenses', 'total_expenses',
    'cashbox_balance', 'debt_total',
    'income', 'total_income',
    'outflow', 'inflow',
    'total_expense', 'net_cashflow',
    'opening_balance', 'closing_balance',
    'advance', 'bonus', 'penalty', 'salary', 'service_fee',
    'supplier_payment', 'order_income', 'debt_payment', 'free',
    'grand_total', 'total_debt', 'total_discounts', 'avg_check',
    'subtotal', 'total', 'amount', 'service_fee_total',
  };

  // Перевод ключей бэкенда в удобочитаемые русские подписи.
  // Совпадает с бэкендом (`server/routers/report.py`,
  // `server/routers/finance_reports.py`) — все поля этих эндпоинтов
  // получили русскую подпись.
  static const Map<String, String> _keyLabels = {
    // /report/day
    'date': 'Дата',
    'orders_count': 'Заказов (закрытых)',
    'total_orders': 'Всего заказов',
    'active_orders': 'Активных заказов',
    'dine_count': 'Заказы в зале',
    'takeaway_count': 'Заказы навынос',
    'total_revenue': 'Выручка',
    'service_fee_total': 'Сервисный сбор всего',
    'total_debt': 'В долг',
    'total_free': 'Бесплатно (угощения)',
    'total_discounts': 'Скидки',
    'grand_total': 'Итого (выручка + долг)',
    'avg_check': 'Средний чек',
    'cash': 'Наличные',
    'card': 'Карта',
    'transfer': 'Перевод',
    'total_expenses': 'Расходы за день',
    'net_profit': 'Чистая прибыль',
    'by_waiter': 'По официантам',
    'top_dishes': 'Топ блюд',
    'orders': 'Заказы',
    // /finance/pnl
    'gross_revenue': 'Валовая выручка',
    'discounts': 'Скидки',
    'revenue': 'Выручка (после скидок)',
    'debt_revenue': 'Выручка в долг',
    'freebies': 'Угощения (бесплатно)',
    'freebies_count': 'Кол-во угощений',
    'cogs': 'Себестоимость (COGS)',
    'gross_profit': 'Валовая прибыль',
    'opex_expenses': 'Операционные расходы',
    'salary_expense': 'Расходы на ЗП',
    'supplier_payments': 'Выплаты поставщикам',
    'opex': 'Итого OPEX',
    'owner_withdrawals': 'Личные изъятия',
    // /finance/cashflow
    'opening_balance': 'Остаток на начало',
    'total_income': 'Приход всего',
    'total_expense': 'Расход всего',
    'net_cashflow': 'Чистый денежный поток',
    'closing_balance': 'Остаток на конец',
    'income_by_category': 'Приход по категориям',
    'expense_by_category': 'Расход по категориям',
    'transactions': 'Транзакции',
    'period': 'Период',
    'from': 'С',
    'to': 'По',
    // категории FT
    'order_income': 'Оплата заказов',
    'debt_payment': 'Погашение долгов',
    'advance': 'Авансы',
    'bonus': 'Премии',
    'penalty': 'Штрафы',
    'salary': 'Зарплата',
    'supplier_payment': 'Оплата поставщикам',
    'service_fee': 'Сервисный сбор',
    'free': 'Бесплатные',
    // вложенные поля топ-блюд/официанты/заказы
    'name': 'Название',
    'qty': 'Кол-во',
    'sum': 'Сумма',
    'count': 'Кол-во',
    'waiter_id': 'ID официанта',
    'waiter_name': 'Официант',
    'waiter': 'Официант',
    'employee': 'Сотрудник',
    'full_name': 'ФИО',
    'username': 'Логин',
    'phone': 'Телефон',
    'role': 'Роль',
    'tables_served': 'Обслужено столов',
    'id': 'ID',
    'number': 'Номер',
    'table': 'Стол',
    'total': 'Итого',
    'amount': 'Сумма',
    'subtotal': 'Подытог',
    'status': 'Статус',
    'payment': 'Оплата',
    'type': 'Тип',
    'items_count': 'Позиций',
    'created_at': 'Создан',
    'category': 'Категория',
    'comment': 'Комментарий',
    'description': 'Описание',
    'attendance': 'Визиты',
    'closed_at': 'Закрыт',
    'closed_orders': 'Закрытых заказов',
    'details': 'Детали',
    'employee_name': 'Сотрудник',
    'supplier': 'Поставщик',
    'invoice_number': 'Номер накладной',
    'client_name': 'Клиент',
    'order_number': 'Номер заказа',
    'note': 'Примечание',
    'orders_dine': 'Заказы в зале',
    'orders_takeaway': 'Заказы навынос',
    'tables': 'Столы',
    'cooked': 'Приготовлено',
  };

  // Перевод значений-перечислений: бэкенд возвращает status/payment/
  // type/role/category-of-FT строкой, и без перевода они показывались
  // на русском интерфейсе в отчётах в виде «paid», «cash», «dine»,
  // «order_income» и т.п.  Если значение не распознано — возвращаем
  // как есть.
  static const Map<String, Map<String, String>> _valueLabels = {
    'status': {
      'new': 'Новый',
      'cooking': 'Готовится',
      'ready': 'Готов',
      'paid': 'Оплачен',
      'debt': 'В долг',
      'free': 'Бесплатно',
      'cancelled': 'Отменён',
    },
    'payment': {
      'cash': 'Наличные',
      'card': 'Карта',
      'transfer': 'Перевод',
      'free': 'Бесплатно',
    },
    'type': {
      'dine': 'В зале',
      'takeaway': 'Навынос',
      'delivery': 'Доставка',
      'income': 'Приход',
      'expense': 'Расход',
    },
    'role': {
      'admin': 'Администратор',
      'manager': 'Менеджер',
      'waiter': 'Официант',
      'cook': 'Повар',
      'bartender': 'Бармен',
      'cashier': 'Кассир',
    },
    'category': {
      'order_income': 'Оплата заказов',
      'debt_payment': 'Погашение долгов',
      'advance': 'Аванс',
      'bonus': 'Премия',
      'penalty': 'Штраф',
      'salary': 'Зарплата',
      'supplier_payment': 'Оплата поставщику',
      'service_fee': 'Сервисный сбор',
      'free': 'Бесплатно',
      'expense': 'Расход',
      'product': 'Закупка товара',
      'food': 'Еда',
      'drink': 'Напитки',
      'other': 'Прочее',
    },
  };

  static String _t(String key) => _keyLabels[key] ?? key;

  static String _tValue(String key, String value) {
    final m = _valueLabels[key];
    if (m == null) return value;
    return m[value] ?? value;
  }

  @override
  Widget build(BuildContext context) {
    final entries = d.entries.toList();
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: entries.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (ctx, i) {
        final e = entries[i];
        final key = e.key;
        final v = e.value;
        if (v is Map || v is List) {
          return ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.fromLTRB(0, 0, 0, 8),
            title: Text(_t(key),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            children: [
              if (v is List)
                ...v.asMap().entries.map((sub) => _renderListItem(
                    context, '#${sub.key}', sub.value))
              else if (v is Map)
                ...v.entries.map((sub) => Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: _line(context, '${sub.key}', sub.value),
                    )),
            ],
          );
        }
        return _line(context, key, v);
      },
    );
  }

  /// Элемент массива: если это Map — показываем «ламинированную» карточку
  /// с парами ключ-значение (а не Map.toString вида `{name: …, orders: 1}`).
  Widget _renderListItem(BuildContext context, String index, Object? v) {
    if (v is Map) {
      // Выбираем «заголовок»: первое непустое поле из имён или просто строкой.
      final m = v.cast<String, dynamic>();
      String? title;
      for (final k in const [
        'name', 'waiter_name', 'employee', 'full_name', 'category', 'description'
      ]) {
        final val = m[k];
        if (val != null && '$val'.trim().isNotEmpty) {
          title = '$val';
          break;
        }
      }
      // Все остальные поля показываем строками.
      final rows = m.entries
          .where((e) => '${e.value}'.trim().isNotEmpty)
          .where((e) =>
              !(title != null && _matchesTitleKey(e.key, title)))
          .toList();
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        elevation: 0,
        color: Theme.of(context).colorScheme.surfaceContainerHighest
            .withValues(alpha: 0.4),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(index,
                        style: TextStyle(
                          color: Theme.of(context)
                              .colorScheme
                              .onPrimaryContainer,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        )),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title ?? '—',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              if (rows.isNotEmpty) const SizedBox(height: 4),
              for (final r in rows)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: _line(context, r.key, r.value),
                ),
            ],
          ),
        ),
      );
    }
    if (v is List) {
      return ExpansionTile(
        title: Text(index),
        children: [
          for (final e in v.asMap().entries)
            _renderListItem(context, '#${e.key}', e.value),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: _line(context, index, v),
    );
  }

  /// Не дублируем поле, которое уже показано как заголовок карточки.
  bool _matchesTitleKey(String key, String title) {
    return const {
          'name', 'waiter_name', 'employee', 'full_name',
          'category', 'description'
        }.contains(key);
  }

  Widget _line(BuildContext context, String key, Object? v) {
    String text;
    if (v is num && _moneyKeys.contains(key)) {
      text = formatMoney(v);
    } else if (v is num) {
      text = v.toString();
    } else if (v is bool) {
      text = v ? 'Да' : 'Нет';
    } else if (v is String) {
      text = _tValue(key, v);
      if (text.isEmpty) text = '—';
    } else {
      text = '${v ?? "—"}';
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
              child: Text(_t(key), style: AppText.muted(context))),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateBar extends StatelessWidget {
  const _DateBar({
    required this.label,
    required this.date,
    required this.onChanged,
    required this.onRefresh,
  });

  final String label;
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Row(
        children: [
          OutlinedButton.icon(
            onPressed: () async {
              final p = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
              );
              if (p != null) onChanged(p);
            },
            icon: const Icon(Icons.calendar_today),
            label: Text('$label: ${formatDate(date)}'),
          ),
          const Spacer(),
          IconButton(onPressed: onRefresh, icon: const Icon(Icons.refresh)),
        ],
      ),
    );
  }
}

class _RangeBar extends StatelessWidget {
  const _RangeBar({
    required this.from,
    required this.to,
    required this.onChanged,
    required this.onRefresh,
  });

  final DateTime from;
  final DateTime to;
  final void Function(DateTime, DateTime) onChanged;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Row(
        children: [
          OutlinedButton.icon(
            onPressed: () async {
              final p = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
                initialDateRange: DateTimeRange(start: from, end: to),
              );
              if (p != null) onChanged(p.start, p.end);
            },
            icon: const Icon(Icons.calendar_today),
            label: Text('${formatDate(from)} — ${formatDate(to)}'),
          ),
          const Spacer(),
          IconButton(onPressed: onRefresh, icon: const Icon(Icons.refresh)),
        ],
      ),
    );
  }
}

/// Редактор нового расхода — копирует поля десктопного редактора
/// (см. `screens/expenses/expenses_screen.dart`): название, сумма,
/// категория, поставщик, комментарий, признак «личное изъятие».
/// Дату ставим в день открытия экрана — пользователю достаточно
/// быстрой регистрации без даты-пикера.
class _ExpenseEditorSheet extends ConsumerStatefulWidget {
  const _ExpenseEditorSheet();

  @override
  ConsumerState<_ExpenseEditorSheet> createState() =>
      _ExpenseEditorSheetState();
}

class _ExpenseEditorSheetState extends ConsumerState<_ExpenseEditorSheet> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _supplier = TextEditingController();
  final _note = TextEditingController();
  String _category = 'other';
  bool _ownerWithdrawal = false;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _supplier.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Введите название')));
      return;
    }
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Введите сумму')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(expensesApiProvider).create(
            title: _title.text.trim(),
            amount: amount,
            category: _category,
            supplier:
                _supplier.text.trim().isEmpty ? null : _supplier.text.trim(),
            note: _note.text.trim().isEmpty ? null : _note.text.trim(),
            dayDate: isoDate(DateTime.now()),
            ownerWithdrawal: _ownerWithdrawal,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Расход добавлен')));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(expenseCategoriesProvider);
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
              child: Row(children: [
                const Expanded(
                  child: Text('Новый расход',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ]),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(16),
                children: [
                  TextField(
                    controller: _title,
                    decoration:
                        const InputDecoration(labelText: 'Название'),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _amount,
                        decoration:
                            const InputDecoration(labelText: 'Сумма'),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,]')),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: categoriesAsync.when(
                        skipLoadingOnReload: true,
                        loading: () => const SizedBox(height: 40),
                        error: (_, __) => const TextField(
                          decoration: InputDecoration(labelText: 'Категория'),
                          enabled: false,
                        ),
                        data: (cats) {
                          if (cats.isEmpty) {
                            return const TextField(
                              decoration:
                                  InputDecoration(labelText: 'Категория'),
                              enabled: false,
                            );
                          }
                          final values = cats.map((c) => c.key).toSet();
                          if (!values.contains(_category)) {
                            _category = cats.first.key;
                          }
                          return DropdownButtonFormField<String>(
                            value: _category,
                            decoration: const InputDecoration(
                                labelText: 'Категория'),
                            isDense: true,
                            items: cats
                                .map((c) => DropdownMenuItem(
                                    value: c.key, child: Text(c.name)))
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _category = v ?? _category),
                          );
                        },
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _supplier,
                    decoration:
                        const InputDecoration(labelText: 'Поставщик'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _note,
                    decoration:
                        const InputDecoration(labelText: 'Комментарий'),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    value: _ownerWithdrawal,
                    onChanged: (v) =>
                        setState(() => _ownerWithdrawal = v),
                    title: const Text('Личное изъятие владельца'),
                    subtitle: const Text(
                        'Не учитывается в операционных расходах / P&L'),
                    contentPadding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child:
                                CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Сохранить'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
