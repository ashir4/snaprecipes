import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/review_repository.dart';
import '../../../features/auth/auth_service.dart';
import '../../../models/review.dart';
import 'review_card.dart';
import 'review_sheet.dart';
import 'star_rating.dart';

/// Full reviews section: summary header, write/edit button, and review list.
/// Placed below Instructions in RecipeDetailScreen.
class ReviewsSection extends ConsumerWidget {
  final String recipeId;

  const ReviewsSection({super.key, required this.recipeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAsync = ref.watch(authStateProvider);
    final signedIn = authAsync.valueOrNull != null;

    final reviewsAsync = ref.watch(reviewsProvider(recipeId));
    final summary = ref.watch(ratingSummaryProvider(recipeId));
    final myReview = ref.watch(myReviewProvider(recipeId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Section header ────────────────────────────────────────────────
        Row(
          children: [
            Text(
              'Reviews',
              style: AppTypography.titleMedium.copyWith(fontSize: 18),
            ),
            const Spacer(),
            // Write / Edit button
            _WriteButton(
              signedIn: signedIn,
              myReview: myReview,
              recipeId: recipeId,
              ref: ref,
              context: context,
            ),
          ],
        ),

        const SizedBox(height: 14),

        // ── Rating summary ────────────────────────────────────────────────
        _RatingSummaryCard(summary: summary),

        const SizedBox(height: 16),

        // ── Review list ───────────────────────────────────────────────────
        reviewsAsync.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child:
                  CircularProgressIndicator(color: AppColors.sagePrimary),
            ),
          ),
          error: (e, _) => _ErrorBanner(message: e.toString()),
          data: (reviews) {
            if (reviews.isEmpty) {
              return _EmptyReviews(
                signedIn: signedIn,
                recipeId: recipeId,
              );
            }

            final uid = authAsync.valueOrNull?.uid;

            // Sort: own review first, rest by createdAt desc (already ordered)
            final sorted = [...reviews];
            if (uid != null) {
              sorted.sort((a, b) {
                if (a.userId == uid) return -1;
                if (b.userId == uid) return 1;
                return 0;
              });
            }

            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: sorted.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (ctx, i) {
                final r = sorted[i];
                return ReviewCard(
                  review: r,
                  recipeId: recipeId,
                  isOwnReview: uid != null && r.userId == uid,
                );
              },
            );
          },
        ),
      ],
    );
  }
}

// ── Write / Edit button ───────────────────────────────────────────────────────

class _WriteButton extends StatelessWidget {
  final bool signedIn;
  final Review? myReview;
  final String recipeId;
  final WidgetRef ref;
  final BuildContext context;

  const _WriteButton({
    required this.signedIn,
    required this.myReview,
    required this.recipeId,
    required this.ref,
    required this.context,
  });

  @override
  Widget build(BuildContext _) {
    if (!signedIn) {
      return TextButton.icon(
        onPressed: () => context.go('/profile'),
        icon: const Icon(Icons.login_rounded,
            size: 16, color: AppColors.sagePrimary),
        label: Text(
          'Sign in to review',
          style: AppTypography.labelMedium
              .copyWith(color: AppColors.sagePrimary),
        ),
        style: TextButton.styleFrom(
          padding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      );
    }

    final label = myReview == null ? 'Write a review' : 'Edit your review';
    return TextButton.icon(
      onPressed: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) =>
            ReviewSheet(recipeId: recipeId, existing: myReview),
      ),
      icon: Icon(
        myReview == null
            ? Icons.rate_review_rounded
            : Icons.edit_rounded,
        size: 16,
        color: AppColors.sagePrimary,
      ),
      label: Text(
        label,
        style: AppTypography.labelMedium
            .copyWith(color: AppColors.sagePrimary),
      ),
      style: TextButton.styleFrom(
        padding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

// ── Rating summary card ───────────────────────────────────────────────────────

class _RatingSummaryCard extends StatelessWidget {
  final RatingSummary summary;

  const _RatingSummaryCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final hasRatings = summary.reviewCount > 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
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
          // Large average number
          Text(
            hasRatings
                ? summary.averageRating.toStringAsFixed(1)
                : '—',
            style: AppTypography.displayMedium.copyWith(
              fontSize: 42,
              fontWeight: FontWeight.w800,
              color: AppColors.darkForestGreen,
              height: 1.0,
            ),
          ),
          const SizedBox(width: 14),

          // Stars + count
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              StarRating(
                rating:
                    hasRatings ? summary.averageRating : 0.0,
                size: 22,
              ),
              const SizedBox(height: 4),
              Text(
                hasRatings
                    ? '${summary.reviewCount} ${summary.reviewCount == 1 ? 'review' : 'reviews'}'
                    : 'No reviews yet',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyReviews extends StatelessWidget {
  final bool signedIn;
  final String recipeId;

  const _EmptyReviews({required this.signedIn, required this.recipeId});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.lightGreenChip.withAlpha(80),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        children: [
          const Icon(Icons.rate_review_outlined,
              size: 36, color: AppColors.sageLight),
          const SizedBox(height: 10),
          Text(
            'No reviews yet.',
            style: AppTypography.labelLarge
                .copyWith(color: AppColors.darkForestGreen),
          ),
          const SizedBox(height: 4),
          Text(
            signedIn
                ? 'Be the first to leave a review!'
                : 'Sign in to be the first!',
            style: AppTypography.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── Error banner ──────────────────────────────────────────────────────────────

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded,
              color: Colors.red.shade600, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Could not load reviews.',
              style: AppTypography.bodySmall
                  .copyWith(color: Colors.red.shade700),
            ),
          ),
        ],
      ),
    );
  }
}

