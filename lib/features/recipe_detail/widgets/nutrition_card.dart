import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../models/nutrition.dart';

/// Nutrition breakdown card matching the professional reference design:
/// - Circular donut chart (calories in center)
/// - Macro rows with emoji icons + colored dot
/// - Secondary nutrients (Sugar, Fiber, Sodium) with emoji icons, listed as rows
class NutritionCard extends StatelessWidget {
  final Nutrition nutrition;
  final int servings;

  const NutritionCard({
    super.key,
    required this.nutrition,
    required this.servings,
  });

  @override
  Widget build(BuildContext context) {
    const proteinColor = Color(0xFF689F38);
    const carbsColor   = Color(0xFFFFA000);
    const fatColor     = Color(0xFFE64A19);

    final protein    = nutrition.protein;
    final carbs      = nutrition.carbs;
    final fat        = nutrition.fat;
    final totalMacros = protein + carbs + fat;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkForestGreen.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ───────────────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'NUTRITION FACTS',
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textMuted,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'For $servings serving${servings > 1 ? 's' : ''}',
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textMuted,
                      fontStyle: FontStyle.italic,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ── Donut chart + main macros ─────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Donut
              SizedBox(
                width: 100,
                height: 100,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 33,
                        startDegreeOffset: -90,
                        sections: totalMacros > 0
                            ? [
                                PieChartSectionData(
                                  color: proteinColor,
                                  value: protein > 0 ? protein : 0.01,
                                  title: '',
                                  radius: 13,
                                ),
                                PieChartSectionData(
                                  color: carbsColor,
                                  value: carbs > 0 ? carbs : 0.01,
                                  title: '',
                                  radius: 13,
                                ),
                                PieChartSectionData(
                                  color: fatColor,
                                  value: fat > 0 ? fat : 0.01,
                                  title: '',
                                  radius: 13,
                                ),
                              ]
                            : [
                                PieChartSectionData(
                                  color: AppColors.lightGreenChip,
                                  value: 1,
                                  title: '',
                                  radius: 13,
                                ),
                              ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${nutrition.calories}',
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            height: 1.0,
                            color: AppColors.darkForestGreen,
                          ),
                        ),
                        Text(
                          'Calories',
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.textMuted,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 20),

              // Main macros with emoji
              Expanded(
                child: Column(
                  children: [
                    _MacroRow(
                      emoji: '🫀',
                      dotColor: proteinColor,
                      label: 'Protein',
                      value: nutrition.proteinFormatted,
                    ),
                    const SizedBox(height: 10),
                    _MacroRow(
                      emoji: '🌾',
                      dotColor: carbsColor,
                      label: 'Carbs',
                      value: nutrition.carbsFormatted,
                    ),
                    const SizedBox(height: 10),
                    _MacroRow(
                      emoji: '🧈',
                      dotColor: fatColor,
                      label: 'Fat',
                      value: nutrition.fatFormatted,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          Divider(height: 1, color: AppColors.borderLight.withAlpha(160)),
          const SizedBox(height: 10),

          // ── Secondary nutrients as rows with emoji ────────────────────
          _MicroRow(emoji: '🍬', label: 'Sugar',  value: nutrition.sugarFormatted),
          _MicroRow(emoji: '🥦', label: 'Fiber',  value: nutrition.fiberFormatted),
          _MicroRow(emoji: '🧂', label: 'Sodium', value: nutrition.sodiumFormatted),
        ],
      ),
    );
  }
}

// ── Macro row (emoji + colored dot + label + value) ──────────────────────────

class _MacroRow extends StatelessWidget {
  final String emoji;
  final Color dotColor;
  final String label;
  final String value;

  const _MacroRow({
    required this.emoji,
    required this.dotColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 14)),
        const SizedBox(width: 6),
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ),
        Text(
          value,
          style: AppTypography.labelMedium.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: AppColors.darkForestGreen,
          ),
        ),
      ],
    );
  }
}

// ── Secondary nutrient row ───────────────────────────────────────────────────

class _MicroRow extends StatelessWidget {
  final String emoji;
  final String label;
  final String value;

  const _MicroRow({
    required this.emoji,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ),
          Text(
            value,
            style: AppTypography.labelMedium.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: AppColors.darkForestGreen,
            ),
          ),
        ],
      ),
    );
  }
}
