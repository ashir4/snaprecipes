/// Model representing a user's profile stored at users/{uid}.
class UserProfile {
  final String uid;
  final String displayName;
  final String? avatarId;
  final String? photoUrl;

  const UserProfile({
    required this.uid,
    required this.displayName,
    this.avatarId,
    this.photoUrl,
  });

  Map<String, dynamic> toMap() {
    return {
      'displayName': displayName,
      'avatarId': avatarId,
    };
  }

  factory UserProfile.fromFirestore(
    Map<String, dynamic>? data,
    String uid, {
    String? fallbackDisplayName,
    String? fallbackPhotoUrl,
  }) {
    final rawName = data?['displayName'] as String?;
    final name = (rawName != null && rawName.trim().isNotEmpty)
        ? rawName.trim()
        : ((fallbackDisplayName != null && fallbackDisplayName.trim().isNotEmpty)
            ? fallbackDisplayName.trim()
            : 'Home Cook');

    return UserProfile(
      uid: uid,
      displayName: name,
      avatarId: data?['avatarId'] as String?,
      photoUrl: fallbackPhotoUrl,
    );
  }

  UserProfile copyWith({
    String? uid,
    String? displayName,
    String? avatarId,
    String? photoUrl,
  }) {
    return UserProfile(
      uid: uid ?? this.uid,
      displayName: displayName ?? this.displayName,
      avatarId: avatarId ?? this.avatarId,
      photoUrl: photoUrl ?? this.photoUrl,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserProfile &&
          other.uid == uid &&
          other.displayName == displayName &&
          other.avatarId == avatarId &&
          other.photoUrl == photoUrl;

  @override
  int get hashCode => Object.hash(uid, displayName, avatarId, photoUrl);

  @override
  String toString() =>
      'UserProfile(uid: $uid, displayName: $displayName, avatarId: $avatarId)';
}

