import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/review_repository.dart';
import 'star_rating.dart';

/// Compact Reviews Section placed on RecipeDetailScreen.
/// Shows ONLY the "Reviews" title and ONE summary card (or empty card).
/// Renders NO individual review cards here.
class ReviewsSection extends ConsumerWidget {
  final String recipeId;

  const ReviewsSection({super.key, required this.recipeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsAsync = ref.watch(reviewsProvider(recipeId));
    final summary = ref.watch(ratingSummaryProvider(recipeId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title: "Reviews"
        Text(
          'Reviews',
          style: AppTypography.titleMedium.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 12),

        reviewsAsync.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: CircularProgressIndicator(color: AppColors.sagePrimary),
            ),
          ),
          error: (_, __) => const SizedBox.shrink(),
          data: (reviews) {
            // When NO reviews: compact non-tappable empty card
            if (reviews.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(20),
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
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: AppColors.lightGreenChip,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.rate_review_outlined,
                        size: 20,
                        color: AppColors.sagePrimary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'No reviews yet',
                            style: AppTypography.titleSmall.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppColors.darkForestGreen,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Be the first to share how it turned out',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            // When reviews exist: ONE tappable summary card
            return Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.darkForestGreen.withAlpha(8),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => context.push('/recipe/$recipeId/reviews'),
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final seeAllWidget = Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'See all',
                              maxLines: 1,
                              softWrap: false,
                              style: AppTypography.labelMedium.copyWith(
                                color: AppColors.sagePrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.sagePrimary,
                              size: 20,
                            ),
                          ],
                        );

                        final scoreAndStars = Row(
                          children: [
                            Text(
                              summary.averageRating.toStringAsFixed(1),
                              style: AppTypography.displayMedium.copyWith(
                                fontSize: 38,
                                fontWeight: FontWeight.w800,
                                color: AppColors.darkForestGreen,
                                height: 1.0,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: StarRating(
                                      rating: summary.averageRating,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Based on ${summary.reviewCount} ${summary.reviewCount == 1 ? 'review' : 'reviews'}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.bodySmall.copyWith(
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );

                        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                        if (constraints.maxWidth < 290 * textScale) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              scoreAndStars,
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: seeAllWidget,
                              ),
                            ],
                          );
                        }

                        return Row(
                          children: [
                            Expanded(child: scoreAndStars),
                            const SizedBox(width: 8),
                            seeAllWidget,
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
