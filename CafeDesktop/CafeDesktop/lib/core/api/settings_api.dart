import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../models/money.dart';
import '../pdf_export.dart';

/// Клиент для key-value настроек сервера (`/api/hr/settings`).
class SettingsApi {
  SettingsApi(this._api);
  final ApiClient _api;

  Future<Map<String, String>> list() async {
    final res = await _api.dio.get('/hr/settings');
    final data = res.data as Map<String, dynamic>;
    final list = (data['settings'] as List?) ?? const [];
    return {
      for (final s in list)
        (s as Map<String, dynamic>)['key'] as String:
            s['value']?.toString() ?? '',
    };
  }

  Future<String?> get(String key) async {
    try {
      final res = await _api.dio.get('/hr/settings/$key');
      final data = res.data as Map<String, dynamic>;
      return data['value']?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<void> set(String key, String value) async {
    await _api.dio.put('/hr/settings/$key', data: {'value': value});
  }
}

final settingsApiProvider =
    Provider<SettingsApi>((ref) => SettingsApi(ref.watch(apiClientProvider)));

final allSettingsProvider =
    FutureProvider.autoDispose<Map<String, String>>((ref) {
  return ref.watch(settingsApiProvider).list();
});

/// Настройки чека, собранные из KV. Кэшируются на уровне всего приложения.
/// **Важно:** провайдер должен «слушать» [allSettingsProvider], а не делать
/// запрос напрямую — иначе `ref.invalidate(allSettingsProvider)` после
/// сохранения настроек НЕ инвалидирует этот кеш, и `pay_dialog` читает
/// устаревшие значения (включая `auto_print`).
final receiptPrefsProvider = FutureProvider<Map<String, String>>((ref) async {
  return await ref.watch(allSettingsProvider.future);
});

/// Сайд-эффект: подхватывает `receipt_currency`/`currency` из серверных
/// настроек и записывает его в глобальную [currencySymbol], чтобы
/// `formatMoney()` показывал везде одинаковый знак. Провайдер обычно
/// «слушается» в корневом Shell'е одним `ref.watch`.
final currencySyncProvider = Provider<String>((ref) {
  final asyncKv = ref.watch(allSettingsProvider);
  asyncKv.whenData((kv) {
    final v = (kv['receipt_currency']?.isNotEmpty == true
            ? kv['receipt_currency']!
            : (kv['currency']?.isNotEmpty == true ? kv['currency']! : 'm'))
        .trim();
    if (v.isNotEmpty) currencySymbol = v;
  });
  return currencySymbol;
});

bool _kvBool(String? raw) {
  if (raw == null || raw.isEmpty) return false;
  final s = raw.toLowerCase();
  return s == '1' || s == 'true' || s == 'yes' || s == 'on';
}

/// Сайд-эффект: записывает `printer_url` и `print_use_dialog` в
/// статические дефолты [PdfExport]. Тогда отчёты (Z-отчёт, дневной,
/// период, список заказов, кухонный талон) тоже идут на выбранный
/// принтер напрямую, а не открывают системный диалог. «Слушается» в
/// корневом Shell'е аналогично [currencySyncProvider].
final printingDefaultsSyncProvider = Provider<void>((ref) {
  final asyncKv = ref.watch(allSettingsProvider);
  asyncKv.whenData((kv) {
    final useDialog = _kvBool(kv['print_use_dialog']);
    final url = useDialog ? '' : (kv['printer_url'] ?? '');
    PdfExport.setPrintingDefaults(printerUrl: url, useDialog: useDialog);
  });
});
