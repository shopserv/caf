import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'auth.dart';

/// Статус подключения к серверу — опрашиваем `/auth/heartbeat` каждые 15 секунд.
/// При двух подряд провалах принудительно выкидываем пользователя из сессии.
enum ServerLink { online, offline }

class _NetworkMonitor {
  _NetworkMonitor(this._ref);

  final Ref _ref;
  Timer? _timer;
  int _failureCount = 0;
  bool _disposed = false;

  static const _interval = Duration(seconds: 15);
  static const _maxFailures = 2;

  void start() {
    if (_disposed) return;
    stop();
    unawaited(_ping());
    _timer = Timer.periodic(_interval, (_) => _ping());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _failureCount = 0;
    _ref.read(serverLinkStateProvider.notifier).state = ServerLink.online;
  }

  Future<void> _ping() async {
    final session = _ref.read(authSessionProvider);
    if (!session.isAuthenticated) {
      stop();
      return;
    }
    try {
      final api = _ref.read(apiClientProvider);
      await api.dio.post('/auth/heartbeat');
      _failureCount = 0;
      _ref.read(serverLinkStateProvider.notifier).state = ServerLink.online;
    } on DioException catch (e) {
      // 401 → отдельный обработчик в ApiClient уже выкинет на login.
      if (e.response?.statusCode == 401) return;

      _failureCount += 1;
      _ref.read(serverLinkStateProvider.notifier).state = ServerLink.offline;
      if (_failureCount >= _maxFailures) {
        await _ref
            .read(authSessionProvider.notifier)
            .forceLogout(reason: 'Соединение с сервером потеряно');
        stop();
      }
    } catch (_) {
      _failureCount += 1;
      _ref.read(serverLinkStateProvider.notifier).state = ServerLink.offline;
      if (_failureCount >= _maxFailures) {
        await _ref
            .read(authSessionProvider.notifier)
            .forceLogout(reason: 'Соединение с сервером потеряно');
        stop();
      }
    }
  }

  void dispose() {
    _disposed = true;
    stop();
  }
}

final serverLinkStateProvider = StateProvider<ServerLink>((_) => ServerLink.online);

final networkMonitorProvider = Provider<void>((ref) {
  final monitor = _NetworkMonitor(ref);
  ref.listen<AuthSession>(authSessionProvider, (prev, next) {
    if (next.isAuthenticated) {
      monitor.start();
    } else {
      monitor.stop();
    }
  }, fireImmediately: true);
  ref.onDispose(monitor.dispose);
});
