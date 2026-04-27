import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:window_manager/window_manager.dart';

import 'screens/login_screen.dart';
import 'state/app_state.dart';
import 'state/cart_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Сенсорные терминалы обычно landscape-ориентированы.
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
    DeviceOrientation.portraitUp,
  ]);

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();
    const opts = WindowOptions(
      size: Size(1366, 768),
      minimumSize: Size(1024, 640),
      center: true,
      title: 'CafeOS POS',
      backgroundColor: Colors.black,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.hidden,
      fullScreen: true,
    );
    await windowManager.waitUntilReadyToShow(opts, () async {
      await windowManager.setFullScreen(true);
      await windowManager.show();
      await windowManager.focus();
    });
  }

  await initializeDateFormatting('ru_RU');
  runApp(const CafeOsApp());
}

class CafeOsApp extends StatefulWidget {
  const CafeOsApp({super.key});

  @override
  State<CafeOsApp> createState() => _CafeOsAppState();
}

class _CafeOsAppState extends State<CafeOsApp> with WindowListener {
  bool get _isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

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

  /// Когда пользователь нажал «Свернуть», мы выходим из fullscreen, а
  /// при разворачивании окна обратно — снова включаем fullscreen.
  /// Без этого после восстановления окно оставалось в обычном
  /// размере, и было видно панель задач Windows.
  @override
  void onWindowRestore() async {
    if (!_isDesktop) return;
    try {
      await windowManager.setFullScreen(true);
    } catch (_) {}
    try {
      await windowManager.focus();
    } catch (_) {}
  }

  /// На некоторых WM `setFullScreen(false) → minimize()` оставлял окно
  /// без фокуса и интерфейс «зависал» (Flutter не получает события
  /// мыши). Принудительно фокусируем окно после фокуса.
  @override
  void onWindowFocus() async {
    if (!_isDesktop) return;
    try {
      // Если окно вернули в обычный режим вручную (не из minimize),
      // тоже принудительно растянем на полный экран.
      final isFs = await windowManager.isFullScreen();
      if (!isFs && !(await windowManager.isMinimized())) {
        await windowManager.setFullScreen(true);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()..loadSettings()),
        ChangeNotifierProvider(create: (_) => CartState()),
        ChangeNotifierProvider(create: (_) => AppThemeController()),
      ],
      // Слушаем контроллер темы — переключение из настроек
      // мгновенно перерисовывает MaterialApp с новой ThemeData.
      child: Consumer<AppThemeController>(
        builder: (_, themeCtl, __) => MaterialApp(
          title: 'CafeOS POS',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: themeCtl.mode,
          home: const LoginScreen(),
        ),
      ),
    );
  }
}
