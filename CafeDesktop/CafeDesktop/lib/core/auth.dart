import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Модель залогиненного пользователя (соответствует /api/auth/login у сервера).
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

  bool hasPermission(String perm) => permissions.contains(perm);

  /// Проверяет право доступа по ключу с учётом алиасов. Повторяет маппинг
  /// из `server/routers/auth.py` (ALL_PERMISSIONS + LEGACY_PERMISSION_GROUPS)
  /// и `desktop/api_client.py::_permission_aliases`:
  /// * `pos`     → `orders_create`
  /// * `orders`  → `orders_view`
  /// * `stock`   → `stock_view`
  /// * `calc`    → `calc_view`
  /// * `finance` → `finance_view` / `reports_full`
  /// * `report`  → `reports_day/staff/tables/expenses/full`
  /// * `expenses`→ `expenses_view`
  /// Админ видит всё; остальным требуется явное право.
  bool canAccess(String key) {
    if (key.isEmpty) return true;
    if (role == 'admin') return true;
    // canAccess(...) — строгая проверка для отображения вкладок боковой
    // навигации. Сервер сам выдаёт эффективный набор прав (orders_create
    // → tables/menu/promotions/...), поэтому данные внутри POS-формы
    // подтягиваются успешно даже без прав 'tables'/'menu'. Здесь же эти
    // ключи означают именно вкладки администрирования.
    const aliases = <String, List<String>>{
      'dashboard': ['dashboard'],
      'pos': ['orders_create', 'pos'],
      'orders': ['orders_view', 'orders_create', 'orders_close', 'orders'],
      'tables': ['tables'],
      'stock': ['stock_view', 'stock_edit', 'stock'],
      'debts': ['debts'],
      'finance': ['finance_view', 'reports_full', 'report', 'finance'],
      'report': [
        'reports_day',
        'reports_staff',
        'reports_tables',
        'reports_expenses',
        'reports_full',
        'report',
      ],
      'staff': ['staff'],
      'expenses': ['expenses_view', 'expenses_create', 'expenses_edit', 'expenses'],
      'menu': ['menu'],
      'analytics': ['analytics'],
      'calc': ['calc_view', 'calc_edit', 'calc'],
      'settings': ['settings_manage', 'settings_view', 'settings'],
    };
    final list = aliases[key] ?? [key];
    return list.any(permissions.contains);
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
        username: json['username'] as String,
        fullName: json['full_name'] as String? ?? '',
        role: json['role'] as String? ?? '',
        permissions: ((json['permissions'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        expiresAt: DateTime.parse(json['expires_at'] as String),
        positionId: json['position_id'] as int?,
        positionName: json['position_name'] as String?,
      );
}

/// Хранит JWT и метаданные пользователя в flutter_secure_storage.
///
/// Дополнительно держит в памяти горячий кэш токена и юзера, чтобы
/// HTTP-интерцептор Dio мог поставить ``Authorization`` заголовок
/// синхронно — без `await _storage.read(...)` на каждый запрос. Без
/// кэша на холодном старте первый GET успевал уйти раньше, чем
/// secure-storage возвращал JWT, и сервер отвечал 403 «Not authenticated».
class AuthService {
  AuthService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'cafeos.jwt';
  static const _userKey = 'cafeos.user';

  final FlutterSecureStorage _storage;

  String? _cachedToken;
  AuthUser? _cachedUser;

  /// Синхронный геттер кэша — используется в Dio-интерцепторе.
  String? get cachedToken => _cachedToken;

  /// Загрузить токен и юзера из secure-storage в кэш. Вызывается
  /// один раз при старте приложения (`AuthSessionNotifier.restore`).
  Future<void> primeCache() async {
    try {
      _cachedToken = await _storage.read(key: _tokenKey);
    } catch (_) {
      _cachedToken = null;
    }
    String? raw;
    try {
      raw = await _storage.read(key: _userKey);
    } catch (_) {
      raw = null;
    }
    if (raw != null && raw.isNotEmpty) {
      try {
        _cachedUser =
            AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        _cachedUser = null;
      }
    } else {
      _cachedUser = null;
    }
  }

  Future<String?> readToken() async {
    if (_cachedToken != null) return _cachedToken;
    try {
      _cachedToken = await _storage.read(key: _tokenKey);
    } catch (_) {
      // На системах без libsecret/keyring secure_storage может бросать.
      // В этом случае сессия живёт только в памяти.
      _cachedToken = null;
    }
    return _cachedToken;
  }

  Future<AuthUser?> readUser() async {
    if (_cachedUser != null) return _cachedUser;
    String? raw;
    try {
      raw = await _storage.read(key: _userKey);
    } catch (_) {
      raw = null;
    }
    if (raw == null || raw.isEmpty) return null;
    try {
      _cachedUser =
          AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      return _cachedUser;
    } catch (_) {
      return null;
    }
  }

  Future<void> save({required String token, required AuthUser user}) async {
    _cachedToken = token;
    _cachedUser = user;
    try {
      await _storage.write(key: _tokenKey, value: token);
      await _storage.write(key: _userKey, value: jsonEncode(user.toJson()));
    } catch (_) {
      // На системах без keyring сохраняем только в памяти.
    }
  }

  Future<void> clear() async {
    _cachedToken = null;
    _cachedUser = null;
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
    } catch (_) {
      // Без keyring — нечего удалять, in-memory уже очистили.
    }
  }
}

final authServiceProvider = Provider<AuthService>((_) => AuthService());

/// Текущая сессия. Login/logout обновляют это состояние — go_router
/// перенаправляет между /login и защищёнными маршрутами.
class AuthSession {
  const AuthSession({this.user, this.token});

  final AuthUser? user;
  final String? token;

  bool get isAuthenticated => user != null;

  AuthSession copyWith({AuthUser? user, String? token, bool clear = false}) =>
      AuthSession(
        user: clear ? null : (user ?? this.user),
        token: clear ? null : (token ?? this.token),
      );
}

class AuthSessionNotifier extends StateNotifier<AuthSession> {
  AuthSessionNotifier(this._auth) : super(const AuthSession());

  final AuthService _auth;

  Future<void> restore() async {
    await _auth.primeCache();
    final user = await _auth.readUser();
    final token = await _auth.readToken();
    if (user != null && token != null) {
      state = AuthSession(user: user, token: token);
    } else {
      await _auth.clear();
      state = const AuthSession();
    }
  }

  Future<void> onLoggedIn({required String token, required AuthUser user}) async {
    await _auth.save(token: token, user: user);
    state = AuthSession(user: user, token: token);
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
