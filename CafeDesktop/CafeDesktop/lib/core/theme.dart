import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Цветовая палитра (Material 3). Используется и светлой, и тёмной темой.
class AppColors {
  AppColors._();

  // Brand
  static const Color primary = Color(0xFF2E7D6B);
  static const Color primaryDark = Color(0xFF1F5A4D);
  static const Color accent = Color(0xFFE8A33D);

  // Light neutrals (bg/surface/border/text)
  static const Color bg = Color(0xFFF5F6F8);
  static const Color surface = Colors.white;
  static const Color border = Color(0xFFE1E4E8);
  static const Color textPrimary = Color(0xFF1F2430);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textMuted = Color(0xFF9CA3AF);

  // Dark neutrals
  static const Color bgDark = Color(0xFF0F1419);
  static const Color surfaceDark = Color(0xFF1A2028);
  static const Color surfaceDark2 = Color(0xFF232B35);
  static const Color borderDark = Color(0xFF2E3642);
  static const Color textPrimaryDark = Color(0xFFE8ECEF);
  static const Color textSecondaryDark = Color(0xFFB4BEC9);
  static const Color textMutedDark = Color(0xFF7C8693);

  // Semantic
  static const Color success = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFED6C02);
  static const Color danger = Color(0xFFC62828);
  static const Color info = Color(0xFF0277BD);

  // Order statuses — используется StatusChip
  static const Color statusOpen = Color(0xFF1976D2);
  static const Color statusInProgress = Color(0xFFED6C02);
  static const Color statusClosed = Color(0xFF2E7D32);
  static const Color statusCancelled = Color(0xFF9E9E9E);

  /// Основной цвет текста, корректный и для светлой, и для тёмной темы.
  /// Использовать вместо хардкода `AppColors.textPrimary`, иначе
  /// в тёмной теме надписи сливаются с фоном.
  static Color textPrimaryOf(BuildContext ctx) =>
      Theme.of(ctx).brightness == Brightness.dark
          ? textPrimaryDark
          : textPrimary;
}

class AppTextStyles {
  AppTextStyles._();

  static const TextStyle h1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
  );
  static const TextStyle h2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle h3 = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle body = TextStyle(fontSize: 14);
  // цвета приглушённых стилей не задаём жёстко — иначе они сливаются с тёмной
  // темой; реальный цвет берётся из `DefaultTextStyle`/`TextTheme` активной темы.
  static const TextStyle bodyMuted = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
  );
  static const TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
  );

  /// Более «серый» оттенок текущей темы — для приглушённой подписи.
  static TextStyle bodyMutedOf(BuildContext ctx) => TextStyle(
        fontSize: 14,
        color: Theme.of(ctx).brightness == Brightness.dark
            ? AppColors.textSecondaryDark
            : AppColors.textSecondary,
      );

  static TextStyle captionOf(BuildContext ctx) => TextStyle(
        fontSize: 12,
        color: Theme.of(ctx).brightness == Brightness.dark
            ? AppColors.textMutedDark
            : AppColors.textMuted,
      );
}

/// Системный шрифт Windows "Segoe UI" уверенно рендерит ₼ (манат), € и т.д.
/// На macOS/Linux fallback на SF Pro/Noto Sans — тоже с манатом.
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
    primary: AppColors.primary,
    surface: AppColors.surface,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    fontFamily: Platform.isWindows ? _primaryFontFamily : null,
    fontFamilyFallback: _fontFallback,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
      fontFamilyFallback: _fontFallback,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: 1,
      space: 1,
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
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.borderDark),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.borderDark),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.borderDark,
      thickness: 1,
      space: 1,
    ),
  );
}

/// Режим темы: system/light/dark. Сохраняется в SharedPreferences.
class AppThemeController extends StateNotifier<ThemeMode> {
  AppThemeController() : super(ThemeMode.system) {
    unawaited(_load());
  }

  static const _key = 'cafeos.theme_mode';

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    final v = sp.getString(_key);
    state = switch (v) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> set(ThemeMode m) async {
    state = m;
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
}

final themeModeProvider =
    StateNotifierProvider<AppThemeController, ThemeMode>(
  (_) => AppThemeController(),
);
