import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'core/auth.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Инициализация локали для intl (DateFormat + символы). Делаем до runApp,
  // иначе `_DayTab` и другие экраны с DateFormat('…', 'ru') падают с
  // `LocaleDataException: Locale data has not been initialized`.
  await initializeDateFormatting('ru_RU');
  await initializeDateFormatting('ru');

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();
    const opts = WindowOptions(
      size: Size(1280, 800),
      minimumSize: Size(900, 600),
      center: true,
      title: 'CaféOS',
      backgroundColor: Colors.transparent,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.normal,
      fullScreen: true,
    );
    await windowManager.waitUntilReadyToShow(opts, () async {
      await windowManager.show();
      await windowManager.focus();
      // На некоторых системах fullScreen в WindowOptions применяется
      // не сразу — дублируем явным вызовом, плюс максимизируем как
      // fallback, если fullscreen не поддержан (Linux без WM и т.п.).
      await windowManager.maximize();
      await windowManager.setFullScreen(true);
    });
  }

  // На каждом запуске приложения пользователь должен проходить
  // авторизацию заново — токены/сессии не восстанавливаем. Это важно
  // для общих терминалов в кафе: предыдущая смена/кассир не должны
  // автоматически «подхватываться» новым пользователем.
  final container = ProviderContainer();
  try {
    await container.read(authServiceProvider).clear();
  } catch (_) {
    // На системах без keyring (libsecret заблокирован/отсутствует)
    // flutter_secure_storage может бросать; не валим запуск приложения.
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const CafeosApp(),
    ),
  );
}
