import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/category_repository.dart';
import '../../data/recipes_provider.dart';
import '../../models/recipe.dart';
import '../preferences/default_units_provider.dart';
import 'widgets/ingredients_section.dart';
import 'widgets/note_section.dart';
import 'widgets/nutrition_card.dart';
import 'widgets/reviews_section.dart';
import 'widgets/save_to_cookbook_bottom_sheet.dart';
import 'widgets/steps_section.dart';
import 'widgets/video_section.dart';

/// Full interactive Recipe Detail Screen.
/// Layout: video → name → tags → meta → ingredient chips (at-a-glance)
/// → equipment chips → divider → full scalable ingredient list →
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

  Future<void> _openFacebook() async {
    final uri = Uri.parse(AppConstants.facebookPageUrl);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Could not open Facebook link.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Could not open Facebook link.')));
      }
    }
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

    final isFavorite =
        ref.watch(favoriteRecipeIdsProvider.select((set) => set.contains(recipe.id)));
    final categoryModel = ref.watch(categoryByIdProvider(recipe.category));
    final categoryLabel = '${categoryModel.emoji} ${categoryModel.name}';
    final currentServings =
        _servings == 1 && recipe.servings > 1 ? recipe.servings : _servings;
    final scaledNutrition =
        recipe.nutrition.scale(servings: currentServings, baseServings: recipe.servings);

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 1. Video / poster with floating buttons ───────────────────
            VideoSection(
              recipe: recipe,
              onBackTap: () => context.pop(),
              isFavorite: isFavorite,
              onFavoriteTap: () =>
                  ref.read(favoriteRecipeIdsProvider.notifier).toggleFavorite(recipe.id),
              onSaveToCookbookTap: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => SaveToCookbookBottomSheet(recipeId: recipe.id),
              ),
            ),

            // ── 2. Name + tags + meta ─────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Recipe name
                  Text(
                    recipe.name,
                    style: AppTypography.displayMedium.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 24,
                      height: 1.25,
                      color: AppColors.darkForestGreen,
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Tag pills (white background, border)
                  if (recipe.tags.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: recipe.tags.map((tag) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWhite,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Text(
                            tag,
                            style: AppTypography.labelSmall.copyWith(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                  ],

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

            // ── 3. Equipment chips (at-a-glance) ─────────────────────────
            if (recipe.equipment.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SectionLabel('EQUIPMENT'),
                    const SizedBox(height: 10),
                    _EquipmentChipRow(equipment: recipe.equipment),
                    const SizedBox(height: 24),
                    Divider(height: 1, color: AppColors.borderLight.withAlpha(200)),
                    const SizedBox(height: 24),
                  ],
                ),
              ),

            // ── 4. Full scalable ingredient list (stepper + amounts) ──────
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

                  // ── 9. Share + Watch on FB ──────────────────────────────
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _shareRecipe(recipe, categoryLabel),
                          icon: const Icon(Icons.share_rounded,
                              size: 18, color: Colors.white),
                          label: const Text('Share Recipe'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.sagePrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _openFacebook,
                          icon: const Icon(Icons.video_library_rounded,
                              size: 18, color: AppColors.sagePrimary),
                          label: const Text('Watch on FB',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                                color: AppColors.sagePrimary, width: 1.5),
                            padding: const EdgeInsets.symmetric(vertical: 14),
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

// ── Equipment chip row (at-a-glance, white bg) ────────────────────────────────

class _EquipmentChipRow extends StatelessWidget {
  final List<String> equipment;
  const _EquipmentChipRow({required this.equipment});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: equipment.map((item) {
        final emoji = _emojiForEquipment(item);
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
                  fontSize: 13,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  String _emojiForEquipment(String item) {
    const map = <String, String>{
      'blender': '🥤', 'jar': '🥤', 'mixer': '🍳', 'oven': '🫕',
      'pan': '🍳', 'pot': '🫕', 'knife': '🔪', 'bowl': '🥣',
      'whisk': '🥄', 'spatula': '🥄', 'grater': '🧀', 'peeler': '🥄',
      'glass': '🥛', 'cup': '☕', 'spoon': '🥄', 'fork': '🍴',
    };
    final lower = item.toLowerCase().trim();
    for (final entry in map.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return '🍴';
  }
}
