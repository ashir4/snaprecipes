import 'package:cloud_firestore/cloud_firestore.dart';

/// A single user review for a recipe.
///
/// Stored at: recipes/{recipeId}/reviews/{userId}
/// Document id equals the reviewer's uid so each user has at most one review
/// per recipe.
class Review {
  /// The Firebase uid of the reviewer.
  final String userId;

  /// Display name at time of review.
  final String userName;

  /// Profile photo URL — may be null for users without an avatar.
  final String? userPhotoUrl;

  /// Chosen food avatar id (e.g. 'strawberry', 'avocado') — nullable.
  final String? userAvatar;

  /// Star rating 1–5.
  final int rating;

  /// Written comment, max 300 characters.
  final String comment;

  /// Whether the reviewer has actually made this recipe.
  final bool madeIt;

  /// When the review was first written.
  final DateTime createdAt;

  /// When the review was last edited.
  final DateTime updatedAt;

  const Review({
    required this.userId,
    required this.userName,
    this.userPhotoUrl,
    this.userAvatar,
    required this.rating,
    required this.comment,
    required this.madeIt,
    required this.createdAt,
    required this.updatedAt,
  });

  // ── Serialisation ──────────────────────────────────────────────────────────

  /// Converts to a plain [Map] suitable for Firestore writes.
  /// Contains ONLY the allowed keys: userId, userName, userPhotoUrl,
  /// userAvatar (only if set), rating, comment, madeIt, createdAt, updatedAt.
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'userPhotoUrl': userPhotoUrl,
      if (userAvatar != null && userAvatar!.trim().isNotEmpty)
        'userAvatar': userAvatar!.trim(),
      'rating': rating,
      'comment': comment,
      'madeIt': madeIt,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  /// Builds a [Review] from a Firestore document snapshot's [data] map and its
  /// document [id] (the user's uid).
  factory Review.fromFirestore(Map<String, dynamic> data, String id) {
    DateTime _parseTs(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      return DateTime.now();
    }

    return Review(
      userId: data['userId'] as String? ?? id,
      userName: data['userName'] as String? ?? 'Home Cook',
      userPhotoUrl: data['userPhotoUrl'] as String?,
      userAvatar: data['userAvatar'] as String?,
      rating: (data['rating'] as num?)?.toInt().clamp(1, 5) ?? 1,
      comment: data['comment'] as String? ?? '',
      madeIt: data['madeIt'] as bool? ?? false,
      createdAt: _parseTs(data['createdAt']),
      updatedAt: _parseTs(data['updatedAt']),
    );
  }

  Review copyWith({
    String? userId,
    String? userName,
    String? userPhotoUrl,
    String? userAvatar,
    int? rating,
    String? comment,
    bool? madeIt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Review(
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userPhotoUrl: userPhotoUrl ?? this.userPhotoUrl,
      userAvatar: userAvatar ?? this.userAvatar,
      rating: rating ?? this.rating,
      comment: comment ?? this.comment,
      madeIt: madeIt ?? this.madeIt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Review &&
          other.userId == userId &&
          other.updatedAt == updatedAt &&
          other.userAvatar == userAvatar;

  @override
  int get hashCode => Object.hash(userId, updatedAt, userAvatar);

  @override
  String toString() =>
      'Review(userId: $userId, userName: $userName, rating: $rating, avatar: $userAvatar)';
}

/// A lightweight summary computed client-side from a list of [Review]s.
class RatingSummary {
  final double averageRating;
  final int reviewCount;

  const RatingSummary({
    required this.averageRating,
    required this.reviewCount,
  });

  /// Returns "0.0" when there are no reviews.
  static const RatingSummary empty = RatingSummary(
    averageRating: 0.0,
    reviewCount: 0,
  );

  factory RatingSummary.fromReviews(List<Review> reviews) {
    if (reviews.isEmpty) return RatingSummary.empty;
    final total = reviews.fold<int>(0, (sum, r) => sum + r.rating);
    return RatingSummary(
      averageRating: total / reviews.length,
      reviewCount: reviews.length,
    );
  }

  @override
  String toString() =>
      'RatingSummary(avg: ${averageRating.toStringAsFixed(1)}, count: $reviewCount)';
}

