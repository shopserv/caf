import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth.dart';

/// Глобальная конфигурация клиента. Base URL хранится в SharedPreferences
/// (Settings → сервер) и подтягивается при старте приложения.
class ApiConfig {
  ApiConfig({required this.baseUrl});

  final String baseUrl;

  static const String defaultBaseUrl = 'http://127.0.0.1:8000/api';
}

/// Лёгкая обёртка над Dio: единая точка для добавления JWT и обработки 401.
class ApiClient {
  ApiClient({required ApiConfig config, required AuthService auth})
      : _auth = auth,
        dio = Dio(
          BaseOptions(
            baseUrl: config.baseUrl,
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 30),
            headers: {'Content-Type': 'application/json'},
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Сначала пробуем синхронный кэш в памяти — без него на
          // холодном старте первый запрос мог уйти раньше, чем
          // secure-storage возвращал токен, и сервер отвечал 403.
          var token = _auth.cachedToken;
          token ??= await _auth.readToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (err, handler) async {
          // Однократный ретрай 401/403 на чтение: после login токен из
          // SharedPreferences/SecureStorage может быть прочитан позже,
          // чем уйдёт первый запрос (особенно на холодном старте). Чтобы
          // пользователь не видел красный экран на /hr/settings и других
          // подобных эндпоинтах, пробуем второй раз. На запись (POST/PUT/
          // DELETE) ретрай не делаем — это может задвоить операцию.
          final code = err.response?.statusCode;
          final method = (err.requestOptions.method).toUpperCase();
          final alreadyRetried =
              err.requestOptions.extra['retried401'] == true;
          if ((code == 401 || code == 403) &&
              method == 'GET' &&
              !alreadyRetried) {
            // На повторе всегда дёргаем ``readToken`` (а не кэш), чтобы
            // подхватить только что записанный после login токен.
            final token = await _auth.readToken();
            if (token != null && token.isNotEmpty) {
              try {
                final newOpts = err.requestOptions.copyWith(
                  headers: {
                    ...err.requestOptions.headers,
                    'Authorization': 'Bearer $token',
                  },
                  extra: {
                    ...err.requestOptions.extra,
                    'retried401': true,
                  },
                );
                final resp = await dio.fetch(newOpts);
                return handler.resolve(resp);
              } catch (_) {
                // fall through на оригинальную ошибку
              }
            }
          }
          if (code == 401) {
            await _auth.clear();
          }
          handler.next(err);
        },
      ),
    );
  }

  final Dio dio;
  final AuthService _auth;

  /// Обновляет baseUrl без пересоздания клиента (Settings → адрес сервера).
  void updateBaseUrl(String newBaseUrl) {
    dio.options.baseUrl = newBaseUrl;
  }

  /// Резолвит относительный URL ассета (например, `/uploads/foo.jpg`) в
  /// абсолютный, используя `baseUrl` без суффикса `/api`. Возвращает
  /// исходную строку, если она уже абсолютная.
  String resolveAssetUrl(String url) {
    if (url.isEmpty) return url;
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    var base = dio.options.baseUrl;
    // baseUrl у нас вида http://host:8000/api — для статики `/uploads/...`
    // нужно отрезать последний сегмент `/api`.
    if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
    if (base.endsWith('/')) base = base.substring(0, base.length - 1);
    if (!url.startsWith('/')) return '$base/$url';
    return '$base$url';
  }
}

/// Riverpod-провайдеры. Хранилище токена — [authServiceProvider],
/// http-клиент — [apiClientProvider].
final apiConfigProvider = StateProvider<ApiConfig>(
  (_) => ApiConfig(baseUrl: ApiConfig.defaultBaseUrl),
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(apiConfigProvider);
  final auth = ref.watch(authServiceProvider);
  return ApiClient(config: config, auth: auth);
});
