import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/recipe_tile.dart';
import '../../data/category_repository.dart';
import '../../data/grocery_repository.dart';
import '../../data/recipes_provider.dart';
import '../preferences/default_units_provider.dart';
import 'perfect_match_utils.dart';

class PerfectMatchResultsScreen extends ConsumerStatefulWidget {
  final List<String> selectedKeys;

  const PerfectMatchResultsScreen({
    super.key,
    required this.selectedKeys,
  });

  @override
  ConsumerState<PerfectMatchResultsScreen> createState() =>
      _PerfectMatchResultsScreenState();
}

class _PerfectMatchResultsScreenState
    extends ConsumerState<PerfectMatchResultsScreen> {
  bool _onlyMakeNow = false;
  String? _selectedCategoryId;

  @override
  Widget build(BuildContext context) {
    final recipesAsync = ref.watch(recipesProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final categories = categoriesAsync.valueOrNull ?? [];
    final isUS = ref.watch(defaultUnitsProvider);

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: const Text('Matched Recipes'),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: recipesAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.sagePrimary),
        ),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off_rounded, size: 48, color: AppColors.textMuted),
                const SizedBox(height: 12),
                Text('Could not load recipes', style: AppTypography.titleMedium),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => ref.invalidate(recipesProvider),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.sagePrimary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (allRecipes) {
          final allMatches = computeRecipeMatches(
            recipes: allRecipes,
            selectedKeys: widget.selectedKeys.toSet(),
          );

          var filtered = allMatches;

          if (_onlyMakeNow) {
            filtered = filtered.where((r) => r.missingIngredients.isEmpty).toList();
          }

          if (_selectedCategoryId != null) {
            filtered = filtered.where((r) => r.recipe.category == _selectedCategoryId).toList();
          }

          return SafeArea(
            top: false,
            child: ResponsiveContent(
              child: Column(
                children: [
                  // ── Top Filters Row ──────────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Column(
                      children: [
                        // Switch: Only recipes I can make now
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Only recipes I can make now',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Switch(
                              value: _onlyMakeNow,
                              activeThumbColor: AppColors.sagePrimary,
                              onChanged: (val) => setState(() => _onlyMakeNow = val),
                            ),
                          ],
                        ),

                        const SizedBox(height: 8),

                        // Horizontal Category Chips
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _FilterChip(
                                label: 'All',
                                isSelected: _selectedCategoryId == null,
                                onTap: () => setState(() => _selectedCategoryId = null),
                              ),
                              ...categories.map((cat) => _FilterChip(
                                    label: '${cat.emoji} ${cat.name}',
                                    isSelected: _selectedCategoryId == cat.id,
                                    onTap: () => setState(() {
                                      _selectedCategoryId =
                                          _selectedCategoryId == cat.id ? null : cat.id;
                                    }),
                                  )),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

              const SizedBox(height: 4),

              // ── Results List or Empty State ──────────────────────────────
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('🍳', style: TextStyle(fontSize: 56)),
                              const SizedBox(height: 16),
                              Text('No matches yet',
                                  style: AppTypography.titleLarge),
                              const SizedBox(height: 8),
                              Text(
                                'Try selecting more ingredients or turning off the "Make now" filter.',
                                style: AppTypography.bodyMedium
                                    .copyWith(color: AppColors.textSecondary),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          final recipe = item.recipe;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceWhite,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.darkForestGreen.withAlpha(10),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Existing Recipe Tile
                                RecipeTile(
                                  recipe: recipe,
                                  onTap: () => context.push('/recipe/${recipe.id}'),
                                ),

                                const SizedBox(height: 8),

                                // Match progress row: "Have 3 of 5" + Progress Bar
                                Row(
                                  children: [
                                    Text(
                                      'Have ${item.matchedCount} of ${item.totalCount}',
                                      style: AppTypography.labelMedium.copyWith(
                                        color: AppColors.sagePrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: item.matchPercentage,
                                          backgroundColor: AppColors.borderLight,
                                          valueColor: const AlwaysStoppedAnimation<Color>(
                                            AppColors.sagePrimary,
                                          ),
                                          minHeight: 6,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${(item.matchPercentage * 100).round()}%',
                                      style: AppTypography.labelSmall.copyWith(
                                        color: AppColors.sagePrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),

                                // Missing summary line & Add missing to grocery button
                                if (item.missingIngredients.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Missing: ${item.missingSummary}',
                                    style: AppTypography.bodySmall.copyWith(
                                      color: AppColors.textMuted,
                                      fontSize: 12,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        ref.read(groceryProvider.notifier).addFromRecipe(
                                              recipe: recipe,
                                              servings: recipe.servings,
                                              selectedIngredients: item.missingIngredients,
                                              isUS: isUS,
                                            );
                                        final count = item.missingIngredients.length;
                                        showAppSnackBar(
                                          context,
                                          'Added $count item${count == 1 ? '' : 's'} to grocery list',
                                          type: AppSnackBarType.success,
                                          actionLabel: 'View list',
                                          onAction: () => context.go('/grocery'),
                                        );
                                      },
                                      icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
                                      label: const Text('Add missing to grocery list'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.sagePrimary,
                                        side: const BorderSide(color: AppColors.sagePrimary),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
          ),
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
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
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.sagePrimary : AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.sagePrimary : AppColors.borderLight,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.labelMedium.copyWith(
            color: isSelected ? Colors.white : AppColors.textSecondary,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
