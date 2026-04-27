import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/auth_api.dart';
import '../../core/api/settings_api.dart';
import '../../core/api_client.dart';
import '../../core/auth.dart';
import '../../core/theme.dart';
import '../../widgets/error_view.dart';

/// Русские подписи для ключей `settings`, которые сервер отдаёт
/// в виде ASCII-идентификаторов (хранятся в `Settings` как `key`).
/// Добавлены все известные на бэкенде ключи, чтобы «Серверные
/// настройки» не показывали английские поля.
const Map<String, String> _settingsLabels = {
  'show_composition': 'Показывать состав блюда',
  'service_fee_percent': 'Сервисный сбор (%)',
  'currency': 'Валюта',
  'receipt_currency': 'Валюта в чеках',
  'cafe_name': 'Название кафе',
  'cafe_address': 'Адрес кафе',
  'cafe_phone': 'Телефон кафе',
  'tax_id': 'ИНН / НН',
  'receipt_footer': 'Нижняя строка чека',
  'receipt_header': 'Верхняя строка чека',
  'auto_print_receipt': 'Автопечать чека',
  'use_kitchen_printer': 'Печатать кухонные чеки',
  'kitchen_printer_name': 'Принтер кухни',
  'kitchen_printer_ip': 'IP принтера кухни',
  'pos_printer_name': 'Принтер кассы',
  'pos_printer_ip': 'IP принтера кассы',
  'discount_max_percent': 'Макс. скидка (%)',
  'birthday_discount_percent': 'Скидка имениннику (%)',
  'allow_freebies': 'Разрешать угощения',
  'work_day_start_hour': 'Начало рабочего дня',
  'session_lifetime_hours': 'Время жизни сессии (ч)',
  'backup_dir': 'Папка бэкапов',
  'backup_keep_days': 'Хранить бэкапов (дней)',
  'low_stock_threshold': 'Порог остатка (ед.)',
  'app_version': 'Версия',
  'theme': 'Тема',
};

String _formatBool(String v) {
  final s = v.trim().toLowerCase();
  if (s == 'true' || s == '1' || s == 'yes' || s == 'да') return 'Включено';
  if (s == 'false' || s == '0' || s == 'no' || s == 'нет') return 'Выключено';
  return v;
}

bool _isBoolish(String v) {
  final s = v.trim().toLowerCase();
  return const {'true', 'false', '1', '0', 'yes', 'no', 'да', 'нет'}
      .contains(s);
}

/// Ключи настроек, которые не нужно показывать админу — это
/// внутренние/служебные данные (раскладки столов, миграционные флаги,
/// JSON-структуры). Десктопное приложение их использует, но пользователю
/// в мобильной админке они только мешают.
bool _isInternalSettingKey(String key) {
  if (key.startsWith('table_scheme')) return true;        // table_scheme, table_scheme_v1, …
  if (key.endsWith('_migrated')) return true;             // debts_v2_migrated, …
  if (key.endsWith('_migration')) return true;
  if (key.startsWith('migration_')) return true;
  if (key == 'app_version') return true;
  if (key == 'last_backup_at') return true;
  if (key == 'last_export_at') return true;
  return false;
}

/// Подозрение, что значение — JSON (объект/массив). Такие настройки
/// в виде «ключ → значение» отрисовать читаемо невозможно, и обычно
/// это служебные данные. Скрываем их из общего списка.
bool _looksLikeJson(String v) {
  final s = v.trim();
  if (s.length < 2) return false;
  return (s.startsWith('{') && s.endsWith('}')) ||
      (s.startsWith('[') && s.endsWith(']'));
}

class ManagerSettingsScreen extends ConsumerWidget {
  const ManagerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authSessionProvider).user;
    final mode = ref.watch(themeModeProvider);
    final cfg = ref.watch(apiConfigProvider);
    final settings = ref.watch(allSettingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Аккаунт', style: AppText.h3),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.person_outline),
                    title: Text(user?.fullName ?? '—'),
                    subtitle: Text(user?.role ?? ''),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.dns_outlined),
                    title: const Text('Сервер'),
                    subtitle: Text('${cfg.host}:${ApiConfig.port}'),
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
                  Text('Тема оформления', style: AppText.h3),
                  const SizedBox(height: 12),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto),
                          label: Text('Системная')),
                      ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode),
                          label: Text('Светлая')),
                      ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode),
                          label: Text('Тёмная')),
                    ],
                    selected: {mode},
                    showSelectedIcon: false,
                    onSelectionChanged: (set) => ref
                        .read(themeModeProvider.notifier)
                        .set(set.first),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          settings.when(
            loading: () => const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
            error: (e, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ErrorView(
                    error: e,
                    onRetry: () => ref.invalidate(allSettingsProvider)),
              ),
            ),
            data: (kv) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('Серверные настройки', style: AppText.h3),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.refresh),
                          onPressed: () =>
                              ref.invalidate(allSettingsProvider),
                        ),
                      ],
                    ),
                    Text(
                      'Только просмотр. Изменения — через основную программу.',
                      style: AppText.muted(context),
                    ),
                    const SizedBox(height: 8),
                    for (final e in (kv.entries
                            .where((e) =>
                                !_isInternalSettingKey(e.key) &&
                                !_looksLikeJson(e.value))
                            .toList()
                          ..sort((a, b) => (_settingsLabels[a.key] ?? a.key)
                              .compareTo(_settingsLabels[b.key] ?? b.key))))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(_settingsLabels[e.key] ?? e.key),
                        subtitle: _settingsLabels.containsKey(e.key)
                            ? null
                            : Text(e.key, style: AppText.caption),
                        trailing: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: Text(
                              _isBoolish(e.value)
                                  ? _formatBool(e.value)
                                  : e.value,
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: ListTile(
                leading: const Icon(Icons.logout, color: AppColors.danger),
                title: const Text('Выйти из аккаунта',
                    style: TextStyle(color: AppColors.danger)),
                onTap: () async {
                  await ref.read(authApiProvider).logout();
                  await ref.read(authSessionProvider.notifier).logout();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
