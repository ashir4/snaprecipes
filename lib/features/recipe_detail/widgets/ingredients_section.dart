import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/tag_chip.dart';
import '../../../models/recipe.dart';

/// Ingredients and equipment section with interactive servings stepper and Metric/US toggle.
class IngredientsSection extends StatelessWidget {
  final Recipe recipe;
  final int servings;
  final bool isUS;
  final ValueChanged<int> onServingsChanged;
  final ValueChanged<bool> onUnitChanged;

  const IngredientsSection({
    super.key,
    required this.recipe,
    required this.servings,
    required this.isUS,
    required this.onServingsChanged,
    required this.onUnitChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Servings Stepper & Unit Segmented Toggle Controls
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 270;

              final stepper = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _StepperButton(
                    icon: Icons.remove_rounded,
                    onTap: servings > 1 ? () => onServingsChanged(servings - 1) : null,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$servings',
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.darkForestGreen,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'Servings',
                          style: AppTypography.labelSmall.copyWith(
                            fontSize: 10,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _StepperButton(
                    icon: Icons.add_rounded,
                    onTap: servings < 10 ? () => onServingsChanged(servings + 1) : null,
                  ),
                ],
              );

              final toggle = Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.lightGreenChip.withAlpha(160),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _UnitTab(
                      label: 'Metric',
                      isSelected: !isUS,
                      onTap: () => onUnitChanged(false),
                    ),
                    _UnitTab(
                      label: 'US',
                      isSelected: isUS,
                      onTap: () => onUnitChanged(true),
                    ),
                  ],
                ),
              );

              if (isNarrow) {
                return Column(
                  children: [
                    stepper,
                    const SizedBox(height: 8),
                    toggle,
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [stepper, toggle],
              );
            },
          ),
        ),

        const SizedBox(height: 18),

        // Ingredients List — hidden when empty
        if (recipe.ingredients.isNotEmpty) ...[
          Text(
            'INGREDIENTS (${recipe.ingredients.length})',
            style: AppTypography.labelMedium.copyWith(
              color: AppColors.textSecondary,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),

          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: recipe.ingredients.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final ingredient = recipe.ingredients[index];
              final scaledAmount = ingredient.formatAmount(
                servings: servings,
                baseServings: recipe.servings,
                isUS: isUS,
              );

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.darkForestGreen.withAlpha(8),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.sagePrimary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        ingredient.name,
                        style: AppTypography.bodyMedium.copyWith(
                          color: AppColors.darkForestGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      scaledAmount,
                      style: AppTypography.labelMedium.copyWith(
                        color: AppColors.sageDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],

        // Equipment Section
        if (recipe.equipment.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text(
            'EQUIPMENT',
            style: AppTypography.labelMedium.copyWith(
              color: AppColors.textSecondary,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: recipe.equipment.map((item) {
              return TagChip(
                label: item,
                icon: Icons.kitchen_rounded,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _StepperButton({
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isEnabled = onTap != null;
    return Material(
      color: isEnabled ? AppColors.lightGreenChip : AppColors.lightGreenChip.withAlpha(80),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(
            icon,
            size: 18,
            color: isEnabled ? AppColors.darkForestGreen : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _UnitTab extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _UnitTab({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.sagePrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: AppTypography.labelSmall.copyWith(
            color: isSelected ? Colors.white : AppColors.darkForestGreen,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
