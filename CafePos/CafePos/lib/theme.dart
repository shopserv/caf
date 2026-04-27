import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Палитра CaféOS — синхронизирована с десктопной версией
/// (`flutter_cafeos/lib/core/theme.dart`).
///
/// На сенсорном POS-терминале по-умолчанию активна **тёмная** тема —
/// в зале со столиков она читается лучше при разном освещении.
/// Светлая Material-3 тема тоже доступна и переключается из настроек.
///
/// Старые имена цветов (`gold`, `surface2`, `text`, `green`, `red`,
/// `blue` и т.п.) оставлены как алиасы для обратной совместимости —
/// чтобы не переписывать каждый из 25 dart-файлов POS.
class AppColors {
  AppColors._();

  // ---------- Brand / десктопная палитра ----------
  static const Color primary = Color(0xFF2E7D6B);
  static const Color primaryDark = Color(0xFF1F5A4D);
  static const Color accent = Color(0xFFE8A33D);

  // ---------- Light neutrals ----------
  static const Color bgLight = Color(0xFFF5F6F8);
  static const Color surfaceLight = Colors.white;
  static const Color surfaceLight2 = Color(0xFFEFF1F4);
  static const Color borderLight = Color(0xFFE1E4E8);
  static const Color textPrimaryLight = Color(0xFF1F2430);
  static const Color textSecondaryLight = Color(0xFF6B7280);
  static const Color textMutedLight = Color(0xFF9CA3AF);

  // ---------- Dark neutrals (наш фактический фон POS-терминала) ----------
  static const Color bgDark = Color(0xFF0F1419);
  static const Color surfaceDark = Color(0xFF1A2028);
  static const Color surfaceDark2 = Color(0xFF232B35);
  static const Color surfaceDark3 = Color(0xFF2C3540);
  static const Color borderDark = Color(0xFF2E3642);
  static const Color textPrimaryDark = Color(0xFFE8ECEF);
  static const Color textSecondaryDark = Color(0xFFB4BEC9);
  static const Color textMutedDark = Color(0xFF7C8693);

  // ---------- Семантические ----------
  static const Color success = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFED6C02);
  static const Color danger = Color(0xFFC62828);
  static const Color info = Color(0xFF0277BD);

  // Order statuses (как в десктопе)
  static const Color statusOpen = Color(0xFF1976D2);
  static const Color statusInProgress = Color(0xFFED6C02);
  static const Color statusClosed = Color(0xFF2E7D32);
  static const Color statusCancelled = Color(0xFF9E9E9E);

  // ---------- Динамические алиасы (зависят от выбранной темы) ----------
  // Раньше эти поля были `static const Color` и «приклеены» к тёмной
  // палитре — поэтому при переключении на светлую тему все экраны
  // продолжали быть чёрными (Theme переключал только Material-виджеты,
  // а захардкоженные `Container(color: AppColors.bg)` оставались dark).
  //
  // Теперь они мутируют на лету через `applyMode(...)`. Это не const,
  // поэтому ВСЕ места `const Widget(...AppColors.bg...)` пришлось
  // снять с const (компиляция Dart валит const-выражение со
  // ссылкой на нон-const поле — компилятор ловит за нас).
  static Color bg = bgDark;
  static Color surface = surfaceDark;
  static Color surface2 = surfaceDark2;
  static Color surface3 = surfaceDark3;
  static Color border = borderDark;
  static Color border2 = borderDark;
  static Color text = textPrimaryDark;
  static Color textDim = textSecondaryDark;
  static Color textMuted = textMutedDark;

  /// Применяет тему к динамическим алиасам — вызывается из
  /// AppThemeController.set/_load. После этого `notifyListeners`
  /// перерисовывает MaterialApp, и все экраны видят новые значения
  /// `AppColors.bg/surface/text/...`.
  static void applyMode(ThemeMode mode, Brightness systemBrightness) {
    final dark = mode == ThemeMode.dark ||
        (mode == ThemeMode.system && systemBrightness == Brightness.dark);
    if (dark) {
      bg = bgDark;
      surface = surfaceDark;
      surface2 = surfaceDark2;
      surface3 = surfaceDark3;
      border = borderDark;
      border2 = borderDark;
      text = textPrimaryDark;
      textDim = textSecondaryDark;
      textMuted = textMutedDark;
    } else {
      bg = bgLight;
      surface = surfaceLight;
      surface2 = surfaceLight2;
      surface3 = surfaceLight2;
      border = borderLight;
      border2 = borderLight;
      text = textPrimaryLight;
      textDim = textSecondaryLight;
      textMuted = textMutedLight;
    }
  }

  // Десктоп использует gold как accent, primary — teal. POS исторически
  // использует gold для кнопок «Принять/ИТОГО/выделение», поэтому gold
  // оставляем как accent, а не подменяем на teal.
  static const Color gold = accent;
  static const Color goldLight = Color(0xFFF1B95E);
  static const Color goldDark = Color(0xFFB07D26);
  static const Color goldGlow = Color(0x33E8A33D);

  static const Color green = success;
  static const Color red = danger;
  static const Color blue = info;

  /// Возвращает основной цвет текста, корректный для текущей темы.
  static Color textPrimaryOf(BuildContext ctx) =>
      Theme.of(ctx).brightness == Brightness.dark
          ? textPrimaryDark
          : textPrimaryLight;
}

/// Текстовые стили — повторяют десктопные (`AppTextStyles`).
class AppTextStyles {
  AppTextStyles._();

  static const TextStyle h1 = TextStyle(fontSize: 28, fontWeight: FontWeight.w700);
  static const TextStyle h2 = TextStyle(fontSize: 22, fontWeight: FontWeight.w600);
  static const TextStyle h3 = TextStyle(fontSize: 18, fontWeight: FontWeight.w600);
  static const TextStyle body = TextStyle(fontSize: 14);
  static const TextStyle bodyMuted = TextStyle(fontSize: 14, fontWeight: FontWeight.w400);
  static const TextStyle caption = TextStyle(fontSize: 12, fontWeight: FontWeight.w400);

  static TextStyle bodyMutedOf(BuildContext ctx) => TextStyle(
        fontSize: 14,
        color: Theme.of(ctx).brightness == Brightness.dark
            ? AppColors.textSecondaryDark
            : AppColors.textSecondaryLight,
      );

  static TextStyle captionOf(BuildContext ctx) => TextStyle(
        fontSize: 12,
        color: Theme.of(ctx).brightness == Brightness.dark
            ? AppColors.textMutedDark
            : AppColors.textMutedLight,
      );
}

const String _primaryFontFamily = 'Segoe UI';
const List<String> _fontFallback = <String>[
  'Segoe UI',
  'SF Pro Text',
  'Noto Sans',
  'Roboto',
  'Arial',
];

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: Brightness.light,
    primary: AppColors.primary,
    surface: AppColors.surfaceLight,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bgLight,
    fontFamily: Platform.isWindows ? _primaryFontFamily : null,
    fontFamilyFallback: _fontFallback,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.textPrimaryLight,
      displayColor: AppColors.textPrimaryLight,
      fontFamilyFallback: _fontFallback,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surfaceLight,
      foregroundColor: AppColors.textPrimaryLight,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: AppColors.surfaceLight,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.borderLight),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceLight,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.borderLight),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.borderLight),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.borderLight,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.textPrimaryLight,
      contentTextStyle: TextStyle(color: Colors.white),
    ),
  );
}

ThemeData buildDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: Brightness.dark,
    primary: AppColors.primary,
    surface: AppColors.surfaceDark,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bgDark,
    canvasColor: AppColors.bgDark,
    fontFamily: Platform.isWindows ? _primaryFontFamily : null,
    fontFamilyFallback: _fontFallback,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.textPrimaryDark,
      displayColor: AppColors.textPrimaryDark,
      fontFamilyFallback: _fontFallback,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surfaceDark,
      foregroundColor: AppColors.textPrimaryDark,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: AppColors.surfaceDark,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.borderDark),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceDark2,
      hintStyle: const TextStyle(color: AppColors.textMutedDark),
      labelStyle: const TextStyle(color: AppColors.textSecondaryDark),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.borderDark),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.borderDark),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.black,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textPrimaryDark,
        side: const BorderSide(color: AppColors.borderDark),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.borderDark,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.surfaceDark2,
      contentTextStyle: TextStyle(color: AppColors.textPrimaryDark),
    ),
    iconTheme: const IconThemeData(color: AppColors.textPrimaryDark),
  );
}

/// Контроллер темы — light / dark / system. Сохраняет выбор в
/// SharedPreferences. На сенсорном POS-терминале по-умолчанию dark.
class AppThemeController extends ChangeNotifier {
  AppThemeController() {
    unawaited(_load());
  }

  static const _key = 'cafepos.theme_mode';

  ThemeMode _mode = ThemeMode.dark;
  ThemeMode get mode => _mode;

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    final v = sp.getString(_key);
    _mode = switch (v) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
    AppColors.applyMode(_mode, _systemBrightness());
    notifyListeners();
  }

  Future<void> set(ThemeMode m) async {
    _mode = m;
    AppColors.applyMode(_mode, _systemBrightness());
    notifyListeners();
    final sp = await SharedPreferences.getInstance();
    await sp.setString(
      _key,
      switch (m) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      },
    );
  }

  Brightness _systemBrightness() {
    final view = WidgetsBinding.instance.platformDispatcher;
    return view.platformBrightness;
  }
}
