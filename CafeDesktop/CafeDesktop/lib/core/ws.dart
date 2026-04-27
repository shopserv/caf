import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'api_client.dart';
import 'auth.dart';

/// Сырое WebSocket-событие. Сервер шлёт `{"event": "<name>", ...payload}`.
/// Наш слой оставляет `type == event` и прокидывает всю карту как payload.
class WsEvent {
  const WsEvent({required this.type, required this.payload});

  final String type;
  final Map<String, dynamic> payload;
}

/// Известные типы событий (см. server/main.py). Константы помогают слушателям
/// не ошибаться в строках.
class WsEvents {
  WsEvents._();
  static const String orderCreated = 'order_created';
  static const String orderStatusChanged = 'order_status_changed';
  static const String orderPaid = 'order_paid';
  static const String orderUpdated = 'order_updated';
  static const String orderItemCancelled = 'order_item_cancelled';
  static const String tableStatusChanged = 'table_status_changed';
  static const String stockLowChanged = 'stock_low_changed';
  static const String debtsChanged = 'debts_changed';
  static const String shiftOpened = 'shift_opened';
  static const String shiftClosed = 'shift_closed';
  static const String clientConnected = 'client_connected';
  static const String clientDisconnected = 'client_disconnected';
}

/// Подключается к `ws://<host>/ws/{client_id}?token=<jwt>`. С версии Stage 15
/// сервер валидирует JWT и берёт user/role из payload
/// — подмена через query больше не работает. Переподключается раз в
/// 5 секунд после разрыва.
class WsClient {
  WsClient({
    required this.baseUrl,
    required this.clientId,
    required this.userName,
    required this.role,
    required this.token,
  });

  final String baseUrl;
  final String clientId;
  final String userName;
  final String role;
  final String token;

  WebSocketChannel? _channel;
  final _controller = StreamController<WsEvent>.broadcast();
  bool _closed = false;
  bool _connecting = false;

  Stream<WsEvent> get events => _controller.stream;

  Future<void> connect() async {
    if (_closed || _connecting || _channel != null) return;
    _connecting = true;
    try {
      final ch = WebSocketChannel.connect(_buildUri());
      _channel = ch;
      ch.stream.listen(
        _onMessage,
        onError: (_) => _scheduleReconnect(),
        onDone: _scheduleReconnect,
        cancelOnError: true,
      );
    } finally {
      _connecting = false;
    }
  }

  void _onMessage(dynamic msg) {
    try {
      final decoded = jsonDecode(msg as String) as Map<String, dynamic>;
      final type = decoded['event'] as String? ?? 'unknown';
      _controller.add(WsEvent(type: type, payload: decoded));
    } catch (_) {
      // битые сообщения игнорируем
    }
  }

  Uri _buildUri() {
    final isHttps = baseUrl.startsWith('https');
    final scheme = isHttps ? 'wss' : 'ws';
    final host = baseUrl.replaceFirst(RegExp(r'^https?://'), '');
    final cleanHost = host.replaceAll(RegExp(r'/api/?$'), '');
    return Uri.parse(
      '$scheme://$cleanHost/ws/$clientId'
      '?token=${Uri.encodeQueryComponent(token)}',
    );
  }

  void _scheduleReconnect() {
    if (_closed) return;
    _channel = null;
    Future.delayed(const Duration(seconds: 5), connect);
  }

  /// Отправить «своё» событие (например, пинг).
  void send(Map<String, dynamic> data) {
    _channel?.sink.add(jsonEncode(data));
  }

  Future<void> dispose() async {
    _closed = true;
    await _channel?.sink.close();
    await _controller.close();
  }
}

/// Провайдер WS-клиента. Сбрасывается при смене сессии/config.
final wsClientProvider = Provider<WsClient?>((ref) {
  final session = ref.watch(authSessionProvider);
  if (!session.isAuthenticated) return null;

  final config = ref.watch(apiConfigProvider);
  final user = session.user!;
  final token = session.token;
  if (token == null || token.isEmpty) return null;

  final client = WsClient(
    baseUrl: config.baseUrl,
    clientId: 'desktop-${user.userId}-${DateTime.now().millisecondsSinceEpoch}',
    userName: user.fullName.isNotEmpty ? user.fullName : user.username,
    role: user.role,
    token: token,
  );
  client.connect();
  ref.onDispose(client.dispose);
  return client;
});
