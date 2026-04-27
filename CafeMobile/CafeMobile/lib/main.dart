import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/api_client.dart';
import 'core/auth.dart';
import 'core/network_status.dart';
import 'core/theme.dart';
import 'router/router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await initializeDateFormatting('ru');

  final container = ProviderContainer();
  final cfg = await ApiConfig.load();
  container.read(apiConfigProvider.notifier).state = cfg;
  await container.read(authSessionProvider.notifier).restore();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const CafeOSApp(),
    ),
  );
}

class CafeOSApp extends ConsumerWidget {
  const CafeOSApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final router = ref.watch(goRouterProvider);
    // Активируем мониторинг соединения сразу — он стартует при логине.
    ref.watch(networkMonitorProvider);

    return MaterialApp.router(
      title: 'CaféOS',
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ru'), Locale('en')],
      locale: const Locale('ru'),
    );
  }
}
