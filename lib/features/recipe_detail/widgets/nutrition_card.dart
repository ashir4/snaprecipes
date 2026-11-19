import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../models/nutrition.dart';

/// Nutrition breakdown card with interactive donut chart and macronutrient summary.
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
    // Macro colors
    const proteinColor = Color(0xFF689F38); // Forest/Lime green
    const carbsColor = Color(0xFFFFA000); // Warm amber
    const fatColor = Color(0xFFE64A19); // Terracotta orange

    final protein = nutrition.protein;
    final carbs = nutrition.carbs;
    final fat = nutrition.fat;
    final totalMacros = protein + carbs + fat;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkForestGreen.withAlpha(10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Nutrition Facts',
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.lightGreenChip,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'For $servings serving${servings > 1 ? 's' : ''}',
                  style: AppTypography.labelSmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkForestGreen,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Top Row: Donut Chart + Macro Rows
          Row(
            children: [
              // Donut Chart with Calories in center
              SizedBox(
                width: 110,
                height: 110,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 36,
                        startDegreeOffset: -90,
                        sections: totalMacros > 0
                            ? [
                                PieChartSectionData(
                                  color: proteinColor,
                                  value: protein > 0 ? protein : 0.01,
                                  title: '',
                                  radius: 14,
                                ),
                                PieChartSectionData(
                                  color: carbsColor,
                                  value: carbs > 0 ? carbs : 0.01,
                                  title: '',
                                  radius: 14,
                                ),
                                PieChartSectionData(
                                  color: fatColor,
                                  value: fat > 0 ? fat : 0.01,
                                  title: '',
                                  radius: 14,
                                ),
                              ]
                            : [
                                PieChartSectionData(
                                  color: AppColors.lightGreenChip,
                                  value: 1,
                                  title: '',
                                  radius: 14,
                                ),
                              ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${nutrition.calories}',
                          style: AppTypography.titleLarge.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                            height: 1.0,
                          ),
                        ),
                        Text(
                          'kcal',
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.textMuted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 18),

              // Macro Details
              Expanded(
                child: Column(
                  children: [
                    _MacroRow(
                      color: proteinColor,
                      label: 'Protein',
                      value: nutrition.proteinFormatted,
                    ),
                    const SizedBox(height: 8),
                    _MacroRow(
                      color: carbsColor,
                      label: 'Carbs',
                      value: nutrition.carbsFormatted,
                    ),
                    const SizedBox(height: 8),
                    _MacroRow(
                      color: fatColor,
                      label: 'Fat',
                      value: nutrition.fatFormatted,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.borderLight),
          const SizedBox(height: 14),

          // Secondary Nutrients: Sugar, Fiber, Sodium
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _MicroNutrientItem(
                label: 'Sugar',
                value: nutrition.sugarFormatted,
              ),
              _MicroNutrientItem(
                label: 'Fiber',
                value: nutrition.fiberFormatted,
              ),
              _MicroNutrientItem(
                label: 'Sodium',
                value: nutrition.sodiumFormatted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MacroRow extends StatelessWidget {
  final Color color;
  final String label;
  final String value;

  const _MacroRow({
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodySmall.copyWith(
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ),
        Text(
          value,
          style: AppTypography.labelMedium.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class _MicroNutrientItem extends StatelessWidget {
  final String label;
  final String value;

  const _MicroNutrientItem({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: AppTypography.labelSmall.copyWith(
            color: AppColors.textMuted,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: AppTypography.labelMedium.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.darkForestGreen,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}
