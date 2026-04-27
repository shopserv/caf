import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../auth.dart';

class AuthApi {
  AuthApi(this._dio);
  final Dio _dio;

  /// POST /api/auth/login. `clientId` нужен серверу для отслеживания терминалов.
  Future<({String token, AuthUser user})> login({
    required String username,
    required String password,
    String clientId = 'android-mobile',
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
    return (
      token: data['token'] as String,
      user: AuthUser.fromJson(data),
    );
  }

  Future<void> logout() async {
    try {
      await _dio.post('/auth/logout');
    } catch (_) {}
  }
}

final authApiProvider = Provider<AuthApi>(
  (ref) => AuthApi(ref.watch(apiClientProvider).dio),
);
