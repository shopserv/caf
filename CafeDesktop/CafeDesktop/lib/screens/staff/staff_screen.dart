import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/staff_api.dart';
import '../../core/layout.dart';
import '../../core/models/models.dart';
import '../../core/providers/staff_providers.dart';
import '../../core/theme.dart';
import '../../widgets/password_field.dart';
import '../../widgets/search_field.dart';
import '../../widgets/skeleton.dart';

/// Группа прав доступа: заголовок секции + список прав внутри.
class _PermGroup {
  const _PermGroup(this.title, this.items);
  final String title;
  final List<(String, String)> items;
}

/// Полный список прав, сгруппированный по смыслу. Порядок
/// групп/пунктов — тот, в котором рисуется форма создания сотрудника.
const List<_PermGroup> _permGroups = [
  _PermGroup('Общее', [
    ('dashboard', 'Дашборд'),
    ('tables', 'Столы'),
    ('menu', 'Меню'),
  ]),
  _PermGroup('Заказы', [
    ('orders_view', 'Просмотр заказов'),
    ('orders_view_all', 'Все заказы (не только свои)'),
    ('orders_create', 'Создание заказа'),
    ('orders_edit', 'Редактирование заказа'),
    ('orders_close', 'Закрытие заказа'),
    ('promotions', 'Акции и скидки'),
  ]),
  _PermGroup('Касса', [
    ('cashbox_open', 'Открытие кассы'),
    ('cashbox_close', 'Закрытие кассы'),
    ('waiter_report_view', 'Мини-отчёт официанта'),
  ]),
  _PermGroup('Финансы и отчёты', [
    ('report', 'Отчёт за день'),
    ('analytics', 'Аналитика'),
    ('debts', 'Долги'),
    ('expenses_view', 'Просмотр расходов'),
    ('expenses_create', 'Создание расходов'),
  ]),
  _PermGroup('Склад и калькуляция', [
    ('stock', 'Склад'),
    ('calc', 'Калькуляция'),
  ]),
  _PermGroup('Администрирование', [
    ('staff', 'Персонал'),
    ('settings', 'Настройки'),
  ]),
];

/// Все права «одним списком» — для режимов «Все / Очистить» и маппинга
/// роли admin → полный набор.
List<(String, String)> get _allPerms =>
    [for (final g in _permGroups) ...g.items];

class StaffScreen extends ConsumerStatefulWidget {
  const StaffScreen({super.key});

  @override
  ConsumerState<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends ConsumerState<StaffScreen> {
  bool _showInactive = false;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(employeesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Сотрудники'),
        actions: [
          IconButton(
            tooltip: 'Обновить',
            onPressed: () => ref.invalidate(employeesProvider),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Должности',
            onPressed: () => _openPositions(context),
            icon: const Icon(Icons.work_outline),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context, null),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Новый сотрудник'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 320,
                  child: SearchField(
                    hint: 'Поиск по имени или логину',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                FilterChip(
                  label: const Text('Показать неактивных'),
                  selected: _showInactive,
                  onSelected: (v) => setState(() => _showInactive = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: async.when(
                skipLoadingOnReload: true,
          loading: () => const ListSkeleton(),
                error: (err, _) => _ErrorState(
                  error: '$err',
                  onRetry: () => ref.invalidate(employeesProvider),
                ),
                data: (list) => _employeesList(list),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _employeesList(List<Employee> all) {
    final q = _query.toLowerCase();
    final filtered = all.where((e) {
      if (!_showInactive && !e.isActive) return false;
      if (q.isEmpty) return true;
      return e.fullName.toLowerCase().contains(q) ||
          (e.username ?? '').toLowerCase().contains(q);
    }).toList();

    if (filtered.isEmpty) {
      return const Center(
        child: Text('Сотрудники не найдены', style: AppTextStyles.bodyMuted),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
      itemCount: filtered.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _EmployeeTile(
        employee: filtered[i],
        onTap: () => _openDashboard(context, filtered[i]),
        onEdit: () => _openEditor(context, filtered[i]),
        onResetPassword: filtered[i].hasAccount
            ? () => _resetPassword(filtered[i])
            : null,
        onDailyReport: () => _openDailyReport(context, filtered[i]),
        onDeactivate: filtered[i].isActive
            ? () => _deactivate(filtered[i])
            : null,
      ),
    );
  }

  Future<void> _openDashboard(BuildContext context, Employee e) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => EmployeeDashboardScreen(employee: e),
    ));
    // возможно провели выплату — рефрешим список
    ref.invalidate(employeesProvider);
  }

  Future<void> _openEditor(BuildContext context, Employee? e) async {
    final changed = await showAdaptiveSheet<bool>(
      context,
      builder: (ctx) => _EmployeeEditor(employee: e),
    );
    if (changed == true) ref.invalidate(employeesProvider);
  }

  Future<void> _openPositions(BuildContext context) async {
    await showAdaptiveSheet<void>(
      context,
      builder: (_) => const _PositionsSheet(),
    );
  }

  Future<void> _deactivate(Employee e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Деактивировать сотрудника?'),
        content: Text(
            '«${e.fullName}» больше не будет появляться в активных списках.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Деактивировать')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(staffApiProvider).deactivate(e.id);
      if (!mounted) return;
      ref.invalidate(employeesProvider);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('«${e.fullName}» деактивирован')));
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $err')));
    }
  }

  Future<void> _resetPassword(Employee e) async {
    final controller = TextEditingController();
    final newPwd = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Сброс пароля · ${e.fullName}'),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Введите новый пароль для этого сотрудника. '
                'Старый пароль не требуется.',
                style: AppTextStyles.bodyMuted,
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: controller,
                autofocus: true,
                label: 'Новый пароль',
                prefixIcon: const Icon(Icons.vpn_key_outlined),
                onSubmitted: (v) => Navigator.of(context).pop(v),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, null),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(context, controller.text),
              child: const Text('Сбросить')),
        ],
      ),
    );
    if (newPwd == null || newPwd.trim().length < 4) {
      if (newPwd != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Пароль должен быть не короче 4 символов')));
      }
      return;
    }
    try {
      await ref.read(staffApiProvider).resetPassword(e.id, newPwd.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Пароль «${e.fullName}» обновлён')),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $err')));
    }
  }

  Future<void> _openDailyReport(BuildContext context, Employee e) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _DailyReportDialog(employee: e),
    );
  }
}

// ── Плитка сотрудника ─────────────────────────────────────────
class _EmployeeTile extends StatelessWidget {
  const _EmployeeTile({
    required this.employee,
    required this.onTap,
    required this.onEdit,
    required this.onDailyReport,
    this.onResetPassword,
    this.onDeactivate,
  });

  final Employee employee;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDailyReport;
  final VoidCallback? onResetPassword;
  final VoidCallback? onDeactivate;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                child: Text(
                  employee.fullName.isNotEmpty
                      ? employee.fullName[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, color: AppColors.primary),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(employee.fullName,
                            style: AppTextStyles.body.copyWith(
                                fontWeight: FontWeight.w600)),
                      ),
                      if (!employee.isActive)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.textMuted
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text('Неактивен',
                              style: AppTextStyles.caption),
                        ),
                    ]),
                    const SizedBox(height: 4),
                    Text(
                      [
                        _roleLabel(employee.role),
                        if ((employee.positionName ?? '').isNotEmpty)
                          employee.positionName!,
                        if ((employee.phone ?? '').isNotEmpty) employee.phone!,
                      ].join(' · '),
                      style: AppTextStyles.bodyMuted,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  switch (v) {
                    case 'edit':
                      onEdit();
                      break;
                    case 'daily_report':
                      onDailyReport();
                      break;
                    case 'reset_password':
                      onResetPassword?.call();
                      break;
                    case 'deactivate':
                      onDeactivate?.call();
                      break;
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                      value: 'edit', child: Text('Редактировать')),
                  const PopupMenuItem(
                      value: 'daily_report',
                      child: Text('📊 Отчёт по дням')),
                  if (onResetPassword != null)
                    const PopupMenuItem(
                        value: 'reset_password',
                        child: Text('🔑 Сбросить пароль')),
                  if (onDeactivate != null)
                    const PopupMenuItem(
                        value: 'deactivate',
                        child: Text('Деактивировать')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Редактор сотрудника ───────────────────────────────────────
class _EmployeeEditor extends ConsumerStatefulWidget {
  const _EmployeeEditor({this.employee});
  final Employee? employee;

  @override
  ConsumerState<_EmployeeEditor> createState() => _EmployeeEditorState();
}

class _EmployeeEditorState extends ConsumerState<_EmployeeEditor> {
  late final TextEditingController _fullName;
  late final TextEditingController _username;
  late final TextEditingController _phone;
  late final TextEditingController _password;
  late final TextEditingController _shiftStart;
  late final TextEditingController _shiftEnd;
  late String _role;
  String? _payoutType;
  int? _positionId;
  bool _hasAccount = true;
  late Set<int> _workDays;
  late List<SalaryComponent> _components;
  late Set<String> _perms;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.employee;
    _fullName = TextEditingController(text: e?.fullName ?? '');
    _username = TextEditingController(text: e?.username ?? '');
    _phone = TextEditingController(text: e?.phone ?? '');
    _password = TextEditingController();
    _shiftStart = TextEditingController(text: e?.shiftStart ?? '');
    _shiftEnd = TextEditingController(text: e?.shiftEnd ?? '');
    _role = e?.role ?? 'waiter';
    _payoutType = e?.payoutType;
    _positionId = e?.positionId;
    _hasAccount = e?.hasAccount ?? true;
    _workDays = {...(e?.workDays ?? const <int>[1, 2, 3, 4, 5])};
    _components = [...(e?.salaryComponents ?? const [])];
    _perms = {...(e?.permissions ?? const <String>[])};
  }

  @override
  void dispose() {
    for (final c in [_fullName, _username, _phone, _password, _shiftStart, _shiftEnd]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final positions = ref.watch(positionsProvider);
    return Padding(
      padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.employee == null ? 'Новый сотрудник' : 'Редактирование',
                style: AppTextStyles.h3),
            const SizedBox(height: 12),
            TextField(
              controller: _fullName,
              decoration: const InputDecoration(
                  labelText: 'ФИО', prefixIcon: Icon(Icons.badge_outlined)),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _phone,
                  decoration: const InputDecoration(
                      labelText: 'Телефон',
                      prefixIcon: Icon(Icons.phone_outlined)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _role,
                  decoration:
                      const InputDecoration(labelText: 'Роль'),
                  items: const [
                    DropdownMenuItem(value: 'admin', child: Text('Админ')),
                    DropdownMenuItem(value: 'manager', child: Text('Менеджер')),
                    DropdownMenuItem(value: 'waiter', child: Text('Официант')),
                    DropdownMenuItem(value: 'other', child: Text('Прочие')),
                  ],
                  onChanged: (v) => setState(() => _role = v ?? 'waiter'),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            positions.when(
              skipLoadingOnReload: true,
          loading: () => const Skeleton(height: 40),
              error: (_, __) => const SizedBox.shrink(),
              data: (pos) => Row(children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    value: pos.any((p) => p.id == _positionId) ? _positionId : null,
                    decoration: const InputDecoration(
                        labelText: 'Должность (необязательно)'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('— нет —')),
                      ...pos.map((p) => DropdownMenuItem(
                          value: p.id, child: Text(p.name))),
                    ],
                    onChanged: (v) => setState(() => _positionId = v),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Добавить должность',
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: () async {
                    final name = await _promptPositionName(context);
                    if (name == null || name.trim().isEmpty) return;
                    try {
                      final created = await ref
                          .read(staffApiProvider)
                          .createPosition(name.trim());
                      ref.invalidate(positionsProvider);
                      setState(() => _positionId = created.id);
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Ошибка: $e')),
                        );
                      }
                    }
                  },
                ),
              ]),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Есть аккаунт (логин/пароль)'),
              value: _hasAccount,
              onChanged: (v) => setState(() => _hasAccount = v),
            ),
            if (_hasAccount) ...[
              const SizedBox(height: 4),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _username,
                    decoration: const InputDecoration(labelText: 'Логин'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PasswordField(
                    controller: _password,
                    label: widget.employee == null
                        ? 'Пароль'
                        : 'Новый пароль (если нужно)',
                    prefixIcon: null,
                  ),
                ),
              ]),
            ],
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _shiftStart,
                  decoration: const InputDecoration(
                      labelText: 'Начало смены', hintText: '09:00'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _shiftEnd,
                  decoration: const InputDecoration(
                      labelText: 'Конец смены', hintText: '21:00'),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            const Text('Рабочие дни', style: AppTextStyles.caption),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: List.generate(7, (i) {
                final d = i + 1;
                const labels = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
                return FilterChip(
                  label: Text(labels[i]),
                  selected: _workDays.contains(d),
                  onSelected: (v) => setState(() {
                    if (v) {
                      _workDays.add(d);
                    } else {
                      _workDays.remove(d);
                    }
                  }),
                );
              }),
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Доступ к разделам', style: AppTextStyles.h3),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  TextButton(
                    onPressed: _role == 'admin'
                        ? null
                        : () => setState(() => _perms
                          ..clear()
                          ..addAll(_allPerms.map((p) => p.$1))),
                    child: const Text('Все'),
                  ),
                  TextButton(
                    onPressed: _role == 'admin'
                        ? null
                        : () => setState(() => _perms.clear()),
                    child: const Text('Очистить'),
                  ),
                ]),
              ],
            ),
            if (_role == 'admin')
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: Text(
                    'Администратор имеет доступ ко всем разделам по умолчанию.',
                    style: AppTextStyles.caption),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final g in _permGroups) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 6),
                      child: Text(
                        g.title.toUpperCase(),
                        style: AppTextStyles.caption.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textMuted,
                            letterSpacing: 0.5),
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final p in g.items)
                          FilterChip(
                            label: Text(p.$2),
                            selected: _perms.contains(p.$1),
                            onSelected: (v) => setState(() {
                              if (v) {
                                _perms.add(p.$1);
                              } else {
                                _perms.remove(p.$1);
                              }
                            }),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            const Text('Зарплата', style: AppTextStyles.h3),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              value: _payoutType,
              decoration:
                  const InputDecoration(labelText: 'Период начисления'),
              items: const [
                DropdownMenuItem(value: null, child: Text('— не указан —')),
                DropdownMenuItem(
                    value: 'hourly', child: Text('Почасовая')),
                DropdownMenuItem(
                    value: 'daily', child: Text('Ежедневно')),
                DropdownMenuItem(
                    value: 'weekly', child: Text('Каждую неделю')),
                DropdownMenuItem(
                    value: 'every_10_days',
                    child: Text('Каждые 10 дней')),
                DropdownMenuItem(
                    value: 'monthly', child: Text('Ежемесячно')),
                DropdownMenuItem(
                    value: 'percent', child: Text('Процент от продаж')),
                DropdownMenuItem(
                    value: 'mixed', child: Text('Смешанная')),
              ],
              onChanged: (v) => setState(() => _payoutType = v),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _components.length; i++)
              _componentRow(i, _components[i]),
            OutlinedButton.icon(
              onPressed: () => setState(() => _components.add(
                  const SalaryComponent(componentType: 'fixed', value: 0))),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Добавить компонент'),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  child: const Text('Отмена'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Сохранение…' : 'Сохранить'),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _componentRow(int index, SalaryComponent c) {
    final valueCtl =
        TextEditingController(text: c.value.toStringAsFixed(0));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<String>(
            value: c.componentType,
            isDense: true,
            decoration: const InputDecoration(labelText: 'Компонент'),
            items: const [
              DropdownMenuItem(value: 'fixed', child: Text('Фикс. оклад')),
              DropdownMenuItem(
                  value: 'sales_percent', child: Text('% от продаж')),
              DropdownMenuItem(
                  value: 'service_percent',
                  child: Text('% сервисного сбора')),
            ],
            onChanged: (v) => setState(() => _components[index] =
                SalaryComponent(
                    componentType: v ?? c.componentType,
                    value: c.value,
                    isActive: c.isActive)),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 2,
          child: TextField(
            controller: valueCtl,
            decoration: const InputDecoration(labelText: 'Значение'),
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            onChanged: (v) {
              final val = double.tryParse(v.replaceAll(',', '.')) ?? 0;
              _components[index] = SalaryComponent(
                componentType: c.componentType,
                value: val,
                isActive: c.isActive,
              );
            },
          ),
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline, color: AppColors.danger),
          onPressed: () => setState(() => _components.removeAt(index)),
        ),
      ]),
    );
  }

  Future<void> _save() async {
    if (_fullName.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Введите ФИО')));
      return;
    }
    setState(() => _saving = true);
    final payload = <String, dynamic>{
      'full_name': _fullName.text.trim(),
      'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      'role': _role,
      'position_id': _positionId,
      'payout_type': _payoutType,
      'work_days': _workDays.toList()..sort(),
      'shift_start':
          _shiftStart.text.trim().isEmpty ? null : _shiftStart.text.trim(),
      'shift_end':
          _shiftEnd.text.trim().isEmpty ? null : _shiftEnd.text.trim(),
      'has_account': _hasAccount,
      if (_hasAccount && _username.text.trim().isNotEmpty)
        'username': _username.text.trim(),
      if (_password.text.isNotEmpty) 'password': _password.text,
      'salary_components':
          _components.map((c) => c.toJson()).toList(),
      'permissions': _role == 'admin'
          ? _allPerms.map((p) => p.$1).toList()
          : _perms.toList(),
    };
    try {
      if (widget.employee == null) {
        await ref.read(staffApiProvider).createEmployee(payload);
      } else {
        await ref
            .read(staffApiProvider)
            .updateEmployee(widget.employee!.id, payload);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    }
  }
}

// ── Должности ──────────────────────────────────────────────────
class _PositionsSheet extends ConsumerStatefulWidget {
  const _PositionsSheet();

  @override
  ConsumerState<_PositionsSheet> createState() => _PositionsSheetState();
}

class _PositionsSheetState extends ConsumerState<_PositionsSheet> {
  final _name = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(positionsProvider);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Должности', style: AppTextStyles.h3),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _name,
                decoration:
                    const InputDecoration(labelText: 'Новая должность'),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
              onPressed: _busy ? null : _add,
              child: const Text('Добавить'),
            ),
          ]),
          const SizedBox(height: 12),
          async.when(
            skipLoadingOnReload: true,
          loading: () => const Padding(
              padding: EdgeInsets.all(12),
              child: Skeleton(height: 60),
            ),
            error: (e, _) => Text('Ошибка: $e', style: AppTextStyles.bodyMuted),
            data: (list) => list.isEmpty
                ? const Text('Должностей пока нет',
                    style: AppTextStyles.bodyMuted)
                : Column(
                    children: list
                        .map((p) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(p.name),
                              leading: const Icon(Icons.work_outline),
                            ))
                        .toList(),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _add() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(staffApiProvider).createPosition(name);
      if (!mounted) return;
      _name.clear();
      ref.invalidate(positionsProvider);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

// ── Карточка сотрудника с зарплатой ────────────────────────────
class EmployeeDashboardScreen extends ConsumerStatefulWidget {
  const EmployeeDashboardScreen({super.key, required this.employee});
  final Employee employee;

  @override
  ConsumerState<EmployeeDashboardScreen> createState() =>
      _EmployeeDashboardScreenState();
}

class _EmployeeDashboardScreenState
    extends ConsumerState<EmployeeDashboardScreen> {
  late DateTime _from;
  late DateTime _to;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _from = DateTime(now.year, now.month, 1);
    _to = now;
  }

  EmployeeDashboardQuery get _query => EmployeeDashboardQuery(
        empId: widget.employee.id,
        from: _fmtDay(_from),
        to: _fmtDay(_to),
      );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(employeeDashboardProvider(_query));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.employee.fullName),
        actions: [
          IconButton(
            onPressed: () =>
                ref.invalidate(employeeDashboardProvider(_query)),
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: () => _pick(true),
                icon:
                    const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text('С: ${_fmtDay(_from)}'),
              ),
              OutlinedButton.icon(
                onPressed: () => _pick(false),
                icon:
                    const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text('По: ${_fmtDay(_to)}'),
              ),
            ]),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: async.when(
                skipLoadingOnReload: true,
          loading: () => const ListSkeleton(),
                error: (err, _) => _ErrorState(
                  error: '$err',
                  onRetry: () =>
                      ref.invalidate(employeeDashboardProvider(_query)),
                ),
                data: (d) => _body(d),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(EmployeeDashboard d) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.fullName, style: AppTextStyles.h2),
                if ((d.position ?? '').isNotEmpty)
                  Text(d.position!, style: AppTextStyles.bodyMuted),
                if ((d.schedule ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(d.schedule!, style: AppTextStyles.caption),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Зарплата за период', style: AppTextStyles.h3),
                const SizedBox(height: 10),
                _row('Начислено', d.earned),
                _row('Премии', d.bonus, color: AppColors.success),
                _row('Штрафы', d.penalty, color: AppColors.danger),
                _row('Аванс', d.advance, color: AppColors.warning),
                _row('Выплачено', d.paid, color: AppColors.info),
                const Divider(),
                _row('Остаток к выплате', d.balance,
                    bold: true,
                    color:
                        d.balance >= 0 ? AppColors.success : AppColors.danger),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton.icon(
                    onPressed: () => _payout('advance', 'Аванс'),
                    icon: const Icon(Icons.request_quote_outlined, size: 18),
                    label: const Text('Аванс'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _payout('bonus', 'Премия'),
                    icon: const Icon(Icons.star_outline, size: 18),
                    label: const Text('Премия'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _payout('penalty', 'Штраф'),
                    icon: const Icon(Icons.remove_circle_outline, size: 18),
                    label: const Text('Штраф'),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: AppColors.success),
                    onPressed: () => _payout('pay', 'Выплата зарплаты'),
                    icon: const Icon(Icons.payments_outlined, size: 18),
                    label: const Text('Выплатить'),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _row(String label, double v,
      {bool bold = false, Color? color}) =>
      Builder(builder: (ctx) {
        final onSurface = AppColors.textPrimaryOf(ctx);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(label,
                    style: bold
                        ? TextStyle(
                            fontWeight: FontWeight.w700,
                            color: onSurface)
                        : AppTextStyles.body.copyWith(color: onSurface)),
              ),
              Text(formatMoney(v),
                  style: TextStyle(
                      fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                      color: color ?? onSurface)),
            ],
          ),
        );
      });

  Future<void> _pick(bool pickFrom) async {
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

  Future<void> _payout(String kind, String title) async {
    final result = await showAdaptiveSheet<_PayoutResult>(
      context,
      builder: (_) => _PayoutDialog(title: title),
    );
    if (result == null) return;
    try {
      final api = ref.read(staffApiProvider);
      switch (kind) {
        case 'advance':
          await api.giveAdvance(widget.employee.id,
              amount: result.amount, comment: result.comment);
          break;
        case 'bonus':
          await api.giveBonus(widget.employee.id,
              amount: result.amount, comment: result.comment);
          break;
        case 'penalty':
          await api.givePenalty(widget.employee.id,
              amount: result.amount, comment: result.comment);
          break;
        case 'pay':
          await api.paySalary(widget.employee.id,
              amount: result.amount,
              comment: result.comment,
              periodFrom: _fmtDay(_from),
              periodTo: _fmtDay(_to));
          break;
      }
      if (!mounted) return;
      ref.invalidate(employeeDashboardProvider(_query));
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$title: проведено')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    }
  }
}

class _PayoutResult {
  const _PayoutResult(this.amount, this.comment);
  final double amount;
  final String? comment;
}

class _PayoutDialog extends StatefulWidget {
  const _PayoutDialog({required this.title});
  final String title;

  @override
  State<_PayoutDialog> createState() => _PayoutDialogState();
}

class _PayoutDialogState extends State<_PayoutDialog> {
  final _amount = TextEditingController();
  final _comment = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.title, style: AppTextStyles.h3),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            decoration:
                const InputDecoration(labelText: 'Сумма', suffixText: 'm'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _comment,
            decoration:
                const InputDecoration(labelText: 'Комментарий (необяз.)'),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Отмена'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () {
                  final raw = _amount.text.replaceAll(',', '.').trim();
                  final v = double.tryParse(raw) ?? 0;
                  if (v <= 0) return;
                  Navigator.pop(
                      context,
                      _PayoutResult(
                          v,
                          _comment.text.trim().isEmpty
                              ? null
                              : _comment.text.trim()));
                },
                child: const Text('Провести'),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

// ── Error state ────────────────────────────────────────────────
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

String _roleLabel(String r) {
  switch (r) {
    case 'admin':
      return 'Админ';
    case 'manager':
      return 'Менеджер';
    case 'waiter':
      return 'Официант';
    case 'other':
      return 'Прочие';
    case 'cook':
      return 'Повар';
    case 'cashier':
      return 'Кассир';
    default:
      return r;
  }
}

Future<String?> _promptPositionName(BuildContext context) async {
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Новая должность'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Название',
          hintText: 'Например, «Хостес»',
        ),
        onSubmitted: (v) => Navigator.of(ctx).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(ctrl.text),
          child: const Text('Создать'),
        ),
      ],
    ),
  );
}

// ── Ежедневный отчёт по сотруднику ───────────────────────────
/// Диалог детального отчёта по официанту за период:
/// количество столов, выручка, начисленные проценты с продаж и сервисного сбора.
/// Сервер: `GET /api/staff/employees/{id}/daily_report`.
class _DailyReportDialog extends ConsumerStatefulWidget {
  const _DailyReportDialog({required this.employee});
  final Employee employee;

  @override
  ConsumerState<_DailyReportDialog> createState() =>
      _DailyReportDialogState();
}

class _DailyReportDialogState extends ConsumerState<_DailyReportDialog> {
  late DateTime _from;
  late DateTime _to;
  Future<Map<String, dynamic>>? _future;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _from = today.subtract(const Duration(days: 7));
    _to = today;
    _reload();
  }

  void _reload() {
    _future = ref.read(staffApiProvider).dailyReport(
          widget.employee.id,
          dateFrom: _fmtDay(_from),
          dateTo: _fmtDay(_to),
        );
    setState(() {});
  }

  Future<void> _pickFrom() async {
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDate: _from,
    );
    if (d != null) {
      _from = d;
      if (_from.isAfter(_to)) _to = _from;
      _reload();
    }
  }

  Future<void> _pickTo() async {
    final d = await showDatePicker(
      context: context,
      firstDate: _from,
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDate: _to,
    );
    if (d != null) {
      _to = d;
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd.MM.yyyy');
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 720, maxHeight: 720),
        child: Column(
          children: [
            AppBar(
              title: Text('Отчёт · ${widget.employee.fullName}'),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _reload,
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickFrom,
                      icon: const Icon(Icons.event_outlined),
                      label: Text('С: ${df.format(_from)}'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTo,
                      icon: const Icon(Icons.event_available_outlined),
                      label: Text('По: ${df.format(_to)}'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>>(
                future: _future,
                builder: (_, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return Center(
                        child: Text('Ошибка: ${snap.error}',
                            style: AppTextStyles.bodyMuted));
                  }
                  final data = snap.data ?? const {};
                  final daily = (data['daily'] as List?) ?? const [];
                  if (daily.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                            'За указанный период нет оплаченных заказов',
                            style: AppTextStyles.bodyMuted,
                            textAlign: TextAlign.center),
                      ),
                    );
                  }
                  double totalSales = 0;
                  double totalSalesPct = 0;
                  double totalService = 0;
                  for (final d in daily) {
                    final m = d as Map;
                    totalSales += (m['total_sales'] as num?)?.toDouble() ?? 0;
                    totalSalesPct +=
                        (m['earned_sales_percent'] as num?)?.toDouble() ?? 0;
                    totalService +=
                        (m['earned_service_percent'] as num?)?.toDouble() ?? 0;
                  }
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        child: Row(
                          children: [
                            _sumChip('Выручка', formatMoney(totalSales),
                                AppColors.info),
                            const SizedBox(width: 8),
                            _sumChip('Доход с продаж',
                                formatMoney(totalSalesPct),
                                AppColors.primary),
                            const SizedBox(width: 8),
                            _sumChip('Доход с сервиса',
                                formatMoney(totalService),
                                AppColors.success),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: ListView.separated(
                          padding:
                              const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          itemCount: daily.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 6),
                          itemBuilder: (_, i) {
                            final m = daily[i] as Map;
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                            df.format(DateTime.parse(
                                                m['date'] as String)),
                                            style: AppTextStyles.body
                                                .copyWith(
                                                    fontWeight:
                                                        FontWeight.w600)),
                                        Text(
                                            'столов: ${m['tables_count'] ?? 0}',
                                            style:
                                                AppTextStyles.bodyMuted),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        _sumChip('Выручка',
                                            formatMoney((m['total_sales']
                                                        as num?)
                                                    ?.toDouble() ??
                                                0),
                                            AppColors.info),
                                        _sumChip('% с продаж',
                                            formatMoney(
                                                (m['earned_sales_percent']
                                                            as num?)
                                                        ?.toDouble() ??
                                                    0),
                                            AppColors.primary),
                                        _sumChip('% с сервиса',
                                            formatMoney(
                                                (m['earned_service_percent']
                                                            as num?)
                                                        ?.toDouble() ??
                                                    0),
                                            AppColors.success),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sumChip(String label, String value, Color color) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: RichText(
          text: TextSpan(
            style: AppTextStyles.caption.copyWith(color: color),
            children: [
              TextSpan(text: '$label: '),
              TextSpan(
                  text: value,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );
}
