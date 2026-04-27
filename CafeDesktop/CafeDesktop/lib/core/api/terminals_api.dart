import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';

/// Активный терминал (сессия пользователя).
class TerminalSession {
  const TerminalSession({
    required this.sessionId,
    required this.user,
    required this.role,
    this.clientId,
    this.ip,
    this.since,
  });

  final int sessionId;
  final String user;
  final String role;
  final String? clientId;
  final String? ip;
  final DateTime? since;

  factory TerminalSession.fromJson(Map<String, dynamic> j) {
    DateTime? dt;
    final raw = j['since'];
    if (raw is String && raw.isNotEmpty) {
      try {
        dt = DateTime.parse(raw);
      } catch (_) {}
    }
    return TerminalSession(
      sessionId: j['session_id'] as int? ?? 0,
      user: j['user']?.toString() ?? '—',
      role: j['role']?.toString() ?? '—',
      clientId: j['client_id']?.toString(),
      ip: j['ip']?.toString(),
      since: dt,
    );
  }
}

/// `GET /auth/active-sessions` — список активных терминалов.
class TerminalsApi {
  TerminalsApi(this._api);
  final ApiClient _api;

  Future<List<TerminalSession>> active() async {
    final res = await _api.dio.get('/auth/active-sessions');
    final data = res.data as Map<String, dynamic>;
    return ((data['sessions'] as List?) ?? const [])
        .map((e) => TerminalSession.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

final terminalsApiProvider = Provider<TerminalsApi>(
    (ref) => TerminalsApi(ref.watch(apiClientProvider)));

final activeTerminalsProvider =
    FutureProvider.autoDispose<List<TerminalSession>>(
        (ref) => ref.watch(terminalsApiProvider).active());
