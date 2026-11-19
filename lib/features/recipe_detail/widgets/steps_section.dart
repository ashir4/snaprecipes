import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

/// Interactive numbered steps section with tap-to-complete checkmarks and strikethroughs.
class StepsSection extends StatelessWidget {
  final List<String> steps;
  final Set<int> completedSteps;
  final ValueChanged<int> onToggleStep;

  const StepsSection({
    super.key,
    required this.steps,
    required this.completedSteps,
    required this.onToggleStep,
  });

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'INSTRUCTIONS (${steps.length} STEPS)',
                style: AppTypography.labelMedium.copyWith(
                  color: AppColors.textSecondary,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (completedSteps.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  '${completedSteps.length}/${steps.length} Done',
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.sagePrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: steps.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final isDone = completedSteps.contains(index);
            final stepText = steps[index];

            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                color: isDone ? AppColors.lightGreenChip.withAlpha(90) : AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isDone ? AppColors.sageLight.withAlpha(120) : Colors.transparent,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.darkForestGreen.withAlpha(isDone ? 4 : 8),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => onToggleStep(index),
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Step number or check badge
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: isDone ? AppColors.sagePrimary : AppColors.lightGreenChip,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: isDone
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  )
                                : Text(
                                    '${index + 1}',
                                    style: AppTypography.labelSmall.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.darkForestGreen,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        // Step description text
                        Expanded(
                          child: Text(
                            stepText,
                            style: AppTypography.bodyMedium.copyWith(
                              color: isDone ? AppColors.textMuted : AppColors.darkForestGreen,
                              decoration: isDone ? TextDecoration.lineThrough : null,
                              decorationColor: AppColors.textMuted,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
