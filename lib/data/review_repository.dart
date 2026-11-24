import 'package:characters/characters.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_service.dart';
import '../models/review.dart';

// ===========================================================================
// ReviewRepository
// ===========================================================================

/// Firestore-backed repository for recipe reviews.
///
/// Path layout:
///   reviews live at:   recipes/{recipeId}/reviews/{userId}
///   reports live at:   reports/{auto-id}
///
/// One review per user per recipe — the document id IS the user's uid.
class ReviewRepository {
  ReviewRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  // ── Helpers ───────────────────────────────────────────────────────────────

  CollectionReference<Map<String, dynamic>> _reviewsCol(String recipeId) =>
      _firestore.collection('recipes').doc(recipeId).collection('reviews');

  CollectionReference<Map<String, dynamic>> get _reportsCol =>
      _firestore.collection('reports');

  /// Returns the currently signed-in user, or null when signed out.
  User? get _currentUser => _auth.currentUser;

  // ── Read ──────────────────────────────────────────────────────────────────

  /// Streams the latest 30 reviews for [recipeId] ordered by [createdAt]
  /// descending.  Emits an empty list when there are no reviews or when a
  /// document fails to parse.
  Stream<List<Review>> watchReviews(String recipeId) {
    if (recipeId.isEmpty) return const Stream.empty();

    return _reviewsCol(recipeId)
        .orderBy('createdAt', descending: true)
        .limit(30)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        try {
          return Review.fromFirestore(
              Map<String, dynamic>.from(doc.data()), doc.id);
        } catch (_) {
          return null;
        }
      }).whereType<Review>().toList();
    }).handleError((_) => <Review>[]);
  }

  // ── Write ─────────────────────────────────────────────────────────────────

  /// Creates or updates the signed-in user's review for [recipeId].
  ///
  /// - On create: sets both [createdAt] and [updatedAt] to server timestamp.
  /// - On update: preserves the existing [createdAt] and updates [updatedAt].
  /// - Throws [ReviewException] when the user is signed out or on Firestore
  ///   errors.
  Future<void> saveReview({
    required String recipeId,
    required int rating,
    required String comment,
    required bool madeIt,
  }) async {
    final user = _currentUser;
    if (user == null) throw const ReviewException('Must be signed in to review.');

    if (recipeId.isEmpty) throw const ReviewException('Invalid recipe.');

    final clampedRating = rating.clamp(1, 5);
    final trimmedComment = comment.trim().characters.take(300).toString();

    // Fetch user profile from users/{user.uid}
    DocumentSnapshot<Map<String, dynamic>>? profileDoc;
    try {
      profileDoc = await _firestore.collection('users').doc(user.uid).get();
    } catch (_) {
      // Fallback gracefully if profile cannot be fetched
    }

    final profileData = profileDoc?.data();
    final profileName = profileData?['displayName'] as String?;
    final authName = user.displayName;

    String rawName = (profileName != null && profileName.trim().isNotEmpty)
        ? profileName.trim()
        : ((authName != null && authName.trim().isNotEmpty)
            ? authName.trim()
            : 'Home Cook');

    final finalUserName = rawName.characters.take(40).toString();
    final avatarId = profileData?['avatarId'] as String?;

    final docRef = _reviewsCol(recipeId).doc(user.uid);

    try {
      final existing = await docRef.get();

      // Build the write map — ONLY the allowed keys:
      // userId, userName, userPhotoUrl, userAvatar (only if set), rating, comment, madeIt, createdAt, updatedAt
      final Map<String, dynamic> data = {
        'userId': user.uid,
        'userName': finalUserName,
        'userPhotoUrl': user.photoURL,
        if (avatarId != null && avatarId.trim().isNotEmpty)
          'userAvatar': avatarId.trim(),
        'rating': clampedRating,
        'comment': trimmedComment,
        'madeIt': madeIt,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (existing.exists) {
        // Preserve original createdAt — do NOT overwrite it on update.
        data['createdAt'] = existing.data()?['createdAt'] ?? FieldValue.serverTimestamp();
        await docRef.set(data);
      } else {
        // New review — also set createdAt.
        data['createdAt'] = FieldValue.serverTimestamp();
        await docRef.set(data);
      }
    } on FirebaseException catch (e) {
      throw ReviewException('Failed to save review: ${e.message ?? e.code}');
    }
  }

  /// Deletes the signed-in user's own review for [recipeId].
  /// Silently does nothing when signed out.
  Future<void> deleteReview(String recipeId) async {
    final user = _currentUser;
    if (user == null || recipeId.isEmpty) return;

    try {
      await _reviewsCol(recipeId).doc(user.uid).delete();
    } on FirebaseException catch (e) {
      throw ReviewException('Failed to delete review: ${e.message ?? e.code}');
    }
  }

  /// Admin-only: deletes any user's review document by [userId].
  /// No auth check here — the caller must ensure the current user is an admin.
  Future<void> deleteReviewByUserId(String recipeId, String userId) async {
    if (recipeId.isEmpty || userId.isEmpty) return;
    try {
      await _reviewsCol(recipeId).doc(userId).delete();
    } on FirebaseException catch (e) {
      throw ReviewException(
          'Failed to delete review: ${e.message ?? e.code}');
    }
  }

  /// Reports a review written by [reviewUserId] on [recipeId].
  ///
  /// Writes a document to the top-level "reports" collection.
  /// Silently does nothing when the reporter is signed out.
  Future<void> reportReview({
    required String recipeId,
    required String reviewUserId,
    required String reason,
  }) async {
    final reporter = _currentUser;
    if (reporter == null) return;

    try {
      await _reportsCol.add({
        'recipeId': recipeId,
        'reviewUserId': reviewUserId,
        'reporterId': reporter.uid,
        'reason': reason.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw ReviewException('Failed to report review: ${e.message ?? e.code}');
    }
  }
}

// ===========================================================================
// Exception
// ===========================================================================

class ReviewException implements Exception {
  final String message;
  const ReviewException(this.message);

  @override
  String toString() => 'ReviewException: $message';
}

// ===========================================================================
// Riverpod providers
// ===========================================================================

/// Provides the [ReviewRepository] singleton, backed by the app-wide
/// [FirebaseFirestore] and [FirebaseAuth] instances.
final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  return ReviewRepository(
    FirebaseFirestore.instance,
    FirebaseAuth.instance,
  );
});

/// Streams the latest 30 reviews for the given [recipeId].
/// Family parameter: recipeId (String).
final reviewsProvider =
    StreamProvider.family<List<Review>, String>((ref, recipeId) {
  if (recipeId.isEmpty) return const Stream.empty();
  return ref.watch(reviewRepositoryProvider).watchReviews(recipeId);
});

/// Derives the signed-in user's own review from [reviewsProvider], or null
/// when the user is signed out or hasn't reviewed yet.
/// Family parameter: recipeId (String).
final myReviewProvider =
    Provider.family<Review?, String>((ref, recipeId) {
  // Watch the auth state to react to sign-in / sign-out.
  final authAsync = ref.watch(authStateProvider);
  final uid = authAsync.valueOrNull?.uid;
  if (uid == null) return null;

  final reviews = ref.watch(reviewsProvider(recipeId)).valueOrNull ?? [];
  try {
    return reviews.firstWhere((r) => r.userId == uid);
  } on StateError {
    return null; // user has not reviewed this recipe yet
  }
});

/// Computes [RatingSummary] (average rating + count) from [reviewsProvider].
/// Family parameter: recipeId (String).
final ratingSummaryProvider =
    Provider.family<RatingSummary, String>((ref, recipeId) {
  final reviewsAsync = ref.watch(reviewsProvider(recipeId));
  final reviews = reviewsAsync.valueOrNull ?? [];
  return RatingSummary.fromReviews(reviews);
});
