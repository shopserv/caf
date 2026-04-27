import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Единые адаптивные брейкпоинты для всего приложения.
/// Значения специально подобраны так, чтобы 900×600 укладывалось в medium
/// (не compact) — при 900 px NavigationRail в свернутом виде + контент.
enum Breakpoint { compact, medium, expanded, large }

extension BreakpointX on Breakpoint {
  bool get isCompact => this == Breakpoint.compact;
  bool get isAtLeastMedium =>
      this == Breakpoint.medium ||
      this == Breakpoint.expanded ||
      this == Breakpoint.large;
  bool get isAtLeastExpanded =>
      this == Breakpoint.expanded || this == Breakpoint.large;
  bool get isLarge => this == Breakpoint.large;
}

class AppBreakpoints {
  AppBreakpoints._();

  /// <700 — только гамбургер + шапка (узкие окна, вертикальный планшет).
  static const double compactMax = 700;

  /// 700–1100 — свёрнутый NavigationRail (только иконки) + контент.
  static const double mediumMax = 1100;

  /// 1100–1440 — расширенный rail с подписями.
  static const double expandedMax = 1440;

  /// >1440 — расширенный rail, wider padding, больше колонок в сетках.

  static Breakpoint of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);

  static Breakpoint fromWidth(double width) {
    if (width < compactMax) return Breakpoint.compact;
    if (width < mediumMax) return Breakpoint.medium;
    if (width < expandedMax) return Breakpoint.expanded;
    return Breakpoint.large;
  }

  /// Количество колонок для гридов (KPI, столы и т.п.).
  /// Базовое правило: 1 / 2 / 3 / 4 для compact / medium / expanded / large.
  static int columns(
    Breakpoint bp, {
    int compact = 1,
    int medium = 2,
    int expanded = 3,
    int large = 4,
  }) {
    switch (bp) {
      case Breakpoint.compact:
        return compact;
      case Breakpoint.medium:
        return medium;
      case Breakpoint.expanded:
        return expanded;
      case Breakpoint.large:
        return large;
    }
  }

  /// Горизонтальный отступ контента — меньше на узких окнах.
  static EdgeInsets pagePadding(Breakpoint bp) {
    switch (bp) {
      case Breakpoint.compact:
        return const EdgeInsets.all(12);
      case Breakpoint.medium:
        return const EdgeInsets.all(16);
      case Breakpoint.expanded:
      case Breakpoint.large:
        return const EdgeInsets.all(20);
    }
  }
}

/// Адаптивные ограничения для модальных диалогов.
///
/// Нужно потому, что почти все диалоги в коде писались под 1920×1080 с
/// захардкоженными `BoxConstraints(maxWidth: 1100, maxHeight: 800)` и т.п.
/// На ноутбучных 1366×768 такие диалоги вылазили за экран и
/// контент обрезался без скролла. Этот хелпер ужимает ограничения до
/// реального вьюпорта (минус отступы Material `Dialog` и таскбар).
///
/// Использование:
/// ```dart
/// ConstrainedBox(
///   constraints: adaptiveDialogConstraints(
///     context, maxWidth: 1100, maxHeight: 800),
///   child: ...,
/// )
/// ```
BoxConstraints adaptiveDialogConstraints(
  BuildContext context, {
  required double maxWidth,
  required double maxHeight,
  double horizontalInset = 32,
  double verticalInset = 64,
}) {
  final size = MediaQuery.sizeOf(context);
  // Зазор от краёв экрана: 16 px с каждой стороны для горизонтали и
  // ~32 px сверху/снизу под заголовок окна и таскбар.
  final w = math.min(maxWidth, size.width - horizontalInset);
  final h = math.min(maxHeight, size.height - verticalInset);
  return BoxConstraints(
    maxWidth: w.clamp(280.0, maxWidth),
    maxHeight: h.clamp(240.0, maxHeight),
  );
}

/// Хелпер: показать диалог как bottom-sheet на compact и как диалог на остальных.
/// Возвращает результат, возвращённый `builder`-ом через Navigator.pop.
Future<T?> showAdaptiveSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  final bp = AppBreakpoints.of(context);
  if (bp.isCompact) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      showDragHandle: true,
      builder: builder,
    );
  }
  return showDialog<T>(
    context: context,
    builder: (ctx) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: builder(ctx),
      ),
    ),
  );
}
