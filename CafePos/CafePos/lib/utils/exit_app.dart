import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

/// Корректное закрытие POS. Раньше использовался
/// `windowManager.destroy()` — это аварийный сброс окна, на Windows
/// в fullscreen он ронял Flutter Engine, и пользователь видел
/// «программа крашится при выходе».
///
/// Теперь действуем как в десктопе:
/// 1. Выходим из fullscreen (иначе close() в полноэкранном режиме
///    оставляет чёрный экран).
/// 2. Снимаем preventClose, если он был установлен.
/// 3. Просим окно закрыться (`close`) — нормальный путь, Flutter
///    проводит teardown.
/// 4. Если через 700 мс процесс жив — добиваем `exit(0)`. Для
///    киоска/POS это допустимо.
Future<void> exitApp() async {
  if (kIsWeb) return;
  try {
    if (Platform.isAndroid || Platform.isIOS) {
      await SystemNavigator.pop();
      return;
    }
  } catch (_) {/* ignore */}
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    try {
      await windowManager.setFullScreen(false);
    } catch (_) {/* ignore */}
    try {
      await windowManager.setPreventClose(false);
    } catch (_) {/* ignore */}
    try {
      await windowManager.close();
    } catch (_) {/* ignore */}
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }
  try {
    exit(0);
  } catch (_) {/* ignore */}
}
