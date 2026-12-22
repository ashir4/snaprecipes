import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/recipe_tile.dart';
import '../../data/category_repository.dart';
import '../../data/recipes_provider.dart';
import '../../models/category.dart';
import '../../models/recipe.dart';

class RecipesScreen extends ConsumerStatefulWidget {
  final String? initialCategory;
  final bool? initialHasVideo;

  const RecipesScreen({
    super.key,
    this.initialCategory,
    this.initialHasVideo,
  });

  @override
  ConsumerState<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends ConsumerState<RecipesScreen> {
  String? _selectedCategoryId;
  String? _selectedGroup; // 'all', 'drinks', 'food' or null
  late bool _hasVideoOnly;
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.initialCategory;
    _hasVideoOnly = widget.initialHasVideo ?? false;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Recipe> _applyFilters(List<Recipe> all, List<CategoryModel> categories) {
    var result = all;
    final catMap = {for (final c in categories) c.id: c};

    // Filter by hasVideo
    if (_hasVideoOnly) {
      result = result.where((r) =>
          (r.bunnyVideoId != null && r.bunnyVideoId!.isNotEmpty) ||
          (r.youtubeVideoId != null && r.youtubeVideoId!.isNotEmpty)
      ).toList();
    }

    // Filter by Group (drinks / food)
    if (_selectedGroup != null && _selectedGroup != 'all') {
      result = result.where((r) {
        final cat = catMap[r.category];
        return cat?.group == _selectedGroup;
      }).toList();
    }

    // Filter by specific Category
    if (_selectedCategoryId != null) {
      result = result.where((r) => r.category == _selectedCategoryId).toList();
    }

    // Filter by Search Query
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      result = result.where((r) {
        final cat = catMap[r.category];
        final matchName = r.name.toLowerCase().contains(q);
        final matchCatName = cat?.name.toLowerCase().contains(q) ?? false;
        final matchCatId = r.category.toLowerCase().contains(q);
        final matchIng = r.ingredients.any((i) => i.name.toLowerCase().contains(q));
        return matchName || matchCatName || matchCatId || matchIng;
      }).toList();
    }

    return result;
  }

  void _openFilterSheet(List<CategoryModel> categories) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.creamBackground,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppColors.textMuted.withAlpha(100),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text('Filter Recipes',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.titleMedium
                                      .copyWith(fontWeight: FontWeight.w800)),
                            ),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _selectedGroup = null;
                                  _selectedCategoryId = null;
                                  _hasVideoOnly = false;
                                });
                                Navigator.pop(context);
                              },
                              child: Text('Reset',
                                  style: AppTypography.labelMedium
                                      .copyWith(color: AppColors.sagePrimary)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // ── Group Option (All / Drinks / Food) ─────────────────
                        Text('Group', style: AppTypography.labelLarge),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _FilterGroupOption(
                              label: 'All',
                              isSelected: _selectedGroup == null || _selectedGroup == 'all',
                              onTap: () {
                                setSheetState(() => _selectedGroup = 'all');
                                setState(() => _selectedGroup = 'all');
                              },
                            ),
                            _FilterGroupOption(
                              label: '🥤 Drinks',
                              isSelected: _selectedGroup == 'drinks',
                              onTap: () {
                                setSheetState(() => _selectedGroup = 'drinks');
                                setState(() => _selectedGroup = 'drinks');
                              },
                            ),
                            _FilterGroupOption(
                              label: '🍽️ Food',
                              isSelected: _selectedGroup == 'food',
                              onTap: () {
                                setSheetState(() => _selectedGroup = 'food');
                                setState(() => _selectedGroup = 'food');
                              },
                            ),
                          ],
                        ),

                    const SizedBox(height: 20),

                    // ── Category Option ───────────────────────────────────
                    Text('Category', style: AppTypography.labelLarge),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _CategoryChip(
                          label: 'All',
                          isSelected: _selectedCategoryId == null,
                          onTap: () {
                            setSheetState(() => _selectedCategoryId = null);
                            setState(() => _selectedCategoryId = null);
                          },
                        ),
                        ...categories
                            .where((c) =>
                                _selectedGroup == null ||
                                _selectedGroup == 'all' ||
                                c.group == _selectedGroup)
                            .map((cat) => _CategoryChip(
                                  label: '${cat.emoji} ${cat.name}',
                                  isSelected: _selectedCategoryId == cat.id,
                                  onTap: () {
                                    setSheetState(() => _selectedCategoryId = cat.id);
                                    setState(() => _selectedCategoryId = cat.id);
                                  },
                                )),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
              ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final recipesAsync = ref.watch(recipesProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final categories = categoriesAsync.valueOrNull ?? [];

    String appBarTitle = 'All Recipes';
    if (_hasVideoOnly) {
      appBarTitle = '📹 Video Recipes';
    } else if (_selectedCategoryId != null) {
      final selectedCat = ref.watch(categoryByIdProvider(_selectedCategoryId!));
      appBarTitle = '${selectedCat.emoji} ${selectedCat.name}';
    } else if (_selectedGroup == 'drinks') {
      appBarTitle = '🥤 Drinks Recipes';
    } else if (_selectedGroup == 'food') {
      appBarTitle = '🍽️ Food Recipes';
    }

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: Text(appBarTitle),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        top: false,
        child: ResponsiveContent(
          child: Column(
            children: [
          // ── Search bar & Filter button ───────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Container(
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
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _searchQuery = v.trim()),
                      style: AppTypography.bodyLarge,
                      decoration: InputDecoration(
                        hintText: 'Search recipes, ingredients…',
                        hintStyle: AppTypography.bodyMedium.copyWith(
                            color: AppColors.textMuted, fontSize: 13),
                        prefixIcon: const Icon(Icons.search_rounded,
                            color: AppColors.sagePrimary, size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded,
                                    size: 18, color: AppColors.textMuted),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () => _openFilterSheet(categories),
                  icon: const Icon(Icons.tune_rounded, color: AppColors.sagePrimary),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.surfaceWhite,
                    padding: const EdgeInsets.all(12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Removable Video filter chip if active ────────────────────────
          if (_hasVideoOnly)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Chip(
                  avatar: const Icon(Icons.play_circle_fill_rounded, size: 16, color: AppColors.sagePrimary),
                  label: const Text('Videos only'),
                  deleteIcon: const Icon(Icons.close_rounded, size: 16),
                  onDeleted: () => setState(() => _hasVideoOnly = false),
                  backgroundColor: AppColors.lightGreenChip,
                  labelStyle: AppTypography.labelMedium.copyWith(
                    color: AppColors.darkForestGreen,
                    fontWeight: FontWeight.w700,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  side: BorderSide.none,
                ),
              ),
            ),

          // ── Horizontal category chips ────────────────────────────────────
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _CategoryChip(
                  label: 'All',
                  isSelected: _selectedCategoryId == null && !_hasVideoOnly,
                  onTap: () => setState(() {
                    _selectedCategoryId = null;
                    _hasVideoOnly = false;
                  }),
                ),
                ...categories.map((cat) => _CategoryChip(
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

          const SizedBox(height: 8),

          // ── Recipe list ──────────────────────────────────────────────────
          Expanded(
            child: recipesAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.sagePrimary),
              ),
              error: (_, __) => _ErrorView(
                onRetry: () => ref.invalidate(recipesProvider),
              ),
              data: (all) {
                final filtered = _applyFilters(all, categories);
                if (filtered.isEmpty) {
                  return _EmptyView(
                    message: _searchQuery.isNotEmpty
                        ? 'No recipes match "$_searchQuery".'
                        : _hasVideoOnly
                            ? 'No video recipes available.'
                            : _selectedCategoryId != null
                                ? 'No recipes found for this category.'
                                : 'No recipes yet. Check back soon!',
                  );
                }
                return RefreshIndicator(
                  color: AppColors.sagePrimary,
                  onRefresh: () async => ref.invalidate(recipesProvider),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final recipe = filtered[index];
                      return RecipeTile(
                        recipe: recipe,
                        onTap: () => context.push('/recipe/${recipe.id}'),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      ),
      ),
    );
  }
}

// ===========================================================================
// Small private widgets
// ===========================================================================

class _FilterGroupOption extends StatelessWidget {
  const _FilterGroupOption({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.sagePrimary : AppColors.surfaceWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? AppColors.sagePrimary : AppColors.borderLight,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.labelMedium.copyWith(
              color: isSelected ? Colors.white : AppColors.textPrimary,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.sagePrimary : AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.sagePrimary : AppColors.borderLight,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.labelMedium.copyWith(
            color: isSelected ? Colors.white : AppColors.textSecondary,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 48, color: AppColors.textMuted),
            const SizedBox(height: 14),
            Text('Could not load recipes', style: AppTypography.titleMedium),
            const SizedBox(height: 8),
            Text('Check your connection and try again.',
                style: AppTypography.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.sagePrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.restaurant_menu_rounded,
                size: 56, color: AppColors.textMuted),
            const SizedBox(height: 14),
            Text('No recipes yet',
                style: AppTypography.titleMedium),
            const SizedBox(height: 8),
            Text(message,
                style: AppTypography.bodyMedium,
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
