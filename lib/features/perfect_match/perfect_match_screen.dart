import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../data/recipes_provider.dart';
import 'perfect_match_utils.dart';

const _kSelectedKeysKey = 'snap_recipe_perfect_match_selected_keys';

class PerfectMatchScreen extends ConsumerStatefulWidget {
  const PerfectMatchScreen({super.key});

  @override
  ConsumerState<PerfectMatchScreen> createState() => _PerfectMatchScreenState();
}

class _PerfectMatchScreenState extends ConsumerState<PerfectMatchScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final Set<String> _selectedKeys = {};
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadSavedKeys();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSavedKeys() async {
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      final raw = prefs.getStringList(_kSelectedKeysKey);
      if (raw != null) {
        setState(() => _selectedKeys.addAll(raw));
      }
    } catch (_) {}
  }

  Future<void> _saveSelectedKeys() async {
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setStringList(_kSelectedKeysKey, _selectedKeys.toList());
    } catch (_) {}
  }

  void _toggleKey(String key) {
    setState(() {
      if (_selectedKeys.contains(key)) {
        _selectedKeys.remove(key);
      } else {
        _selectedKeys.add(key);
      }
    });
    _saveSelectedKeys();
  }

  void _clearSelection() {
    setState(() => _selectedKeys.clear());
    _saveSelectedKeys();
  }

  @override
  Widget build(BuildContext context) {
    final recipesAsync = ref.watch(recipesProvider);

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: const Text('Perfect Match'),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (_selectedKeys.isNotEmpty)
            TextButton(
              onPressed: _clearSelection,
              child: Text(
                'Clear',
                style: AppTypography.labelLarge.copyWith(color: AppColors.sagePrimary),
              ),
            ),
        ],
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
                Text('Could not load ingredients', style: AppTypography.titleMedium),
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
        data: (recipes) {
          final allChips = buildIngredientChips(recipes);
          final filteredChips = allChips.where((c) {
            if (_searchQuery.isEmpty) return true;
            return c.displayName.toLowerCase().contains(_searchQuery.toLowerCase());
          }).toList();

          final matchResults = computeRecipeMatches(
            recipes: recipes,
            selectedKeys: _selectedKeys,
          );

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: ResponsiveContent(
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('What do you have?',
                          style: AppTypography.displayMedium.copyWith(fontSize: 24)),
                      const SizedBox(height: 6),
                      Text(
                        'Tap the ingredients you have at home',
                        style: AppTypography.bodyMedium
                            .copyWith(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 16),

                      // Search field
                      Container(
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
                            hintText: 'Search ingredients',
                            hintStyle: AppTypography.bodyMedium
                                .copyWith(color: AppColors.textMuted, fontSize: 13),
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

                      const SizedBox(height: 20),

                      // Chips Wrap
                      if (filteredChips.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'No ingredients match "$_searchQuery"',
                              style: AppTypography.bodyMedium
                                  .copyWith(color: AppColors.textMuted),
                            ),
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 10,
                          children: filteredChips.map((chip) {
                            final isSelected = _selectedKeys.contains(chip.key);
                            return GestureDetector(
                              onTap: () => _toggleKey(chip.key),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 9),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.sagePrimary
                                      : AppColors.surfaceWhite,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.sagePrimary
                                        : AppColors.borderLight,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.darkForestGreen.withAlpha(6),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (isSelected) ...[
                                      const Icon(Icons.check_rounded,
                                          size: 16, color: Colors.white),
                                      const SizedBox(width: 6),
                                    ],
                                    Flexible(
                                      child: Text(
                                        '${chip.emoji} ${chip.displayName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.labelMedium.copyWith(
                                          color: isSelected
                                              ? Colors.white
                                              : AppColors.textPrimary,
                                          fontWeight:
                                              isSelected ? FontWeight.w700 : FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                  ),
                ),
              ),

              // Sticky Bottom Button
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                decoration: BoxDecoration(
                  color: AppColors.creamBackground,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.darkForestGreen.withAlpha(12),
                      blurRadius: 10,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: ResponsiveContent(
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _selectedKeys.isEmpty
                            ? null
                            : () {
                                context.push(
                                  '/perfect-match/results',
                                  extra: _selectedKeys.toList(),
                                );
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.sagePrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          'Find recipes (${matchResults.length})',
                          style: AppTypography.labelLarge.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
