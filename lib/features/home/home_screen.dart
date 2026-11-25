import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/category_card.dart';
import '../../core/widgets/recipe_tile.dart';
import '../../core/widgets/section_title.dart';
import '../../core/widgets/video_card.dart';
import '../../data/category_repository.dart';
import '../../data/recipes_provider.dart';
import '../../models/recipe.dart';
import '../auth/admin_provider.dart';

/// The Home (Discover) screen for Snap Recipe.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _openFacebook(BuildContext context) async {
    final uri = Uri.parse(AppConstants.facebookPageUrl);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Facebook link.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Facebook link.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recipesAsync = ref.watch(recipesProvider);
    final quickRecipes = ref.watch(quickAndEasyRecipesProvider);

    return Scaffold(
      body: SafeArea(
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
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(context),
          const SizedBox(height: 20),
          _buildSearchBar(context),
          const SizedBox(height: 22),
          _buildPerfectMatchBanner(context),
          const SizedBox(height: 26),
          _buildCategoriesSection(context, ref),
          const SizedBox(height: 26),
          _buildLatestVideosSection(context, recipes),
          const SizedBox(height: 26),
          _buildQuickAndEasySection(context, quickRecipes),
          const SizedBox(height: 28),
          _buildFooterCard(context),
          const SizedBox(height: 24),
        ],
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
        Material(
          color: AppColors.surfaceWhite,
          shape: const CircleBorder(),
          elevation: 2,
          shadowColor: AppColors.darkForestGreen.withAlpha(25),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => context.go('/saved'),
            child: const Padding(
              padding: EdgeInsets.all(11),
              child: Icon(
                Icons.favorite_rounded,
                color: AppColors.favoriteRed,
                size: 20,
              ),
            ),
          ),
        ),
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

  Widget _buildPerfectMatchBanner(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEAF2E4), Color(0xFFDDECD4)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkForestGreen.withAlpha(12),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: 'Perfect ',
                        style: AppTypography.titleLarge.copyWith(
                          color: AppColors.darkForestGreen,
                          fontWeight: FontWeight.w800,
                          fontSize: 19,
                        ),
                      ),
                      TextSpan(
                        text: 'Match',
                        style: AppTypography.titleLarge.copyWith(
                          color: AppColors.sagePrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 19,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Recipes from what you have and like',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () {},
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.sagePrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'Find your Recipe',
                          style: AppTypography.labelSmall.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_forward_ios_rounded,
                          size: 10, color: Colors.white),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: const AppNetworkImage(
              imageUrl:
                  'https://images.unsplash.com/photo-1513558161293-cdaf765ed2fd?auto=format&fit=crop&w=600&q=80',
              width: 82,
              height: 94,
              fit: BoxFit.cover,
            ),
          ),
        ],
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
        const SizedBox(height: 8),
        categoriesAsync.when(
          loading: () => const SizedBox(
            height: 120,
            child: Center(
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
                        'Profile > Admin > Create default categories',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ],
                ),
              );
            }

            final displayCategories = categories.take(8).toList();

            return Column(
              children: [
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: displayCategories.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: 1.15,
                  ),
                  itemBuilder: (context, index) {
                    final item = displayCategories[index];
                    return CategoryCard(
                      category: item,
                      index: index,
                      onTap: () =>
                          context.push('/recipes?category=${item.id}'),
                    );
                  },
                ),
                const SizedBox(height: 6),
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
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(
            title: 'LATEST VIDEOS',
            actionText: 'See all',
            onActionTap: () => context.go('/videos'),
          ),
          const SizedBox(height: 8),
          Container(
            height: 100,
            alignment: Alignment.center,
            child: Text('No recipes yet',
                style: AppTypography.bodyMedium),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          title: 'LATEST VIDEOS',
          actionText: 'See all',
          onActionTap: () => context.go('/videos'),
        ),
        const SizedBox(height: 8),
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
    final displayRecipes = quickRecipes.take(4).toList();

    if (displayRecipes.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle(title: 'QUICK & EASY'),
        const SizedBox(height: 8),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: displayRecipes.length,
          itemBuilder: (context, index) {
            final recipe = displayRecipes[index];
            return RecipeTile(
              recipe: recipe,
              onTap: () => context.push('/recipe/${recipe.id}'),
            );
          },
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
                      'Join our community for daily recipe tips & ASMR clips',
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
// Error view
// ===========================================================================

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
            const Icon(Icons.wifi_off_rounded, size: 56, color: AppColors.textMuted),
            const SizedBox(height: 16),
            Text('Could not load recipes', style: AppTypography.titleMedium),
            const SizedBox(height: 8),
            Text('Check your connection and try again.',
                style: AppTypography.bodyMedium, textAlign: TextAlign.center),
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
