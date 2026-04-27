import 'package:dio/dio.dart';

/// Достаёт человекочитаемое сообщение из ошибки API.
///
/// FastAPI возвращает ошибки в формате `{"detail": "..."}` (или массив
/// объектов для 422). Мы хотим показывать пользователю именно `detail`,
/// а не сырой текст вроде «DioException [bad response]».
String apiErrorText(Object error, {String fallback = 'Ошибка'}) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
      if (detail is List && detail.isNotEmpty) {
        // 422: [{loc:[...], msg:"...", type:"..."}]
        final msgs = <String>[];
        for (final d in detail) {
          if (d is Map && d['msg'] is String) {
            msgs.add(d['msg'] as String);
          }
        }
        if (msgs.isNotEmpty) return msgs.join('; ');
      }
      if (data['message'] is String) return data['message'] as String;
    }
    if (data is String && data.isNotEmpty) return data;
    final code = error.response?.statusCode;
    if (code != null) {
      return '$fallback (HTTP $code)';
    }
    final m = error.message;
    if (m != null && m.isNotEmpty) return '$fallback: $m';
    return fallback;
  }
  final s = error.toString();
  if (s.isEmpty) return fallback;
  return s;
}
