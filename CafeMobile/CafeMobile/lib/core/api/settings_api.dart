import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../format.dart';

/// Ключ-значение настроек сервера (`/api/hr/settings`).
/// Используем для:
///   * `show_composition` — показывать ли состав по long-press
///   * `service_fee_percent` — сервисный сбор
///   * `currency` / `receipt_currency` — символ валюты в отчётах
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
}

final settingsApiProvider =
    Provider<SettingsApi>((ref) => SettingsApi(ref.watch(apiClientProvider)));

final allSettingsProvider =
    FutureProvider.autoDispose<Map<String, String>>((ref) async {
  final kv = await ref.watch(settingsApiProvider).list();
  // Подхватываем символ валюты, чтобы formatMoney() во всём приложении был
  // согласован с десктопом.
  final c = (kv['receipt_currency']?.isNotEmpty == true
          ? kv['receipt_currency']!
          : (kv['currency']?.isNotEmpty == true ? kv['currency']! : 'm'))
      .trim();
  if (c.isNotEmpty) currencySymbol = c;
  return kv;
});
