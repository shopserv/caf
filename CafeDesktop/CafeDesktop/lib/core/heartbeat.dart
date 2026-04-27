import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'auth.dart';

/// Heartbeat-клиент: пока пользователь залогинен, шлёт `POST /auth/heartbeat`
/// каждые 30 секунд, чтобы сервер мог отличать реально подключённые
/// терминалы от тех, у кого просто не истёк JWT (24 часа). Без этого
/// `/auth/active-sessions` показывает «9 онлайн» вместо одного.
///
/// Запускается в `MainShell` через `ref.watch(heartbeatProvider)`. На
/// logout / выходе из приложения автоматически отменяет таймер.
class _HeartbeatController {
  _HeartbeatController(this._api);

  final ApiClient _api;
  Timer? _timer;
  bool _disposed = false;

  static const _interval = Duration(seconds: 30);

  void start() {
    if (_disposed) return;
    stop();
    _ping(); // сразу же, чтобы не ждать 30s после логина
    _timer = Timer.periodic(_interval, (_) => _ping());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _ping() async {
    try {
      await _api.dio.post('/auth/heartbeat');
    } catch (_) {
      // молча игнорируем — heartbeat некритичен для работы клиента
    }
  }

  void dispose() {
    _disposed = true;
    stop();
  }
}

final heartbeatProvider = Provider<void>((ref) {
  final controller = _HeartbeatController(ref.watch(apiClientProvider));
  ref.listen<AuthSession>(authSessionProvider, (prev, next) {
    if (next.isAuthenticated) {
      controller.start();
    } else {
      controller.stop();
    }
  }, fireImmediately: true);
  ref.onDispose(controller.dispose);
});
