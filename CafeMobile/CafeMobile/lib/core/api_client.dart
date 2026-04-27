import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth.dart';

/// Конфигурация подключения к серверу. Порт зафиксирован — 8000,
/// меняется только IP/хост сервера. Хранится в SharedPreferences.
class ApiConfig {
  const ApiConfig({required this.host});

  /// Чистый IP / hostname без схемы и порта (например `192.168.1.10`).
  final String host;

  static const int port = 8000;
  static const String prefsKey = 'cafeos.server_host';
  static const String defaultHost = '192.168.1.100';

  String get baseUrl => 'http://$host:$port/api';
  String get rootUrl => 'http://$host:$port';

  static Future<ApiConfig> load() async {
    final sp = await SharedPreferences.getInstance();
    final stored = sp.getString(prefsKey);
    return ApiConfig(host: (stored?.trim().isNotEmpty == true) ? stored!.trim() : defaultHost);
  }

  Future<void> save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(prefsKey, host);
  }
}

final apiConfigProvider =
    StateProvider<ApiConfig>((_) => const ApiConfig(host: ApiConfig.defaultHost));

/// Тонкая обёртка над Dio: добавляет JWT, ловит 401 (силовой logout),
/// нормализует таймауты сетевых ошибок (для авто-логаута).
class ApiClient {
  ApiClient({required this.config, required AuthService auth, AuthSessionNotifier? session})
      : _auth = auth,
        _session = session,
        dio = Dio(
          BaseOptions(
            baseUrl: config.baseUrl,
            connectTimeout: const Duration(seconds: 6),
            receiveTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 15),
            headers: {'Content-Type': 'application/json'},
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _auth.readToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (err, handler) async {
          // 401 — токен истёк или сессия отозвана: чистим всё, юзер уходит на /login.
          if (err.response?.statusCode == 401) {
            await _session?.forceLogout(reason: 'Сессия истекла, войдите снова');
          }
          handler.next(err);
        },
      ),
    );
  }

  final ApiConfig config;
  final Dio dio;
  final AuthService _auth;
  final AuthSessionNotifier? _session;

  void updateBaseUrl(String newBaseUrl) {
    dio.options.baseUrl = newBaseUrl;
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(apiConfigProvider);
  return ApiClient(
    config: config,
    auth: ref.watch(authServiceProvider),
    session: ref.read(authSessionProvider.notifier),
  );
});

/// Удобный геттер для сборки полного URL картинки `/uploads/...`.
String? absoluteUrl(WidgetRef ref, String? path) {
  if (path == null || path.isEmpty) return null;
  if (path.startsWith('http://') || path.startsWith('https://')) return path;
  final root = ref.read(apiConfigProvider).rootUrl;
  return path.startsWith('/') ? '$root$path' : '$root/$path';
}
