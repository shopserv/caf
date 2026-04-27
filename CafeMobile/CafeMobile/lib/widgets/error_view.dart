import 'package:flutter/material.dart';

import '../core/theme.dart';

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 32, color: AppColors.danger),
            const SizedBox(height: 12),
            Text(
              'Ошибка загрузки данных',
              style: AppText.h3.copyWith(color: AppColors.textPrimaryOf(context)) ,
            ),
            const SizedBox(height: 6),
            Text(
              '$error',
              style: AppText.muted(context),
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Повторить'),
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
