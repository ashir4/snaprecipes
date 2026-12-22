import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../data/category_repository.dart';
import '../../data/network_provider.dart';
import '../../data/recipe_repository.dart';
import '../../data/recipes_provider.dart';
import '../../data/review_repository.dart';
import '../../models/recipe.dart';
import '../auth/admin_provider.dart';
import '../auth/auth_service.dart';
import '../home/recipe_of_the_day_provider.dart';
import '../preferences/default_units_provider.dart';
import 'widgets/ingredients_section.dart';
import 'widgets/note_section.dart';
import 'widgets/nutrition_card.dart';
import 'widgets/review_sheet.dart';
import 'widgets/reviews_section.dart';
import 'widgets/steps_section.dart';
import 'widgets/video_section.dart';

/// Full interactive Recipe Detail Screen.
/// Layout: video → name → meta → full scalable ingredient list →
/// nutrition → steps → notes → reviews → share buttons.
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
    // Read default units once at build time; in-recipe changes are purely local.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _isUS = ref.read(defaultUnitsProvider));
        if (widget.recipeId != null && widget.recipeId!.isNotEmpty) {
          ref.read(seenRecipeIdsProvider.notifier).markSeen(widget.recipeId!);
        }
      }
    });
  }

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

  void _shareRecipe(Recipe recipe, String categoryLabel) {
    final buffer = StringBuffer();
    buffer.writeln('${recipe.name} ($categoryLabel)');
    buffer.writeln('Prep: ${recipe.prepTimeFormatted} • ${recipe.difficulty.label}');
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
    SharePlus.instance.share(ShareParams(text: buffer.toString(), subject: recipe.name));
  }

  @override
  Widget build(BuildContext context) {
    final recipesAsync = ref.watch(recipesProvider);
    final recipe = ref.watch(recipeByIdProvider(widget.recipeId ?? ''));

    if (recipesAsync.isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.creamBackground,
        body: Center(child: CircularProgressIndicator(color: AppColors.sagePrimary)),
      );
    }

    if (recipe == null) {
      return Scaffold(
        backgroundColor: AppColors.creamBackground,
        appBar: AppBar(title: const Text('Recipe Details')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.search_off_rounded, size: 64, color: AppColors.textMuted),
              const SizedBox(height: 16),
              Text('Recipe Not Found', style: AppTypography.titleLarge),
              const SizedBox(height: 8),
              ElevatedButton(onPressed: () => context.pop(), child: const Text('Go Back')),
            ],
          ),
        ),
      );
    }

    final isSaved = ref.watch(isRecipeSavedProvider(recipe.id));
    final isAdmin = ref.watch(isAdminProvider);
    final myReview = ref.watch(myReviewProvider(recipe.id));
    final categoryModel = ref.watch(categoryByIdProvider(recipe.category));
    final categoryLabel = '${categoryModel.emoji} ${categoryModel.name}';
    final currentServings =
        _servings == 1 && recipe.servings > 1 ? recipe.servings : _servings;
    final scaledNutrition =
        recipe.nutrition.scale(servings: currentServings, baseServings: recipe.servings);

    final todayStr = ref.watch(recipeDayKeyProvider);
    final isFeaturedToday = recipe.featuredDate?.trim() == todayStr;

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: ResponsiveContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            // ── 1. Video / poster with floating buttons ───────────────────
            VideoSection(
              recipe: recipe,
              onBackTap: () => context.pop(),
              isFeaturedToday: isFeaturedToday,
              onFeaturedTap: isAdmin
                  ? () async {
                      if (isFeaturedToday) {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: AppColors.surfaceWhite,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20)),
                            title: Text('Remove Recipe of the Day?',
                                style: AppTypography.titleMedium),
                            content: Text(
                              'Remove "${recipe.name}" from today\'s featured Recipe of the Day?',
                              style: AppTypography.bodyMedium,
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancel',
                                    style: TextStyle(color: AppColors.textSecondary)),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.sagePrimary,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Remove'),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true && context.mounted) {
                          await ref.read(recipeRepositoryProvider).clearFeaturedDate(recipe.id);
                          if (context.mounted) {
                            showAppSnackBar(context, 'Removed from Recipe of the Day', type: AppSnackBarType.info);
                          }
                        }
                      } else {
                        final existing = await ref.read(recipeRepositoryProvider).getRecipeByFeaturedDate(todayStr, excludeRecipeId: recipe.id);
                        if (existing != null && context.mounted) {
                          final replaceConfirmed = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              backgroundColor: AppColors.surfaceWhite,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20)),
                              title: Text('Replace Recipe of the Day?',
                                  style: AppTypography.titleMedium),
                              content: Text(
                                'Recipe "${existing.name}" is already today\'s Recipe of the Day. Do you want to replace it with "${recipe.name}"?',
                                style: AppTypography.bodyMedium,
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Cancel',
                                      style: TextStyle(color: AppColors.textSecondary)),
                                ),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.sagePrimary,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Replace'),
                                ),
                              ],
                            ),
                          );
                          if (replaceConfirmed != true || !context.mounted) return;
                          await ref.read(recipeRepositoryProvider).clearFeaturedDate(existing.id);
                        }
                        if (context.mounted) {
                          await ref.read(recipeRepositoryProvider).setFeaturedDate(recipe.id, todayStr);
                          if (context.mounted) {
                            showAppSnackBar(context, 'Set as Recipe of the Day ✓', type: AppSnackBarType.success);
                          }
                        }
                      }
                    }
                  : null,
              onEditTap: isAdmin
                  ? () => context.push('/admin/edit-recipe/${recipe.id}')
                  : null,
              onDeleteTap: isAdmin
                  ? () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: AppColors.surfaceWhite,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                          title: Text('Delete "${recipe.name}"?',
                              style: AppTypography.titleMedium),
                          content: Text(
                            'This recipe will be permanently deleted.',
                            style: AppTypography.bodyMedium,
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancel',
                                  style: TextStyle(color: AppColors.textSecondary)),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Delete',
                                  style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true && context.mounted) {
                        await ref.read(recipeRepositoryProvider).deleteRecipe(recipe.id);
                        if (context.mounted) {
                          context.pop();
                          showAppSnackBar(
                            context,
                            'Recipe deleted successfully',
                            type: AppSnackBarType.info,
                          );
                        }
                      }
                    }
                  : null,
            ),

            // ── 2. Name + meta ────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Recipe name + Red Heart (Save to Cookbook)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          recipe.name,
                          style: AppTypography.displayMedium.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 24,
                            height: 1.25,
                            color: AppColors.darkForestGreen,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceWhite,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.darkForestGreen.withAlpha(12),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: IconButton(
                          padding: const EdgeInsets.all(8),
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            isSaved
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: isSaved ? AppColors.favoriteRed : AppColors.textMuted,
                            size: 24,
                          ),
                          onPressed: () => handleHeartTap(context, ref, recipe.id),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Meta row: white card — category | prep time | difficulty
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _MetaBadge(
                            icon: Icons.category_rounded,
                            label: categoryLabel,
                          ),
                        ),
                        Container(width: 1, height: 16, color: AppColors.borderLight),
                        Expanded(
                          child: _MetaBadge(
                            icon: Icons.access_time_rounded,
                            label: recipe.prepTimeFormatted,
                          ),
                        ),
                        Container(width: 1, height: 16, color: AppColors.borderLight),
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
                ],
              ),
            ),

            // ── 3. Full scalable ingredient list (stepper + amounts) ──────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (recipe.ingredients.isNotEmpty) ...[
                    IngredientsSection(
                      recipe: recipe,
                      servings: currentServings,
                      isUS: _isUS,
                      onServingsChanged: (val) => setState(() => _servings = val),
                      onUnitChanged: (val) => setState(() => _isUS = val),
                    ),
                    const SizedBox(height: 28),
                  ],

                  // ── 5. Nutrition Facts ──────────────────────────────────
                  if (_hasNutritionData(recipe)) ...[
                    NutritionCard(
                        nutrition: scaledNutrition, servings: currentServings),
                    const SizedBox(height: 28),
                  ],

                  // ── 6. Instructions ─────────────────────────────────────
                  if (recipe.steps.isNotEmpty) ...[
                    StepsSection(
                      steps: recipe.steps,
                      completedSteps: _completedSteps,
                      onToggleStep: (index) => setState(() {
                        if (_completedSteps.contains(index)) {
                          _completedSteps.remove(index);
                        } else {
                          _completedSteps.add(index);
                        }
                      }),
                    ),
                    const SizedBox(height: 28),
                  ],

                  // ── 7. Personal Note ────────────────────────────────────
                  NoteSection(recipeId: recipe.id),
                  const SizedBox(height: 28),

                  // ── 8. Reviews ──────────────────────────────────────────
                  ReviewsSection(recipeId: recipe.id),
                  const SizedBox(height: 28),

                  // ── 9. Share + Write a Review ──────────────────────────────
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _shareRecipe(recipe, categoryLabel),
                          icon: const Icon(Icons.share_rounded,
                              size: 18, color: Colors.white),
                          label: const Text(
                            'Share Recipe',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.sagePrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            if (!isDeviceOnline(ref)) {
                              showAppSnackBar(context, 'Connect to the internet to do this', type: AppSnackBarType.info);
                              return;
                            }
                            final user = ref.read(authStateProvider).value;
                            if (user == null) {
                              context.push('/auth/email-sign-in');
                              return;
                            }
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (_) => ReviewSheet(
                                recipeId: recipe.id,
                                existing: myReview,
                              ),
                            );
                          },
                          icon: Icon(
                            myReview == null
                                ? Icons.rate_review_outlined
                                : Icons.edit_rounded,
                            size: 18,
                            color: AppColors.sagePrimary,
                          ),
                          label: Text(
                            myReview == null ? 'Write a Review' : 'Edit Your Review',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.sagePrimary,
                            side: const BorderSide(
                                color: AppColors.sagePrimary, width: 1.5),
                            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 36),
                ],
              ),
            ),
          ],
        ),
        ),
        ),
      ),
    );
  }
}

// ── Meta badge ────────────────────────────────────────────────────────────────

class _MetaBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MetaBadge({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 13, color: AppColors.sagePrimary),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: AppTypography.labelSmall.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.darkForestGreen,
              fontSize: 11,
              letterSpacing: 0.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
