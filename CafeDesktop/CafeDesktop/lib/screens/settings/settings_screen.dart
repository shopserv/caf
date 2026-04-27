import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/api/settings_api.dart';
import '../../core/auth.dart';
import '../../core/theme.dart';
import '../../router/routes.dart';
import '../../widgets/skeleton.dart';
import 'change_password_dialog.dart';
import 'halls_tables_dialog.dart';
import 'print_device_dialog.dart';
import 'printer_settings_dialog.dart';
import 'promotions_dialog.dart';
import 'backup_dialog.dart';
import 'system_settings_dialog.dart';
import 'terminals_dialog.dart';
import 'table_scheme_dialog.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(allSettingsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Настройки'),
        actions: [
          IconButton(
            tooltip: 'Обновить',
            onPressed: () => ref.invalidate(allSettingsProvider),
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: async.when(
          skipLoadingOnReload: true,
          loading: () => const _Skeleton(),
          error: (err, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline,
                      size: 40, color: AppColors.danger),
                  const SizedBox(height: 8),
                  Text('$err',
                      style: AppTextStyles.bodyMuted,
                      textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => ref.invalidate(allSettingsProvider),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Повторить'),
                  ),
                ],
              ),
            ),
          ),
          data: (settings) => _SettingsBody(settings: settings),
        ),
      ),
    );
  }
}

class _SettingsBody extends ConsumerStatefulWidget {
  const _SettingsBody({required this.settings});
  final Map<String, String> settings;

  @override
  ConsumerState<_SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends ConsumerState<_SettingsBody> {
  late final Map<String, TextEditingController> _controllers;
  final _keys = const [
    'cafe_name',
    'cafe_address',
    'cafe_phone',
    'currency',
    'service_fee_percent',
    'receipt_header',
    'receipt_footer',
  ];
  static const _labels = {
    'cafe_name': 'Название заведения',
    'cafe_address': 'Адрес',
    'cafe_phone': 'Телефон',
    'currency': 'Валюта (символ)',
    'service_fee_percent': 'Сервисный сбор, %',
    'receipt_header': 'Шапка чека',
    'receipt_footer': 'Подвал чека',
  };

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final k in _keys)
        k: TextEditingController(text: widget.settings[k] ?? ''),
    };
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authSessionProvider).user;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _section('Заведение', [
          _textField('cafe_name'),
          _textField('cafe_address'),
          _textField('cafe_phone', keyboard: TextInputType.phone),
          _textField('currency', hint: 'm'),
        ]),
        const SizedBox(height: 12),
        _section('Финансы', [
          _serviceFeeEnabledTile(),
          const SizedBox(height: 8),
          _textField('service_fee_percent',
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              formatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              hint: '10'),
          _serviceFeeModeTile(),
          const SizedBox(height: 8),
          _attendanceModeTile(),
        ]),
        const SizedBox(height: 12),
        _section('Безопасность', [
          _idleLogoutTile(),
        ]),
        const SizedBox(height: 12),
        _section('Чеки', [
          _textField('receipt_header', maxLines: 2, hint: 'CaféOS'),
          _textField('receipt_footer',
              maxLines: 3, hint: 'Спасибо за посещение!'),
          const SizedBox(height: 4),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.print_outlined),
            title: const Text('Настройка печати'),
            subtitle: const Text(
                'Выбор принтера, способ печати (прямо или диалог), '
                'тестовая печать на выбранный принтер'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showDialog(
              context: context,
              builder: (_) => const PrintDeviceDialog(),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.receipt_long_outlined),
            title: const Text('Конструктор чеков'),
            subtitle: const Text(
                'Ширина ленты, логотип, что показывать в чеке, '
                'авто-печать, текст «Спасибо» — с живым предпросмотром'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showDialog(
              context: context,
              builder: (_) => const PrinterSettingsDialog(),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        _section('Управление', [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.table_restaurant_outlined),
            title: const Text('Залы и столики'),
            subtitle: const Text('Создать новый зал, добавить столики'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showDialog(
              context: context,
              builder: (_) => const HallsTablesDialog(),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.grid_view_outlined),
            title: const Text('Схема расстановки столов'),
            subtitle: const Text(
                'Визуальная карта зала — позиции столиков для Дашборда и POS'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showDialog(
              context: context,
              builder: (_) => const TableSchemeDialog(),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.percent_outlined),
            title: const Text('Акции и скидки'),
            subtitle: const Text('Скидки по дням, подарки, скидки от суммы'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showDialog(
              context: context,
              builder: (_) => const PromotionsDialog(),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.tune_outlined),
            title: const Text('Система'),
            subtitle: const Text(
                'Налоги, смена (начало/авто-закрытие), уведомления'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showDialog(
              context: context,
              builder: (_) => const SystemSettingsDialog(),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.desktop_windows_outlined),
            title: const Text('Терминалы'),
            subtitle: const Text('Кто сейчас в системе'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showDialog(
              context: context,
              builder: (_) => const TerminalsDialog(),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.backup_outlined),
            title: const Text('Бекап и безопасность'),
            subtitle: const Text(
                'Резервные копии БД, восстановление, очистка'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showDialog(
              context: context,
              builder: (_) => const BackupDialog(),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        _themeSection(),
        const SizedBox(height: 12),
        _accountSection(user),
        const SizedBox(height: 12),
        const _AboutSection(),
        const SizedBox(height: 80),
      ],
    );
  }

  /// Включение / отключение сервисного сбора целиком.
  Widget _serviceFeeEnabledTile() {
    final raw = widget.settings['service_fee_enabled'];
    // По умолчанию включён (исторически всегда применялся).
    final enabled = raw == null
        ? true
        : (raw == '1' || raw.toLowerCase() == 'true' || raw.toLowerCase() == 'yes');
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Сервисный сбор'),
      subtitle: const Text(
          'Включает начисление сервисного сбора при оплате заказа'),
      value: enabled,
      onChanged: (v) async {
        try {
          await ref
              .read(settingsApiProvider)
              .set('service_fee_enabled', v ? '1' : '0');
          ref.invalidate(allSettingsProvider);
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
          }
        }
      },
    );
  }

  /// Режим распределения сервисного сбора.
  Widget _serviceFeeModeTile() {
    final current = widget.settings['service_fee_mode'] ?? 'waiter';
    const labels = {
      'waiter': 'Только сотруднику (на карточку)',
      'cash': 'Только в кассу',
      'both': 'В кассу и на карточку сотрудника',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Куда идёт сервисный сбор',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
            value: labels.containsKey(current) ? current : 'waiter',
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            ),
            items: labels.entries
                .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
            onChanged: (v) async {
              if (v == null) return;
              try {
                await ref.read(settingsApiProvider).set('service_fee_mode', v);
                ref.invalidate(allSettingsProvider);
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
                }
              }
            },
          ),
          const SizedBox(height: 4),
          Text(
            '«На сотрудника» — сбор копится у официанта, в кассу не идёт. '
            '«В кассу» — сбор попадает в кассу, на сотрудника не начисляется. '
            '«В кассу и на карточку» — сбор и в кассе, и накапливается у '
            'официанта; в отчётах показывается один раз (как часть кассы), '
            'хозяин потом сам выдаёт сотруднику и вносит как расход.',
            style: AppTextStyles.bodyMuted,
          ),
        ],
      ),
    );
  }

  /// Авто-выход по бездействию.
  Widget _idleLogoutTile() {
    final current = widget.settings['idle_logout_minutes'] ?? '0';
    const labels = {
      '0': 'Никогда',
      '5': '5 минут',
      '15': '15 минут',
      '30': '30 минут',
      '60': '1 час',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Авто-выход по бездействию',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
            value: labels.containsKey(current) ? current : '0',
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            ),
            items: labels.entries
                .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
            onChanged: (v) async {
              if (v == null) return;
              try {
                await ref
                    .read(settingsApiProvider)
                    .set('idle_logout_minutes', v);
                ref.invalidate(allSettingsProvider);
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
                }
              }
            },
          ),
          const SizedBox(height: 4),
          Text(
            'Если в программе нет активности (мышь, клавиатура) дольше '
            'указанного времени, текущий пользователь автоматически '
            'выходит из системы и возвращается на экран входа. Заказы и '
            'данные не теряются — нужно лишь снова ввести пароль.',
            style: AppTextStyles.bodyMuted,
          ),
        ],
      ),
    );
  }

  /// Режим автозаполнения табеля рабочих дней.
  ///
  /// `auto_worked` — старое поведение (день по графику = «отработан»).
  /// `manual` — рекомендуемое: запланированный день = «scheduled»,
  ///   ЗП считается только после ручного подтверждения «worked».
  /// `login_based` — запланированный день засчитывается, если у
  ///   сотрудника была хотя бы одна авторизация в этот день.
  Widget _attendanceModeTile() {
    final current = widget.settings['attendance_mode'] ?? 'auto_worked';
    const labels = {
      'auto_worked': 'Авто-«отработано» (старое)',
      'manual': 'Только ручное подтверждение',
      'login_based': 'По авторизации',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Учёт отработанных дней',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
            value: current,
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            ),
            items: labels.entries
                .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
            onChanged: (v) async {
              if (v == null) return;
              try {
                await ref.read(settingsApiProvider).set('attendance_mode', v);
                ref.invalidate(allSettingsProvider);
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Ошибка: $e')),
                  );
                }
              }
            },
          ),
          const SizedBox(height: 4),
          Text(
            'Влияет на расчёт ЗП по фиксу. «Авто» начисляет за каждый '
            'плановый день (даже если сотрудник не пришёл). «Только '
            'ручное подтверждение» — ЗП считается только после отметки '
            '«отработал» в карточке сотрудника. «По авторизации» — '
            'засчитывает день при наличии входа в систему.',
            style: AppTextStyles.bodyMuted,
          ),
        ],
      ),
    );
  }

  Widget _themeSection() {
    final mode = ref.watch(themeModeProvider);
    final showComposition = widget.settings['show_composition'] == 'true';
    return _section('Внешний вид', [
      SegmentedButton<ThemeMode>(
        segments: const [
          ButtonSegment(
            value: ThemeMode.system,
            label: Text('Системная'),
            icon: Icon(Icons.settings_brightness),
          ),
          ButtonSegment(
            value: ThemeMode.light,
            label: Text('Светлая'),
            icon: Icon(Icons.light_mode_outlined),
          ),
          ButtonSegment(
            value: ThemeMode.dark,
            label: Text('Тёмная'),
            icon: Icon(Icons.dark_mode_outlined),
          ),
        ],
        selected: {mode},
        onSelectionChanged: (s) =>
            ref.read(themeModeProvider.notifier).set(s.first),
      ),
      const SizedBox(height: 8),
      // Показывает кнопку «Состав» в карточке блюда на экране нового заказа.
      // Соответствующий ключ читается из `allSettingsProvider`.
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Показывать состав блюда в форме заказа'),
        subtitle: const Text(
            'Если включено, под ценой появится иконка ⓘ — клик показывает '
            'состав без граммовок (из калькуляции или ручного поля)'),
        value: showComposition,
        onChanged: (v) async {
          try {
            await ref
                .read(settingsApiProvider)
                .set('show_composition', v ? 'true' : 'false');
            ref.invalidate(allSettingsProvider);
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
            }
          }
        },
      ),
    ]);
  }

  Widget _section(String title, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.h3),
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      );

  Widget _textField(
    String key, {
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    int maxLines = 1,
    String? hint,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: _controllers[key],
          keyboardType: keyboard,
          inputFormatters: formatters,
          maxLines: maxLines,
          decoration: InputDecoration(
            labelText: _labels[key],
            hintText: hint,
            suffixIcon: _SaveAction(
              onSave: () => _save(key),
            ),
          ),
        ),
      );

  Future<void> _save(String key) async {
    final value = _controllers[key]!.text.trim();
    try {
      await ref.read(settingsApiProvider).set(key, value);
      if (!mounted) return;
      ref.invalidate(allSettingsProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('«${_labels[key]}» сохранено'),
        duration: const Duration(seconds: 1),
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    }
  }

  Widget _accountSection(AuthUser? user) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Учётная запись', style: AppTextStyles.h3),
              const SizedBox(height: 10),
              if (user != null) ...[
                Text(user.fullName,
                    style: AppTextStyles.body
                        .copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(
                  '${_roleLabel(user.role)}'
                  '${user.username.isNotEmpty ? ' · ${user.username}' : ''}',
                  style: AppTextStyles.bodyMuted,
                ),
              ] else
                const Text('Не авторизован', style: AppTextStyles.bodyMuted),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => showDialog(
                      context: context,
                      builder: (_) => const ChangePasswordDialog(),
                    ),
                    icon: const Icon(Icons.lock_reset_outlined),
                    label: const Text('Сменить пароль'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final router = GoRouter.of(context);
                      await ref
                          .read(authSessionProvider.notifier)
                          .logout();
                      if (!mounted) return;
                      router.go(AppRoutes.login);
                    },
                    icon: const Icon(Icons.logout),
                    label: const Text('Выйти'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}

class _SaveAction extends StatelessWidget {
  const _SaveAction({required this.onSave});
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Сохранить',
        onPressed: onSave,
        icon: const Icon(Icons.save_outlined),
      );
}

class _AboutSection extends StatefulWidget {
  const _AboutSection();

  @override
  State<_AboutSection> createState() => _AboutSectionState();
}

class _AboutSectionState extends State<_AboutSection> {
  // Кешируем future один раз, чтобы при ребилдах не грузить PackageInfo
  // на каждый кадр.
  final Future<PackageInfo> _info = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('О программе', style: AppTextStyles.h3),
              const SizedBox(height: 10),
              FutureBuilder<PackageInfo>(
                future: _info,
                builder: (_, snap) {
                  if (!snap.hasData) {
                    return const Skeleton(width: 200, height: 14);
                  }
                  final info = snap.data!;
                  return Text(
                    '${info.appName} v${info.version}+${info.buildNumber}',
                    style: AppTextStyles.bodyMuted,
                  );
                },
              ),
              const SizedBox(height: 4),
              const Text('© CaféOS', style: AppTextStyles.caption),
            ],
          ),
        ),
      );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Skeleton(width: double.infinity, height: 180),
          SizedBox(height: 12),
          Skeleton(width: double.infinity, height: 120),
          SizedBox(height: 12),
          Skeleton(width: double.infinity, height: 160),
        ],
      );
}

String _roleLabel(String r) {
  switch (r) {
    case 'admin':
      return 'Администратор';
    case 'manager':
      return 'Менеджер';
    case 'waiter':
      return 'Официант';
    case 'cook':
      return 'Повар';
    case 'cashier':
      return 'Кассир';
    default:
      return r;
  }
}
