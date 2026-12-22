import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../data/network_provider.dart';
import '../../data/recipes_provider.dart';
import '../../data/review_repository.dart';
import '../../models/review.dart';
import '../auth/auth_service.dart';
import 'widgets/review_card.dart';
import 'widgets/review_sheet.dart';
import 'widgets/star_rating.dart';

enum ReviewSortOption {
  newest('Newest'),
  highest('Highest'),
  lowest('Lowest');

  final String label;
  const ReviewSortOption(this.label);
}

class RecipeReviewsScreen extends ConsumerStatefulWidget {
  final String recipeId;

  const RecipeReviewsScreen({
    super.key,
    required this.recipeId,
  });

  @override
  ConsumerState<RecipeReviewsScreen> createState() => _RecipeReviewsScreenState();
}

class _RecipeReviewsScreenState extends ConsumerState<RecipeReviewsScreen> {
  // Filters: null = All, 1..5 = star rating, 'madeIt' = Made it
  dynamic _selectedFilter;
  ReviewSortOption _sortOption = ReviewSortOption.newest;

  @override
  Widget build(BuildContext context) {
    final recipe = ref.watch(recipeByIdProvider(widget.recipeId));
    final reviewsAsync = ref.watch(reviewsProvider(widget.recipeId));
    final summary = ref.watch(ratingSummaryProvider(widget.recipeId));
    final myReview = ref.watch(myReviewProvider(widget.recipeId));
    final authUser = ref.watch(authStateProvider).valueOrNull;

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reviews',
              style: AppTypography.displayLarge.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (recipe != null)
              Text(
                recipe.name,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (!isDeviceOnline(ref)) {
            showAppSnackBar(context, 'Connect to the internet to do this', type: AppSnackBarType.info);
            return;
          }
          if (authUser == null) {
            context.push('/auth/email-sign-in');
            return;
          }
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => ReviewSheet(
              recipeId: widget.recipeId,
              existing: myReview,
            ),
          );
        },
        backgroundColor: AppColors.sagePrimary,
        foregroundColor: Colors.white,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        icon: Icon(
          myReview == null ? Icons.rate_review_outlined : Icons.edit_rounded,
          size: 20,
        ),
        label: Text(
          myReview == null ? 'Write a Review' : 'Edit Your Review',
          style: AppTypography.labelMedium
              .copyWith(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: reviewsAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.sagePrimary),
          ),
          error: (err, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded,
                      size: 44, color: Colors.redAccent),
                  const SizedBox(height: 12),
                  Text('Could not load reviews', style: AppTypography.titleMedium),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => ref.invalidate(reviewsProvider(widget.recipeId)),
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
          data: (allReviews) {
            final processed = _applyFilterAndSort(allReviews, authUser?.uid);

            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              child: ResponsiveContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                  // ── 1. Top Rating Summary & Breakdown Card ─────────────
                  _buildSummaryBreakdownCard(summary, allReviews),

                  const SizedBox(height: 16),

                  // ── 2. Filter & Sort Row ─────────────────────────────────
                  _buildFilterAndSortRow(allReviews),

                  const SizedBox(height: 16),

                  // ── 3. Reviews List or Empty State ──────────────────────
                  if (processed.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.filter_alt_off_rounded,
                                size: 44, color: AppColors.textMuted),
                            const SizedBox(height: 12),
                            Text(
                              'No reviews match this filter',
                              style: AppTypography.titleSmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: processed.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final r = processed[index];
                        return ReviewCard(
                          review: r,
                          recipeId: widget.recipeId,
                          isOwnReview: authUser != null && r.userId == authUser.uid,
                        );
                      },
                    ),
                ],
              ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ── Summary Breakdown Card ───────────────────────────────────────────────

  Widget _buildSummaryBreakdownCard(RatingSummary summary, List<Review> reviews) {
    // Count per star (5 to 1)
    final counts = {5: 0, 4: 0, 3: 0, 2: 0, 1: 0};
    for (final r in reviews) {
      final rating = r.rating.clamp(1, 5);
      counts[rating] = (counts[rating] ?? 0) + 1;
    }
    final total = reviews.length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkForestGreen.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                summary.reviewCount > 0
                    ? summary.averageRating.toStringAsFixed(1)
                    : '0.0',
                style: AppTypography.displayMedium.copyWith(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkForestGreen,
                  height: 1.0,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StarRating(rating: summary.averageRating, size: 22),
                    const SizedBox(height: 4),
                    Text(
                      'Based on ${summary.reviewCount} ${summary.reviewCount == 1 ? 'review' : 'reviews'}',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (total > 0) ...[
            const SizedBox(height: 16),
            const Divider(height: 1, color: AppColors.borderLight),
            const SizedBox(height: 14),

            // 5 to 1 Star Breakdown Bars
            ...List.generate(5, (index) {
              final star = 5 - index;
              final count = counts[star] ?? 0;
              final ratio = total > 0 ? count / total : 0.0;

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    SizedBox(
                      width: 34,
                      child: Text(
                        '$star ★',
                        maxLines: 1,
                        softWrap: false,
                        style: AppTypography.labelSmall.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: ratio,
                          backgroundColor: AppColors.borderLight,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.sagePrimary,
                          ),
                          minHeight: 6,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 24,
                      child: Text(
                        '$count',
                        textAlign: TextAlign.end,
                        style: AppTypography.labelSmall.copyWith(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  // ── Filter and Sort Row ──────────────────────────────────────────────────

  Widget _buildFilterAndSortRow(List<Review> reviews) {
    final madeItCount = reviews.where((r) => r.madeIt).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Filter Chips Bar
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: 'All (${reviews.length})',
                isSelected: _selectedFilter == null,
                onTap: () => setState(() => _selectedFilter = null),
              ),
              ...[5, 4, 3, 2, 1].map((star) {
                final count = reviews.where((r) => r.rating == star).length;
                return _FilterChip(
                  label: '$star ★ ($count)',
                  isSelected: _selectedFilter == star,
                  onTap: () => setState(() =>
                      _selectedFilter = _selectedFilter == star ? null : star),
                );
              }),
              if (madeItCount > 0)
                _FilterChip(
                  label: '🍳 Made it ($madeItCount)',
                  isSelected: _selectedFilter == 'madeIt',
                  onTap: () => setState(() => _selectedFilter =
                      _selectedFilter == 'madeIt' ? null : 'madeIt'),
                ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // Sort Selector Row
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 6,
          children: [
            Text(
              'Sort by:',
              style: AppTypography.labelSmall.copyWith(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: ReviewSortOption.values.map((opt) {
                final isSel = _sortOption == opt;
                return GestureDetector(
                  onTap: () => setState(() => _sortOption = opt),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isSel
                          ? AppColors.sagePrimary.withAlpha(25)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSel
                            ? AppColors.sagePrimary
                            : Colors.transparent,
                      ),
                    ),
                    child: Text(
                      opt.label,
                      style: AppTypography.labelSmall.copyWith(
                        color: isSel
                            ? AppColors.sagePrimary
                            : AppColors.textSecondary,
                        fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ],
    );
  }

  // ── Filter & Sort Logic ──────────────────────────────────────────────────

  List<Review> _applyFilterAndSort(List<Review> all, String? myUid) {
    var result = [...all];

    // Filter
    if (_selectedFilter is int) {
      result = result.where((r) => r.rating == _selectedFilter).toList();
    } else if (_selectedFilter == 'madeIt') {
      result = result.where((r) => r.madeIt).toList();
    }

    // Sort
    switch (_sortOption) {
      case ReviewSortOption.newest:
        result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case ReviewSortOption.highest:
        result.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case ReviewSortOption.lowest:
        result.sort((a, b) => a.rating.compareTo(b.rating));
        break;
    }

    // Pin my review at top if present
    if (myUid != null && _selectedFilter == null) {
      final myIdx = result.indexWhere((r) => r.userId == myUid);
      if (myIdx > 0) {
        final mine = result.removeAt(myIdx);
        result.insert(0, mine);
      }
    }

    return result;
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
        margin: const EdgeInsets.only(right: 6),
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
