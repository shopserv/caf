import 'package:flutter/widgets.dart';

/// Маленький набор утилит для адаптивной вёрстки.
///
/// Принципы:
///   * **phone**         — ширина < 600
///   * **landscape**     — телефон лёжа: 600..720 ИЛИ aspect > 1.6 при <900
///   * **tablet**        — 720..1100 (планшет, любая ориентация)
///   * **largeTablet**   — >= 1100 (большой планшет / Foldable открытый)
///
/// Эти флаги нужны, чтобы приложение одинаково удобно выглядело и на
/// узком телефоне (320–360 dp), и на телефоне в горизонтали, и на
/// 7"/10" планшетах.
class Breakpoints {
  static const double tablet = 720;
  static const double largeTablet = 1100;
}

extension ResponsiveContext on BuildContext {
  Size get _size => MediaQuery.sizeOf(this);

  bool get isPhone => _size.width < Breakpoints.tablet;
  bool get isTablet => _size.width >= Breakpoints.tablet;
  bool get isLargeTablet => _size.width >= Breakpoints.largeTablet;
  bool get isLandscape => _size.width > _size.height;

  /// Кол-во колонок для адаптивной сетки. Базовая: phone=2, tablet=3,
  /// largeTablet=4. Параметром можно поднять/опустить базу для
  /// конкретной плотности контента.
  int gridColumns({int phone = 2, int tablet = 3, int largeTablet = 4}) {
    if (_size.width >= Breakpoints.largeTablet) return largeTablet;
    if (_size.width >= Breakpoints.tablet) return tablet;
    return phone;
  }

  /// Для модальных диалогов: ширина «прижата» к экрану и не вылезает за
  /// края на узких телефонах.
  double dialogWidth({double max = 360}) {
    final w = _size.width - 48; // -16 левый отступ, -16 правый, -16 запас
    return w < max ? w.clamp(0, max).toDouble() : max;
  }
}
