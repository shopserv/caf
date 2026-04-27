import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'auth.dart';

/// HTTP-методы авторизации поверх FastAPI-бэка.
class AuthApi {
  AuthApi(this._dio);

  final Dio _dio;

  /// POST /api/auth/login
  Future<({String token, AuthUser user})> login({
    required String username,
    required String password,
    String clientId = 'desktop',
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {
        'username': username,
        'password': password,
        'client_id': clientId,
      },
    );
    final data = resp.data!;
    final user = AuthUser.fromJson(data);
    final token = data['token'] as String;
    return (token: token, user: user);
  }

  /// POST /api/auth/logout — best-effort, игнорим ошибки.
  Future<void> logout() async {
    try {
      await _dio.post('/auth/logout');
    } catch (_) {}
  }

  /// POST /api/auth/change-password — смена пароля текущего пользователя.
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await _dio.post('/auth/change-password', data: {
      'old_password': oldPassword,
      'new_password': newPassword,
    });
  }
}

final authApiProvider = Provider<AuthApi>(
  (ref) => AuthApi(ref.watch(apiClientProvider).dio),
);
