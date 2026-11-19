import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/tag_chip.dart';
import '../../data/recipes_provider.dart';
import '../../models/recipe.dart';
import 'widgets/ingredients_section.dart';
import 'widgets/note_section.dart';
import 'widgets/nutrition_card.dart';
import 'widgets/reviews_section.dart';
import 'widgets/save_to_cookbook_bottom_sheet.dart';
import 'widgets/steps_section.dart';
import 'widgets/video_section.dart';

/// Full interactive Recipe Detail Screen with ASMR video player, scalable ingredients,
/// step tracking, nutrition donut chart, personal notes, and social actions.
class RecipeDetailScreen extends ConsumerStatefulWidget {
  final String? recipeId;

  const RecipeDetailScreen({
    super.key,
    this.recipeId,
  });

  @override
  ConsumerState<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends ConsumerState<RecipeDetailScreen> {
  late int _servings;
  bool _isUS = false;
  final Set<int> _completedSteps = {};

  @override
  void initState() {
    super.initState();
    _servings = 1;
  }

  /// Returns true if any nutrition value is non-zero (card is worth showing).
  bool _hasNutritionData(Recipe recipe) {
    final n = recipe.nutrition;
    return n.calories > 0 ||
        n.protein > 0 ||
        n.carbs > 0 ||
        n.fat > 0 ||
        n.sugar > 0 ||
        n.fiber > 0 ||
        n.sodium > 0;
  }

  void _shareRecipe(Recipe recipe) {
    final buffer = StringBuffer();
    buffer.writeln('${recipe.name} (${recipe.category.label})');
    buffer.writeln('Prep Time: ${recipe.prepTimeFormatted} • Difficulty: ${recipe.difficulty.label}');
    buffer.writeln('Servings: $_servings');
    buffer.writeln();
    buffer.writeln('INGREDIENTS:');
    for (final ing in recipe.ingredients) {
      final amt = ing.formatAmount(
        servings: _servings,
        baseServings: recipe.servings,
        isUS: _isUS,
      );
      buffer.writeln('• ${ing.name}: $amt');
    }
    buffer.writeln();
    buffer.writeln('STEPS:');
    for (int i = 0; i < recipe.steps.length; i++) {
      buffer.writeln('${i + 1}. ${recipe.steps[i]}');
    }
    buffer.writeln();
    buffer.writeln('Made with Snap Recipe 🍃');

    SharePlus.instance.share(
      ShareParams(
        text: buffer.toString(),
        subject: recipe.name,
      ),
    );
  }

  Future<void> _openFacebook() async {
    final uri = Uri.parse(AppConstants.facebookPageUrl);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Facebook link.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Facebook link.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipesAsync = ref.watch(recipesProvider);
    final recipe = ref.watch(recipeByIdProvider(widget.recipeId ?? ''));

    // Show spinner while stream hasn't emitted yet
    if (recipesAsync.isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.creamBackground,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.sagePrimary),
        ),
      );
    }

    if (recipe == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Recipe Details')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.search_off_rounded, size: 64, color: AppColors.textMuted),
              const SizedBox(height: 16),
              Text('Recipe Not Found', style: AppTypography.titleLarge),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => context.pop(),
                child: const Text('Back to Recipes'),
              ),
            ],
          ),
        ),
      );
    }

    final isFavorite = ref.watch(
      favoriteRecipeIdsProvider.select((set) => set.contains(recipe.id)),
    );

    // Initial servings sync with recipe's baseline if not altered
    final currentServings = _servings == 1 && recipe.servings > 1 ? recipe.servings : _servings;
    final scaledNutrition = recipe.nutrition.scale(
      servings: currentServings,
      baseServings: recipe.servings,
    );

    return Scaffold(
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Top Video / Poster Player with Floating Action Buttons
            VideoSection(
              recipe: recipe,
              onBackTap: () => context.pop(),
              isFavorite: isFavorite,
              onFavoriteTap: () {
                ref.read(favoriteRecipeIdsProvider.notifier).toggleFavorite(recipe.id);
              },
              onSaveToCookbookTap: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (context) => SaveToCookbookBottomSheet(recipeId: recipe.id),
                );
              },
            ),

            // 2. Info & Content Section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Recipe Name
                  Text(
                    recipe.name,
                    style: AppTypography.displayMedium.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 24,
                      height: 1.25,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Tags Wrap
                  if (recipe.tags.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: recipe.tags.map((tag) {
                        return TagChip(
                          label: tag,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Meta Row: Category, Prep Time, Difficulty
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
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
                        Expanded(
                          child: _MetaBadge(
                            icon: Icons.category_rounded,
                            label: recipe.category.label,
                          ),
                        ),
                        Container(width: 1, height: 18, color: AppColors.borderLight),
                        Expanded(
                          child: _MetaBadge(
                            icon: Icons.access_time_rounded,
                            label: recipe.prepTimeFormatted,
                          ),
                        ),
                        Container(width: 1, height: 18, color: AppColors.borderLight),
                        Expanded(
                          child: _MetaBadge(
                            icon: Icons.bolt_rounded,
                            label: recipe.difficulty.label,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // 3–5. Scalable Ingredients & Equipment — hidden when empty
                  if (recipe.ingredients.isNotEmpty) ...[
                    IngredientsSection(
                      recipe: recipe,
                      servings: currentServings,
                      isUS: _isUS,
                      onServingsChanged: (val) {
                        setState(() {
                          _servings = val;
                        });
                      },
                      onUnitChanged: (val) {
                        setState(() {
                          _isUS = val;
                        });
                      },
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 6. Nutrition Facts — hidden when all macros are zero
                  if (_hasNutritionData(recipe)) ...[
                    NutritionCard(
                      nutrition: scaledNutrition,
                      servings: currentServings,
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 7. Numbered Instructions — hidden when empty
                  if (recipe.steps.isNotEmpty) ...[
                    StepsSection(
                      steps: recipe.steps,
                      completedSteps: _completedSteps,
                      onToggleStep: (index) {
                        setState(() {
                          if (_completedSteps.contains(index)) {
                            _completedSteps.remove(index);
                          } else {
                            _completedSteps.add(index);
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 8. Personal Note Section
                  NoteSection(recipeId: recipe.id),

                  const SizedBox(height: 24),

                  // 9. Reviews Section
                  ReviewsSection(recipeId: recipe.id),

                  const SizedBox(height: 24),

                  // 10. Bottom Actions: Share & Watch on Facebook
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _shareRecipe(recipe),
                          icon: const Icon(Icons.share_rounded, size: 18, color: Colors.white),
                          label: const Text('Share Recipe'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.sagePrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _openFacebook,
                          icon: const Icon(
                            Icons.video_library_rounded,
                            size: 18,
                            color: AppColors.sagePrimary,
                          ),
                          label: const Text(
                            'Watch on FB',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.sagePrimary, width: 1.5),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 30),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaBadge({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 14, color: AppColors.sagePrimary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            style: AppTypography.labelSmall.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.darkForestGreen,
              fontSize: 11,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
