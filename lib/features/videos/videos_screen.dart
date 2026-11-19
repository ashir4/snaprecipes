import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

class VideosScreen extends StatelessWidget {
  const VideosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Videos'),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.lightGreenChip,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_circle_fill_rounded,
                size: 48,
                color: AppColors.sagePrimary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Videos',
              style: AppTypography.displayMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Short AI-generated ASMR drink preparation feeds',
              style: AppTypography.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

