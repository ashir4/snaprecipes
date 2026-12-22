import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/image_precache_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/category_card.dart';
import '../../core/widgets/recipe_tile.dart';
import '../../core/widgets/section_title.dart';
import '../../core/widgets/video_card.dart';
import '../../data/category_repository.dart';
import '../../data/network_provider.dart';
import '../../data/recipes_provider.dart';
import '../../models/recipe.dart';
import '../auth/admin_provider.dart';
import 'recipe_of_the_day_provider.dart';

const double kHomeSectionSpacing = 18.0;
const double kHomeTitleSpacing = 8.0;

/// The Home (Discover) screen for Snap Recipe.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _openFacebook(BuildContext context) async {
    final uri = Uri.parse(AppConstants.facebookPageUrl);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && context.mounted) {
        showAppSnackBar(context, 'Could not open Facebook link.', type: AppSnackBarType.error);
      }
    } catch (_) {
      if (context.mounted) {
        showAppSnackBar(context, 'Could not open Facebook link.', type: AppSnackBarType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recipesAsync = ref.watch(recipesProvider);
    final quickRecipes = ref.watch(quickAndEasyRecipesProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.sagePrimary,
          onRefresh: () async => ref.invalidate(recipesProvider),
          child: recipesAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.sagePrimary),
            ),
            error: (err, _) => _ErrorView(onRetry: () => ref.invalidate(recipesProvider)),
            data: (recipes) => _HomeContent(
              recipes: recipes,
              quickRecipes: quickRecipes,
              openFacebook: () => _openFacebook(context),
            ),
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// Main scrollable content
// ===========================================================================

class _HomeContent extends ConsumerWidget {
  const _HomeContent({
    required this.recipes,
    required this.quickRecipes,
    required this.openFacebook,
  });

  final List<Recipe> recipes;
  final List<Recipe> quickRecipes;
  final VoidCallback openFacebook;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final videoRecipes = recipes.where((r) =>
        (r.bunnyVideoId != null && r.bunnyVideoId!.isNotEmpty) ||
        (r.youtubeVideoId != null && r.youtubeVideoId!.isNotEmpty)
    ).toList();

    final hasVideos = videoRecipes.isNotEmpty;
    final hasQuick = quickRecipes.isNotEmpty;
    final isOnline = ref.watch(isOnlineProvider).valueOrNull ?? true;
    final categories = ref.watch(categoriesProvider).valueOrNull ?? [];
    final savedIds = ref.watch(allSavedRecipeIdsProvider);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted && recipes.isNotEmpty) {
        ImagePrecacheService.precacheRecipesAndCategories(
          context,
          recipes: recipes,
          categories: categories,
          savedRecipeIds: savedIds,
        );
      }
    });

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20, 14, 20, getBottomNavContentPadding(context)),
      child: ResponsiveContent(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          if (!isOnline) const _OfflineBanner(),
          _buildHeader(context),
          const SizedBox(height: 14),
          _buildSearchBar(context),
          const SizedBox(height: 16),
          const _HomeBannerCarousel(),
          const SizedBox(height: kHomeSectionSpacing),
          _buildCategoriesSection(context, ref),
          if (hasVideos) ...[
            const SizedBox(height: kHomeSectionSpacing),
            _buildLatestVideosSection(context, videoRecipes),
          ],
          if (hasQuick) ...[
            const SizedBox(height: kHomeSectionSpacing),
            _buildQuickAndEasySection(context, quickRecipes),
          ],
          const SizedBox(height: kHomeSectionSpacing),
          _buildFooterCard(context),
        ],
      ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Discover',
                style: AppTypography.displayLarge.copyWith(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'What are you craving today?',
                style: AppTypography.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _SurpriseMeButton(recipes: recipes),
      ],
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/recipes'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.darkForestGreen.withAlpha(10),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(color: AppColors.borderLight.withAlpha(130)),
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, color: AppColors.sagePrimary, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Search recipes or ingredients',
                style: AppTypography.bodyMedium.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 13,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoriesSection(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final isAdmin = ref.watch(isAdminProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle(title: 'CATEGORIES'),
        const SizedBox(height: kHomeTitleSpacing),
        categoriesAsync.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: CircularProgressIndicator(color: AppColors.sagePrimary),
            ),
          ),
          error: (err, stack) => Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: Colors.redAccent, size: 28),
                const SizedBox(height: 6),
                Text(
                  'Failed to load categories',
                  style: AppTypography.titleSmall,
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: () => ref.invalidate(categoriesProvider),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.sagePrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          data: (categories) {
            if (categories.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  children: [
                    const Text('🍽️', style: TextStyle(fontSize: 32)),
                    const SizedBox(height: 6),
                    Text(
                      'No categories available yet.',
                      style: AppTypography.titleSmall,
                    ),
                    if (isAdmin) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Profile > Admin > Manage categories',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ],
                ),
              );
            }

            final displayCategories = categories
                .where((c) => c.name.trim().isNotEmpty)
                .take(6)
                .toList();

            final columns = gridColumnsForWidth(MediaQuery.sizeOf(context).width);
            final categoryRows = <Widget>[];
            for (int i = 0; i < displayCategories.length; i += columns) {
              if (i > 0) {
                categoryRows.add(const SizedBox(height: 12));
              }

              final rowChildren = <Widget>[];
              for (int col = 0; col < columns; col++) {
                if (col > 0) rowChildren.add(const SizedBox(width: 12));
                final idx = i + col;
                if (idx < displayCategories.length) {
                  final item = displayCategories[idx];
                  rowChildren.add(
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1.25,
                        child: CategoryCard(
                          category: item,
                          index: idx,
                          onTap: () =>
                              context.push('/recipes?category=${item.id}'),
                        ),
                      ),
                    ),
                  );
                } else {
                  rowChildren.add(const Expanded(child: SizedBox.shrink()));
                }
              }

              categoryRows.add(Row(children: rowChildren));
            }

            return Column(
              children: [
                ...categoryRows,
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: () => context.push('/categories'),
                    child: Text(
                      'Show More',
                      style: AppTypography.labelMedium.copyWith(
                        color: AppColors.sagePrimary,
                        decoration: TextDecoration.underline,
                        decorationColor: AppColors.sagePrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildLatestVideosSection(BuildContext context, List<Recipe> recipes) {
    if (recipes.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          title: 'LATEST VIDEOS',
          actionText: 'See all',
          onActionTap: () => context.push('/videos'),
        ),
        const SizedBox(height: kHomeTitleSpacing),
        SizedBox(
          height: 248,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            physics: const BouncingScrollPhysics(),
            itemCount: recipes.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final recipe = recipes[index];
              return VideoCard(
                recipe: recipe,
                onTap: () => context.push('/recipe/${recipe.id}'),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQuickAndEasySection(BuildContext context, List<Recipe> quickRecipes) {
    final displayRecipes = quickRecipes.take(3).toList();

    if (displayRecipes.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle(title: 'QUICK & EASY'),
        const SizedBox(height: kHomeTitleSpacing),
        Column(
          children: displayRecipes.map((recipe) {
            return RecipeTile(
              recipe: recipe,
              onTap: () => context.push('/recipe/${recipe.id}'),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildFooterCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkForestGreen.withAlpha(12),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: AppColors.lightGreenChip,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.thumb_up_alt_rounded,
                    color: AppColors.sagePrimary, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Follow us on Facebook',
                        style: AppTypography.titleSmall.copyWith(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(
                      'Join our community for daily recipe tips',
                      style: AppTypography.bodySmall
                          .copyWith(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: openFacebook,
              icon: const Icon(Icons.open_in_new_rounded,
                  size: 16, color: AppColors.sagePrimary),
              label: Text('Visit Facebook Page',
                  style: AppTypography.labelMedium.copyWith(
                      color: AppColors.sagePrimary,
                      fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.sagePrimary, width: 1.5),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// Home Banner Carousel (Recipe of the Day & Perfect Match)
// ===========================================================================

class _HomeBannerCarousel extends ConsumerStatefulWidget {
  const _HomeBannerCarousel();

  @override
  ConsumerState<_HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends ConsumerState<_HomeBannerCarousel>
    with WidgetsBindingObserver {
  late final PageController _pageCtrl;
  Timer? _autoTimer;
  int _currentPage = 0;
  bool _isUserInteracting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageCtrl = PageController();
    _startAutoAdvance();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoTimer?.cancel();
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Recalculate Recipe of the Day immediately when returning from background.
      ref.read(recipeDayKeyProvider.notifier).refresh();
    }
  }

  void _startAutoAdvance() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_isUserInteracting || !mounted || !_pageCtrl.hasClients) return;
      final nextPage = (_currentPage + 1) % 2;
      _pageCtrl.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _onUserTouchStart() {
    _isUserInteracting = true;
    _autoTimer?.cancel();
  }

  void _onUserTouchEnd() {
    _isUserInteracting = false;
    _startAutoAdvance();
  }

  @override
  Widget build(BuildContext context) {
    final recipeOfTheDay = ref.watch(recipeOfTheDayProvider);

    return Column(
      children: [
        Listener(
          onPointerDown: (_) => _onUserTouchStart(),
          onPointerUp: (_) => _onUserTouchEnd(),
          onPointerCancel: (_) => _onUserTouchEnd(),
          child: SizedBox(
            height: 190,
            child: PageView(
              controller: _pageCtrl,
              onPageChanged: (idx) => setState(() => _currentPage = idx),
              children: [
                if (recipeOfTheDay != null)
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 500),
                    layoutBuilder: (currentChild, previousChildren) {
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          ...previousChildren,
                          ?currentChild,
                        ],
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey(recipeOfTheDay.id),
                      child: _buildRecipeOfTheDaySlide(recipeOfTheDay),
                    ),
                  )
                else
                  _buildPerfectMatchSlide(context),
                _buildPerfectMatchSlide(context),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Page Indicator Dots
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(2, (index) {
            final isSelected = _currentPage == index;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: isSelected ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.sagePrimary
                    : AppColors.sagePrimary.withAlpha(70),
                borderRadius: BorderRadius.circular(3),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildRecipeOfTheDaySlide(Recipe recipe) {
    final hasVideo = (recipe.bunnyVideoId != null && recipe.bunnyVideoId!.isNotEmpty) ||
        (recipe.youtubeVideoId != null && recipe.youtubeVideoId!.isNotEmpty);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.95, end: 1.0),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      builder: (context, scale, child) {
        return Transform.scale(scale: scale, child: child);
      },
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          context.push('/recipe/${recipe.id}');
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Background Image
              AppNetworkImage(
                imageUrl: recipe.displayImage,
                fit: BoxFit.cover,
              ),

              // Dark Gradient Overlay
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.black.withAlpha(220),
                      Colors.black.withAlpha(140),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),

              // Content Layout
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Top Row: Badge + Countdown
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.sagePrimary,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withAlpha(40),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.auto_awesome_rounded,
                                  size: 13, color: Colors.white),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'RECIPE OF THE DAY',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelSmall.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 10,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Countdown Chip (rebuilds only itself every second)
                        const _RecipeCountdownChip(),
                      ],
                    ),

                    // Bottom info: Recipe Name + Meta Row
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                recipe.name,
                                style: AppTypography.titleLarge.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                  height: 1.2,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (hasVideo) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withAlpha(220),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  color: AppColors.sagePrimary,
                                  size: 18,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${recipe.category.isNotEmpty ? '${recipe.category[0].toUpperCase()}${recipe.category.substring(1)}' : 'Recipe'} • ${recipe.prepTimeFormatted}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(
                            color: Colors.white.withAlpha(220),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPerfectMatchSlide(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        context.push('/perfect-match');
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Background Image (Local asset perfect_match.png)
            Image.asset(
              'assets/banners/perfect_match.png',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFE6EFDF), Color(0xFFFAF4E8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                );
              },
            ),

            // Dark Gradient Overlay for readability
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Colors.black.withAlpha(220),
                    Colors.black.withAlpha(140),
                    Colors.transparent,
                  ],
                ),
              ),
            ),

            // Content Layout
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Top Pill
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.sagePrimary,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(40),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.auto_awesome_rounded,
                            size: 13, color: Colors.white),
                        const SizedBox(width: 5),
                        Text(
                          'PERFECT MATCH',
                          style: AppTypography.labelSmall.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 10,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Bottom info: Title, Subtitle, and White Button
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cook with what you have',
                        style: AppTypography.titleLarge.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          height: 1.2,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Recipes from what you have and like',
                        style: AppTypography.bodySmall.copyWith(
                          color: Colors.white.withAlpha(220),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          context.push('/perfect-match');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.darkForestGreen,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 3,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                'Find your Recipe',
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.darkForestGreen,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_forward_ios_rounded,
                                size: 10, color: AppColors.darkForestGreen),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Self-contained countdown chip for Recipe of the Day.
/// Ticks every second and rebuilds only this chip; triggers a provider rollover
/// immediately if the UTC `dayKey` crosses `14:00:00Z`.
class _RecipeCountdownChip extends ConsumerStatefulWidget {
  const _RecipeCountdownChip();

  @override
  ConsumerState<_RecipeCountdownChip> createState() =>
      _RecipeCountdownChipState();
}

class _RecipeCountdownChipState extends ConsumerState<_RecipeCountdownChip>
    with WidgetsBindingObserver {
  Timer? _timer;
  late String _countdown;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _countdown = _computeCountdown();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _tick();
    }
  }

  String _computeCountdown() {
    return formatRecipeCountdown(timeUntilNextRecipeChange(DateTime.now()));
  }

  void _tick() {
    if (!mounted) return;
    final now = DateTime.now();
    final currentKey = recipeDayKeyFor(now);
    if (currentKey != ref.read(recipeDayKeyProvider)) {
      ref.read(recipeDayKeyProvider.notifier).refresh();
    }
    final nextText = formatRecipeCountdown(timeUntilNextRecipeChange(now));
    if (nextText != _countdown) {
      setState(() => _countdown = nextText);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(160),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withAlpha(40)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_outlined, size: 13, color: Colors.white70),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              'Next in $_countdown',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelSmall.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// Error view
// ===========================================================================

class _ErrorView extends ConsumerWidget {
  const _ErrorView({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isOnlineProvider).valueOrNull ?? true;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isOnline ? Icons.wifi_off_rounded : Icons.cloud_off_rounded,
              size: 56,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 16),
            Text(
              isOnline ? 'Could not load recipes' : 'No Internet Connection',
              style: AppTypography.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              isOnline
                  ? 'Check your connection and try again.'
                  : 'Connect to the internet once to download recipes.',
              style: AppTypography.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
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

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFE6EFDF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.sagePrimary.withAlpha(80)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 18, color: AppColors.darkForestGreen),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              "You're offline. Showing cached recipes.",
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.darkForestGreen,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SurpriseMeButton extends StatefulWidget {
  final List<Recipe> recipes;

  const _SurpriseMeButton({required this.recipes});

  @override
  State<_SurpriseMeButton> createState() => _SurpriseMeButtonState();
}

class _SurpriseMeButtonState extends State<_SurpriseMeButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinCtrl;
  static String? _lastSurpriseRecipeId;

  @override
  void initState() {
    super.initState();
    _spinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
  }

  @override
  void dispose() {
    _spinCtrl.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.recipes.isEmpty) return;

    HapticFeedback.selectionClick();
    _spinCtrl.forward(from: 0);

    // Prefer video recipes
    final videoRecipes = widget.recipes.where((r) =>
        (r.bunnyVideoId != null && r.bunnyVideoId!.isNotEmpty) ||
        (r.youtubeVideoId != null && r.youtubeVideoId!.isNotEmpty)
    ).toList();

    final pool = videoRecipes.isNotEmpty ? videoRecipes : widget.recipes;

    final candidates = (pool.length > 1 && _lastSurpriseRecipeId != null)
        ? pool.where((r) => r.id != _lastSurpriseRecipeId).toList()
        : pool;

    final randomRecipe = candidates[Random().nextInt(candidates.length)];
    _lastSurpriseRecipeId = randomRecipe.id;

    Future.delayed(const Duration(milliseconds: 250), () {
      if (mounted) {
        context.push('/recipe/${randomRecipe.id}');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Surprise me',
      child: Semantics(
        label: 'Surprise me',
        button: true,
        child: Material(
          color: AppColors.surfaceWhite,
          shape: const CircleBorder(),
          elevation: 2,
          shadowColor: AppColors.darkForestGreen.withAlpha(25),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _handleTap,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.all(11),
              child: RotationTransition(
                turns: _spinCtrl,
                child: const Icon(
                  Icons.shuffle_rounded,
                  color: AppColors.sagePrimary,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
