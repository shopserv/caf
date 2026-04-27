import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import 'core/theme.dart';
import 'router/app_router.dart';
import 'widgets/idle_logout_guard.dart';

class CafeosApp extends ConsumerStatefulWidget {
  const CafeosApp({super.key});

  @override
  ConsumerState<CafeosApp> createState() => _CafeosAppState();
}

class _CafeosAppState extends ConsumerState<CafeosApp> with WindowListener {
  bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  @override
  void initState() {
    super.initState();
    if (_isDesktop) {
      windowManager.addListener(this);
    }
  }

  @override
  void dispose() {
    if (_isDesktop) {
      windowManager.removeListener(this);
    }
    super.dispose();
  }

  /// Когда пользователь восстановил окно после `windowManager.minimize()`,
  /// возвращаем его обратно в fullscreen — иначе оно открывается в
  /// обычном оконном размере (1280×800 из WindowOptions), что выглядит
  /// как «программа сама уменьшилась».
  @override
  void onWindowRestore() async {
    if (!_isDesktop) return;
    try {
      // Небольшая задержка — даём WM завершить анимацию восстановления,
      // иначе setFullScreen(true) может «проглотиться» на некоторых
      // версиях Windows (особенно при Alt+Tab или клике по панели задач).
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await windowManager.setFullScreen(true);
    } catch (_) {/* ignore */}
    try {
      await windowManager.focus();
    } catch (_) {/* ignore */}
  }

  /// Дополнительная страховка на случай, если onWindowRestore не
  /// сработал (например, восстановление из трея вручную) — при
  /// получении фокуса убеждаемся, что окно всё ещё в fullscreen.
  @override
  void onWindowFocus() async {
    if (!_isDesktop) return;
    try {
      final fs = await windowManager.isFullScreen();
      if (!fs && !(await windowManager.isMinimized())) {
        await windowManager.setFullScreen(true);
      }
    } catch (_) {/* ignore */}
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(goRouterProvider);
    final mode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'CaféOS',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: mode,
      routerConfig: router,
      // Локализация: без этих делегатов showDatePicker / showTimePicker
      // падают с "No MaterialLocalizations found".
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('ru'),
        Locale('en'),
      ],
      locale: const Locale('ru'),
      builder: (context, child) =>
          IdleLogoutGuard(child: child ?? const SizedBox.shrink()),
    );
  }
}
