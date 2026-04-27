import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Текущий пользователь — структура из POST /api/auth/login.
/// Сервер возвращает «эффективные» права (с учётом DEPENDENCY_MAP),
/// поэтому этот список можно использовать напрямую для гейтинга UI.
class AuthUser {
  const AuthUser({
    required this.userId,
    required this.username,
    required this.fullName,
    required this.role,
    required this.permissions,
    required this.expiresAt,
    this.positionId,
    this.positionName,
  });

  final int userId;
  final String username;
  final String fullName;
  final String role;
  final List<String> permissions;
  final DateTime expiresAt;
  final int? positionId;
  final String? positionName;

  bool get isAdmin => role == 'admin';
  bool get isManager => role == 'manager';

  /// Считаем «менеджерским» интерфейсом всё, что выше официанта.
  bool get isManagerOrAdmin => isAdmin || isManager;

  bool hasPermission(String perm) {
    if (isAdmin) return true;
    return permissions.contains(perm);
  }

  bool hasAnyPermission(Iterable<String> perms) {
    if (isAdmin) return true;
    return perms.any(permissions.contains);
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'username': username,
        'full_name': fullName,
        'role': role,
        'permissions': permissions,
        'expires_at': expiresAt.toIso8601String(),
        'position_id': positionId,
        'position_name': positionName,
      };

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        userId: json['user_id'] as int,
        username: json['username'] as String? ?? '',
        fullName: json['full_name'] as String? ?? '',
        role: json['role'] as String? ?? '',
        permissions: ((json['permissions'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        expiresAt: DateTime.tryParse(json['expires_at'] as String? ?? '') ??
            DateTime.now().add(const Duration(hours: 12)),
        positionId: json['position_id'] as int?,
        positionName: json['position_name'] as String?,
      );
}

class AuthService {
  AuthService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'cafeos.jwt';
  static const _userKey = 'cafeos.user';

  final FlutterSecureStorage _storage;

  Future<String?> readToken() => _storage.read(key: _tokenKey);

  Future<AuthUser?> readUser() async {
    final raw = await _storage.read(key: _userKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> save({required String token, required AuthUser user}) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _userKey, value: jsonEncode(user.toJson()));
  }

  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
  }
}

final authServiceProvider = Provider<AuthService>((_) => AuthService());

class AuthSession {
  const AuthSession({this.user, this.lastError});

  final AuthUser? user;
  final String? lastError;

  bool get isAuthenticated => user != null;

  AuthSession copyWith({AuthUser? user, String? lastError, bool clear = false}) =>
      AuthSession(
        user: clear ? null : (user ?? this.user),
        lastError: lastError,
      );
}

class AuthSessionNotifier extends StateNotifier<AuthSession> {
  AuthSessionNotifier(this._auth) : super(const AuthSession());

  final AuthService _auth;

  Future<void> restore() async {
    final user = await _auth.readUser();
    final token = await _auth.readToken();
    if (user != null && token != null && user.expiresAt.isAfter(DateTime.now())) {
      state = AuthSession(user: user);
    } else {
      await _auth.clear();
      state = const AuthSession();
    }
  }

  Future<void> onLoggedIn({required String token, required AuthUser user}) async {
    await _auth.save(token: token, user: user);
    state = AuthSession(user: user);
  }

  /// Принудительный logout (без обращения к серверу) — используется при
  /// потере соединения, истёкшем токене и сетевых ошибках.
  Future<void> forceLogout({String? reason}) async {
    await _auth.clear();
    state = AuthSession(lastError: reason);
  }

  Future<void> logout() async {
    await _auth.clear();
    state = const AuthSession();
  }
}

final authSessionProvider =
    StateNotifierProvider<AuthSessionNotifier, AuthSession>(
  (ref) => AuthSessionNotifier(ref.watch(authServiceProvider)),
);
