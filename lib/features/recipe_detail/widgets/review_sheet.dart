import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../data/review_repository.dart';
import '../../../models/review.dart';
import 'star_rating.dart';

/// Bottom sheet for writing or editing a review.
///
/// Pass [existing] when editing.  Pass [recipeId] always.
class ReviewSheet extends ConsumerStatefulWidget {
  final String recipeId;
  final Review? existing;

  const ReviewSheet({
    super.key,
    required this.recipeId,
    this.existing,
  });

  static Future<void> show(
    BuildContext context,
    WidgetRef ref, {
    required String recipeId,
    Review? existing,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReviewSheet(recipeId: recipeId, existing: existing),
    );
  }

  @override
  ConsumerState<ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<ReviewSheet> {
  late int _rating;
  late bool _madeIt;
  late final TextEditingController _commentCtrl;
  bool _isSaving = false;
  bool _isDeleting = false;

  static const int _maxChars = 300;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _rating = e?.rating ?? 0;
    _madeIt = e?.madeIt ?? false;
    _commentCtrl = TextEditingController(text: e?.comment ?? '');
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_rating == 0) {
      _snack('Please select a star rating.', isError: true);
      return;
    }
    setState(() => _isSaving = true);
    try {
      await ref.read(reviewRepositoryProvider).saveReview(
            recipeId: widget.recipeId,
            rating: _rating,
            comment: _commentCtrl.text,
            madeIt: _madeIt,
          );
      if (mounted) {
        Navigator.of(context).pop();
        _snack(
          widget.existing == null ? 'Review posted!' : 'Review updated!',
        );
      }
    } on ReviewException catch (e) {
      if (mounted) _snack(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete your review?'),
        content: const Text('This cannot be undone.'),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style:
                TextButton.styleFrom(foregroundColor: AppColors.favoriteRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await ref
          .read(reviewRepositoryProvider)
          .deleteReview(widget.recipeId);
      if (mounted) {
        Navigator.of(context).pop();
        _snack('Review deleted.');
      }
    } on ReviewException catch (e) {
      if (mounted) _snack(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  void _snack(String msg, {bool isError = false}) {
    showAppSnackBar(
      context,
      msg,
      type: isError ? AppSnackBarType.error : AppSnackBarType.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        color: AppColors.creamBackground,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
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

            // Title
            Text(
              isEditing ? 'Edit your review' : 'Write a review',
              style: AppTypography.titleMedium,
            ),
            const SizedBox(height: 20),

            // Star picker
            Text('Rating *',
                style: AppTypography.labelLarge
                    .copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            StarRating(
              rating: _rating.toDouble(),
              size: 36,
              interactive: true,
              onRatingChanged: (r) => setState(() => _rating = r),
            ),
            const SizedBox(height: 20),

            // "Made it" switch
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.restaurant_rounded,
                            size: 18, color: AppColors.sagePrimary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'I made this recipe',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelLarge,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _madeIt,
                    onChanged: (v) => setState(() => _madeIt = v),
                    activeThumbColor: AppColors.sagePrimary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Comment
            Text('Comment (optional)',
                style: AppTypography.labelLarge
                    .copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            TextFormField(
              controller: _commentCtrl,
              maxLines: 4,
              maxLength: _maxChars,
              style: AppTypography.bodyMedium
                  .copyWith(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Share your thoughts…',
                hintStyle: AppTypography.bodyMedium,
                filled: true,
                fillColor: AppColors.surfaceWhite,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                      const BorderSide(color: AppColors.borderLight),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                      const BorderSide(color: AppColors.borderLight),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                      color: AppColors.sagePrimary, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Save button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed:
                    (_isSaving || _isDeleting) ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.sagePrimary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppColors.sageLight,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: Colors.white),
                      )
                    : Text(
                        isEditing ? 'Update review' : 'Post review',
                        style: AppTypography.labelLarge
                            .copyWith(color: Colors.white),
                      ),
              ),
            ),

            // Delete button (edit mode only)
            if (isEditing) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton(
                  onPressed:
                      (_isSaving || _isDeleting) ? null : _confirmDelete,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.favoriteRed,
                    side: const BorderSide(color: AppColors.favoriteRed),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _isDeleting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.favoriteRed),
                        )
                      : const Text('Delete my review'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

