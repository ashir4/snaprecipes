import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/video_card.dart';
import '../../data/category_repository.dart';
import '../../data/recipes_provider.dart';

/// Full-screen Videos screen displaying a 2-column grid of vertical 9:16 video cards.
class VideosScreen extends ConsumerStatefulWidget {
  const VideosScreen({super.key});

  @override
  ConsumerState<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends ConsumerState<VideosScreen> {
  String? _selectedCategoryId;

  @override
  Widget build(BuildContext context) {
    final recipesAsync = ref.watch(recipesProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final categories = categoriesAsync.valueOrNull ?? [];

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppColors.darkForestGreen, size: 20),
          onPressed: () => context.pop(),
        ),
        title: recipesAsync.maybeWhen(
          data: (recipes) {
            final allVideos = recipes.where((r) =>
                (r.bunnyVideoId != null && r.bunnyVideoId!.isNotEmpty) ||
                (r.youtubeVideoId != null && r.youtubeVideoId!.isNotEmpty)
            ).toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Videos',
                  style: AppTypography.displayLarge.copyWith(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${allVideos.length} video${allVideos.length == 1 ? '' : 's'}',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            );
          },
          orElse: () => Text(
            'Videos',
            style: AppTypography.displayLarge.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.sagePrimary,
          onRefresh: () async {
            ref.invalidate(recipesProvider);
            ref.invalidate(categoriesProvider);
          },
          child: recipesAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.sagePrimary),
            ),
            error: (err, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.wifi_off_rounded,
                        size: 48, color: AppColors.textMuted),
                    const SizedBox(height: 12),
                    Text('Could not load videos',
                        style: AppTypography.titleMedium),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        ref.invalidate(recipesProvider);
                        ref.invalidate(categoriesProvider);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.sagePrimary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
            data: (allRecipes) {
              // 1. Filter all recipes with video
              final videoRecipes = allRecipes.where((r) =>
                  (r.bunnyVideoId != null && r.bunnyVideoId!.isNotEmpty) ||
                  (r.youtubeVideoId != null && r.youtubeVideoId!.isNotEmpty)
              ).toList();

              if (videoRecipes.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.6,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('🎬', style: TextStyle(fontSize: 56)),
                            const SizedBox(height: 16),
                            Text('No videos yet',
                                style: AppTypography.titleLarge),
                            const SizedBox(height: 8),
                            Text(
                              'Check back soon for new ASMR recipe videos!',
                              style: AppTypography.bodyMedium
                                  .copyWith(color: AppColors.textSecondary),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              }

              // 2. Extract categories that have at least 1 video
              final categoriesWithVideos = categories.where((cat) {
                return videoRecipes.any((r) => r.category == cat.id);
              }).toList();

              // 3. Filter videos by selected category
              final filteredVideos = _selectedCategoryId == null
                  ? videoRecipes
                  : videoRecipes
                      .where((r) => r.category == _selectedCategoryId)
                      .toList();

              return ResponsiveContent(
                child: Column(
                  children: [
                    // ── Category Chips Filter Row ───────────────────────────
                    if (categoriesWithVideos.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 12),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              _CategoryFilterChip(
                                label: 'All',
                                isSelected: _selectedCategoryId == null,
                                onTap: () =>
                                    setState(() => _selectedCategoryId = null),
                              ),
                              ...categoriesWithVideos.map((cat) {
                                final isSel = _selectedCategoryId == cat.id;
                                return _CategoryFilterChip(
                                  label: '${cat.emoji} ${cat.name}',
                                  isSelected: isSel,
                                  onTap: () => setState(() {
                                    _selectedCategoryId =
                                        isSel ? null : cat.id;
                                  }),
                                );
                              }),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // ── Video Cards Grid ─────────────────────────────────────
                    Expanded(
                      child: filteredVideos.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                SizedBox(
                                  height: MediaQuery.of(context).size.height * 0.4,
                                  child: Center(
                                    child: Text(
                                      'No videos in this category',
                                      style: AppTypography.bodyMedium
                                          .copyWith(color: AppColors.textMuted),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : GridView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: filteredVideos.length,
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: gridColumnsForWidth(
                                    MediaQuery.sizeOf(context).width),
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 14,
                                childAspectRatio: 0.62,
                              ),
                              itemBuilder: (context, index) {
                                final recipe = filteredVideos[index];
                                return VideoCard(
                                  recipe: recipe,
                                  width: double.infinity,
                                  height: double.infinity,
                                  onTap: () => context
                                      .push('/recipe/${recipe.id}'),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CategoryFilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryFilterChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.sagePrimary : AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.sagePrimary : AppColors.borderLight,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.darkForestGreen.withAlpha(8),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          label,
          style: AppTypography.labelMedium.copyWith(
            color: isSelected ? Colors.white : AppColors.darkForestGreen,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
