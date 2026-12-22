import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/category_repository.dart';
import '../../data/recipes_provider.dart';
import '../../models/recipe.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'app_network_image.dart';
import 'new_badge.dart';
import 'tag_chip.dart';

/// Reusable horizontal recipe tile with thumbnail, ingredient summary, type chip, and favorite button.
class RecipeTile extends ConsumerWidget {
  final Recipe recipe;
  final VoidCallback onTap;

  const RecipeTile({
    super.key,
    required this.recipe,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSaved = ref.watch(isRecipeSavedProvider(recipe.id));
    final isNew = ref.watch(isNewRecipeProvider(recipe));
    final categoryModel = ref.watch(categoryByIdProvider(recipe.category));

    // Short summary of ingredients (e.g. "Strawberries, Banana, Almond Milk...")
    final ingredientSummary = recipe.ingredients.take(3).map((e) => e.name).join(', ');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkForestGreen.withAlpha(12),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // Left thumbnail image with optional NEW badge
                Stack(
                  children: [
                    RecipeImage(
                      recipe: recipe,
                      width: 76,
                      height: 76,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    if (isNew)
                      const Positioned(
                        top: 4,
                        left: 4,
                        child: NewBadge(),
                      ),
                  ],
                ),
                const SizedBox(width: 12),

                // Center info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.name,
                        style: AppTypography.titleSmall.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        ingredientSummary,
                        style: AppTypography.bodySmall.copyWith(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          TagChip(
                            label: '${categoryModel.emoji} ${categoryModel.name}',
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.access_time_rounded,
                                size: 12,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                recipe.prepTimeFormatted,
                                style: AppTypography.labelSmall.copyWith(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 4),

                // Right small heart icon button
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  icon: TweenAnimationBuilder<double>(
                    key: ValueKey(isSaved),
                    tween: Tween<double>(begin: 0.8, end: 1.0),
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutBack,
                    builder: (context, scale, child) {
                      return Transform.scale(
                        scale: scale,
                        child: Icon(
                          isSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          color: isSaved ? AppColors.favoriteRed : AppColors.textMuted,
                          size: 20,
                        ),
                      );
                    },
                  ),
                  splashRadius: 18,
                  onPressed: () => handleHeartTap(context, ref, recipe.id),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
