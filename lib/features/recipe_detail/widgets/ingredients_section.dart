import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/food_emoji.dart';
import '../../../models/recipe.dart';

/// Scalable ingredient list section (servings stepper + unit toggle + per-ingredient rows).
/// The at-a-glance ingredient/equipment chips are shown above in RecipeDetailScreen.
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
        // ── Stepper + Toggle ──────────────────────────────────────────────
        _ServingsControl(
          servings: servings,
          isUS: isUS,
          onServingsChanged: onServingsChanged,
          onUnitChanged: onUnitChanged,
        ),

        // ── Ingredients ───────────────────────────────────────────────────
        if (recipe.ingredients.isNotEmpty) ...[
          const SizedBox(height: 20),
          _SectionLabel('INGREDIENTS'),
          const SizedBox(height: 10),
          ...recipe.ingredients.map((ingredient) {
            final scaledAmount = ingredient.formatAmount(
              servings: servings,
              baseServings: recipe.servings,
              isUS: isUS,
            );
            final emoji = FoodEmoji.forIngredient(ingredient.name);
            return _IngredientRow(
              emoji: emoji,
              name: ingredient.name,
              amount: scaledAmount,
            );
          }),
        ],
      ],
    );
  }
}

// ── Section label ─────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AppTypography.labelSmall.copyWith(
        color: AppColors.textMuted,
        letterSpacing: 1.4,
        fontWeight: FontWeight.w700,
        fontSize: 11,
      ),
    );
  }
}

// ── Servings + toggle row ────────────────────────────────────────────────────

class _ServingsControl extends StatelessWidget {
  final int servings;
  final bool isUS;
  final ValueChanged<int> onServingsChanged;
  final ValueChanged<bool> onUnitChanged;

  const _ServingsControl({
    required this.servings,
    required this.isUS,
    required this.onServingsChanged,
    required this.onUnitChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // − count + stepper with "Servings" label
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _RoundButton(
              label: '−',
              enabled: servings > 1,
              onTap: () => onServingsChanged(servings - 1),
            ),
            const SizedBox(width: 10),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$servings',
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkForestGreen,
                    fontSize: 18,
                    height: 1.0,
                  ),
                ),
                Text(
                  servings == 1 ? 'Serving' : 'Servings',
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            _RoundButton(
              label: '+',
              enabled: servings < 10,
              onTap: () => onServingsChanged(servings + 1),
            ),
          ],
        ),

        // Metric / US pill toggle
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppColors.lightGreenChip.withAlpha(180),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _UnitTab(label: 'Metric', isSelected: !isUS,
                  onTap: () => onUnitChanged(false)),
              _UnitTab(label: 'US', isSelected: isUS,
                  onTap: () => onUnitChanged(true)),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Round +/− button ─────────────────────────────────────────────────────────

class _RoundButton extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _RoundButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: enabled ? AppColors.darkForestGreen : AppColors.borderLight,
            width: 1.5,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              height: 1.0,
              color: enabled ? AppColors.darkForestGreen : AppColors.borderLight,
            ),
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
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.sagePrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          style: AppTypography.labelSmall.copyWith(
            color: isSelected ? Colors.white : AppColors.darkForestGreen,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

// ── Ingredient row ────────────────────────────────────────────────────────────

class _IngredientRow extends StatelessWidget {
  final String emoji;
  final String name;
  final String amount;
  final bool showDivider;

  const _IngredientRow({
    required this.emoji,
    required this.name,
    required this.amount,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Row(
          children: [
            // Emoji in a soft circle
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.lightGreenChip.withAlpha(180),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(emoji, style: const TextStyle(fontSize: 17)),
              ),
            ),
            const SizedBox(width: 12),
            // Name
            Expanded(
              child: Text(
                name,
                style: AppTypography.bodyMedium.copyWith(
                  color: AppColors.darkForestGreen,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
            // Amount
            Text(
              amount,
              style: AppTypography.labelMedium.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Equipment chip ────────────────────────────────────────────────────────────

class _EquipmentChip extends StatelessWidget {
  final String item;
  const _EquipmentChip({required this.item});

  @override
  Widget build(BuildContext context) {
    final emoji = FoodEmoji.forEquipment(item);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 6),
          Text(
            item,
            style: AppTypography.labelMedium.copyWith(
              color: AppColors.darkForestGreen,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
