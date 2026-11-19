import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/review_repository.dart';
import '../../../features/auth/admin_provider.dart';
import '../../../models/review.dart';
import 'review_sheet.dart';
import 'star_rating.dart';

/// A single review card.  Shows the reviewer's avatar, name, stars, date,
/// optional "Made it" badge, and comment.
///
/// The signed-in user's card is highlighted with a subtle sage border.
/// Other users' cards show a three-dot menu with Report (and admin-only Delete).
class ReviewCard extends ConsumerWidget {
  final Review review;
  final String recipeId;
  final bool isOwnReview;

  const ReviewCard({
    super.key,
    required this.review,
    required this.recipeId,
    this.isOwnReview = false,
  });

  // ── Relative date ─────────────────────────────────────────────────────────

  String _relativeDate(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    if (diff.inDays < 30) return '${(diff.inDays / 7).floor()}w ago';
    if (diff.inDays < 365) return '${(diff.inDays / 30).floor()}mo ago';
    return '${(diff.inDays / 365).floor()}y ago';
  }

  // ── Report sheet ──────────────────────────────────────────────────────────

  void _openReportSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ReportSheet(
        recipeId: recipeId,
        reviewUserId: review.userId,
      ),
    );
  }

  // ── Admin delete ──────────────────────────────────────────────────────────

  Future<void> _adminDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this review?'),
        content: const Text('Admin action — cannot be undone.'),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.favoriteRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(reviewRepositoryProvider)
          .deleteReviewByUserId(recipeId, review.userId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Review deleted.'),
            backgroundColor: AppColors.sagePrimary,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } on ReviewException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider);
    final showMenu = !isOwnReview; // own review has edit via ReviewSheet

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isOwnReview
              ? AppColors.sagePrimary.withAlpha(90)
              : AppColors.borderLight,
          width: isOwnReview ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkForestGreen.withAlpha(6),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header row ───────────────────────────────────────────────────
          Row(
            children: [
              // Avatar
              _Avatar(
                photoUrl: review.userPhotoUrl,
                name: review.userName,
              ),
              const SizedBox(width: 10),

              // Name + stars + date
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isOwnReview ? 'Your review' : review.userName,
                            style: AppTypography.labelLarge.copyWith(
                              color: isOwnReview
                                  ? AppColors.sageDark
                                  : AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (review.madeIt)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.lightGreenChip,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.check_circle_rounded,
                                    size: 11,
                                    color: AppColors.sagePrimary),
                                const SizedBox(width: 3),
                                Text(
                                  'Made it',
                                  style: AppTypography.labelSmall.copyWith(
                                    color: AppColors.sageDark,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        StarRating(
                          rating: review.rating.toDouble(),
                          size: 13,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _relativeDate(review.updatedAt),
                          style: AppTypography.labelSmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Three-dot menu (other users' reviews)
              if (showMenu)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded,
                      size: 18, color: AppColors.textMuted),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  color: AppColors.surfaceWhite,
                  onSelected: (value) {
                    if (value == 'report') {
                      _openReportSheet(context, ref);
                    } else if (value == 'admin_delete') {
                      _adminDelete(context, ref);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'report',
                      child: Row(
                        children: [
                          Icon(Icons.flag_outlined,
                              size: 16, color: AppColors.textSecondary),
                          SizedBox(width: 10),
                          Text('Report'),
                        ],
                      ),
                    ),
                    if (isAdmin)
                      PopupMenuItem(
                        value: 'admin_delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded,
                                size: 16, color: Colors.red.shade600),
                            const SizedBox(width: 10),
                            Text('Delete review',
                                style: TextStyle(color: Colors.red.shade600)),
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          ),

          // ── Comment ──────────────────────────────────────────────────────
          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              review.comment,
              style: AppTypography.bodyMedium
                  .copyWith(color: AppColors.textPrimary, height: 1.45),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Avatar ────────────────────────────────────────────────────────────────────

class _Avatar extends StatelessWidget {
  final String? photoUrl;
  final String name;

  const _Avatar({required this.photoUrl, required this.name});

  @override
  Widget build(BuildContext context) {
    final letter = name.isNotEmpty ? name[0].toUpperCase() : '?';

    if (photoUrl != null && photoUrl!.isNotEmpty) {
      return CircleAvatar(
        radius: 20,
        backgroundImage: NetworkImage(photoUrl!),
        backgroundColor: AppColors.lightGreenChip,
        onBackgroundImageError: (_, __) {},
      );
    }

    return CircleAvatar(
      radius: 20,
      backgroundColor: AppColors.lightGreenChip,
      child: Text(
        letter,
        style: AppTypography.labelLarge.copyWith(
          color: AppColors.sageDark,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ── Report sheet ──────────────────────────────────────────────────────────────

class _ReportSheet extends ConsumerStatefulWidget {
  final String recipeId;
  final String reviewUserId;

  const _ReportSheet({
    required this.recipeId,
    required this.reviewUserId,
  });

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  String? _selectedReason;
  bool _isSending = false;
  bool _done = false;

  static const _reasons = ['Spam', 'Inappropriate', 'Other'];

  Future<void> _send() async {
    if (_selectedReason == null) return;
    setState(() => _isSending = true);
    try {
      await ref.read(reviewRepositoryProvider).reportReview(
            recipeId: widget.recipeId,
            reviewUserId: widget.reviewUserId,
            reason: _selectedReason!,
          );
      if (mounted) setState(() => _done = true);
    } catch (_) {
      if (mounted) setState(() => _done = true); // still thank them
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        color: AppColors.creamBackground,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: _done
          ? _DoneView(onClose: () => Navigator.pop(context))
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderLight,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text('Report this review', style: AppTypography.titleSmall),
                const SizedBox(height: 4),
                Text('Why are you reporting this?',
                    style: AppTypography.bodySmall),
                const SizedBox(height: 16),

                ..._reasons.map((r) => RadioListTile<String>(
                      title: Text(r, style: AppTypography.bodyMedium),
                      value: r,
                      groupValue: _selectedReason,
                      onChanged: (v) => setState(() => _selectedReason = v),
                      activeColor: AppColors.sagePrimary,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                    )),

                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed:
                        (_selectedReason == null || _isSending) ? null : _send,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.sagePrimary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.sageLight,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    child: _isSending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.5, color: Colors.white),
                          )
                        : Text('Submit report',
                            style: AppTypography.labelLarge
                                .copyWith(color: Colors.white)),
                  ),
                ),
              ],
            ),
    );
  }
}

class _DoneView extends StatelessWidget {
  final VoidCallback onClose;

  const _DoneView({required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 20),
        const Icon(Icons.check_circle_rounded,
            size: 48, color: AppColors.sagePrimary),
        const SizedBox(height: 12),
        Text('Thanks, we will review it.',
            style: AppTypography.titleSmall, textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Text('Your report has been submitted.',
            style: AppTypography.bodySmall, textAlign: TextAlign.center),
        const SizedBox(height: 20),
        TextButton(
          onPressed: onClose,
          child: Text('Close',
              style: AppTypography.labelLarge
                  .copyWith(color: AppColors.sagePrimary)),
        ),
      ],
    );
  }
}

