import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/models/models.dart';

/// Цветной чип под статус заказа/стола/любой enum.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  factory StatusChip.order(OrderStatus status) {
    switch (status) {
      case OrderStatus.newOrder:
        return const StatusChip(label: 'Новый', color: AppColors.statusOpen);
      case OrderStatus.cooking:
        return const StatusChip(label: 'Готовится', color: AppColors.statusInProgress);
      case OrderStatus.ready:
        return const StatusChip(label: 'Готов', color: AppColors.info);
      case OrderStatus.paid:
        return const StatusChip(label: 'Оплачен', color: AppColors.statusClosed);
      case OrderStatus.debt:
        return const StatusChip(label: 'В долг', color: AppColors.warning);
      case OrderStatus.free:
        return const StatusChip(label: 'Бесплатно', color: AppColors.textMuted);
      case OrderStatus.cancelled:
        return const StatusChip(label: 'Отменён', color: AppColors.statusCancelled);
    }
  }

  factory StatusChip.table(TableStatus status) {
    switch (status) {
      case TableStatus.empty:
        return const StatusChip(label: 'Свободен', color: AppColors.success);
      case TableStatus.occupied:
        return const StatusChip(label: 'Занят', color: AppColors.danger);
      case TableStatus.reserved:
        return const StatusChip(label: 'Резерв', color: AppColors.warning);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
