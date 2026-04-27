import 'package:flutter/material.dart';

import '../theme.dart';

/// Пилюля-кнопка с возможностью активного/неактивного состояния.
class PillButton extends StatelessWidget {
  final String label;
  final String? emoji;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;
  final Color? activeColor;
  final double fontSize;
  final EdgeInsets padding;

  const PillButton({
    super.key,
    required this.label,
    this.emoji,
    this.icon,
    this.selected = false,
    this.onTap,
    this.activeColor,
    this.fontSize = 15,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    final ac = activeColor ?? AppColors.gold;
    final bg = selected ? ac.withValues(alpha: 0.18) : AppColors.surface;
    final border = selected ? ac : AppColors.border2;
    final color = selected ? ac : AppColors.text;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border, width: selected ? 1.5 : 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: fontSize + 2, color: color),
                const SizedBox(width: 6),
              ],
              Text(label,
                  style: TextStyle(
                      color: color,
                      fontSize: fontSize,
                      fontWeight: FontWeight.w600)),
              if (emoji != null) ...[
                const SizedBox(width: 6),
                Text(emoji!, style: TextStyle(fontSize: fontSize + 2)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Карточка секции / блока с золотой рамкой.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final BorderRadiusGeometry? radius;
  final bool outlined;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.color,
    this.radius,
    this.outlined = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: radius ?? BorderRadius.circular(14),
        border: outlined
            ? Border.all(color: AppColors.border2)
            : null,
      ),
      padding: padding,
      child: child,
    );
  }
}

/// Маленький ярлычок статуса.
class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const StatusChip({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Простой toast.
void showToast(BuildContext context, String message, {bool error = false}) {
  final color = error ? AppColors.red : AppColors.green;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message,
          style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      backgroundColor: AppColors.surface2,
      duration: const Duration(seconds: 3),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color),
      ),
    ),
  );
}

/// Индикатор онлайна.
class OnlineDot extends StatelessWidget {
  final bool online;
  final String label;
  const OnlineDot({super.key, required this.online, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: online ? AppColors.green : AppColors.red,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(label,
            style: TextStyle(color: AppColors.textDim, fontSize: 13)),
      ],
    );
  }
}
