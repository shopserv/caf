import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../core/theme.dart';

/// Универсальный прямоугольник-скелетон с shimmer-эффектом.
class Skeleton extends StatelessWidget {
  const Skeleton({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 6,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.surface,
      highlightColor: AppColors.surface.withValues(alpha: 0.45),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white, // окрашивается шиммером
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

/// Скелетон-копия KPI-карточки.
class KpiSkeleton extends StatelessWidget {
  const KpiSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Skeleton(width: 36, height: 36, radius: 8),
                SizedBox(width: 10),
                Expanded(child: Skeleton(width: double.infinity, height: 14)),
              ],
            ),
            SizedBox(height: 16),
            Skeleton(width: 140, height: 24, radius: 4),
            SizedBox(height: 8),
            Skeleton(width: 100, height: 11, radius: 4),
          ],
        ),
      ),
    );
  }
}

/// Скелетон-строка для списков (заказов/столов/позиций).
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({super.key, this.count = 5});

  final int count;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, __) => const Card(
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Skeleton(width: 60, height: 18, radius: 4),
                  SizedBox(width: 12),
                  Skeleton(width: 80, height: 20, radius: 10),
                  Spacer(),
                  Skeleton(width: 80, height: 18, radius: 4),
                ],
              ),
              SizedBox(height: 8),
              Skeleton(width: double.infinity, height: 12, radius: 4),
            ],
          ),
        ),
      ),
    );
  }
}
