import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as status;

/// WebSocket клиент для realtime-событий CafeOS.
///
/// Автоматически переподключается при обрыве.
class WsClient {
  final String host;
  final int port;
  final String clientId;
  final String userName;
  final String role;

  WebSocketChannel? _channel;
  final _controller = StreamController<Map<String, dynamic>>.broadcast();
  bool _running = false;
  Timer? _reconnect;

  WsClient({
    required this.host,
    required this.port,
    required this.clientId,
    required this.userName,
    required this.role,
  });

  Stream<Map<String, dynamic>> get events => _controller.stream;

  String get _url {
    final u = Uri.encodeQueryComponent(userName);
    final r = Uri.encodeQueryComponent(role);
    return 'ws://$host:$port/ws/$clientId?user=$u&role=$r';
  }

  void start() {
    if (_running) return;
    _running = true;
    _connect();
  }

  void _connect() {
    if (!_running) return;
    try {
      final ch = WebSocketChannel.connect(Uri.parse(_url));
      _channel = ch;
      ch.stream.listen(
        _onMessage,
        onDone: _onClosed,
        onError: (_) => _onClosed(),
        cancelOnError: true,
      );
    } catch (_) {
      _onClosed();
    }
  }

  void _onMessage(dynamic raw) {
    try {
      final decoded = jsonDecode(raw.toString());
      if (decoded is Map) {
        _controller.add(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
  }

  void _onClosed() {
    _channel = null;
    if (!_running) return;
    _reconnect?.cancel();
    _reconnect = Timer(const Duration(seconds: 5), _connect);
  }

  Future<void> stop() async {
    _running = false;
    _reconnect?.cancel();
    try {
      await _channel?.sink.close(status.goingAway);
    } catch (_) {}
    _channel = null;
  }

  void dispose() {
    stop();
    _controller.close();
  }
}
