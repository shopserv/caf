import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Заглушка экрана, который появится на последующих этапах миграции.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.title,
    required this.stage,
    required this.description,
    this.icon = Icons.construction,
  });

  final String title;
  final String stage;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 64, color: AppColors.textMuted),
                const SizedBox(height: 16),
                Text(title, style: AppTextStyles.h2),
                const SizedBox(height: 4),
                Text(stage,
                    style: AppTextStyles.bodyMuted,
                    textAlign: TextAlign.center),
                const SizedBox(height: 16),
                Text(description,
                    style: AppTextStyles.body,
                    textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
