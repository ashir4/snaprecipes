import 'package:characters/characters.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_service.dart';
import '../models/user_profile.dart';

/// Firestore repository for user profile documents at users/{uid}.
class UserProfileRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  UserProfileRepository(this._firestore, this._auth);

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore.collection('users').doc(uid);

  /// Streams the profile document at users/{uid}.
  /// If the document does not exist, falls back to Firebase Auth displayName and photoURL.
  Stream<UserProfile> watchProfile(String uid) {
    if (uid.isEmpty) return const Stream.empty();

    return _userDoc(uid).snapshots().map((snapshot) {
      final user = _auth.currentUser;
      final fallbackName = user?.displayName;
      final fallbackPhoto = user?.photoURL;

      if (!snapshot.exists || snapshot.data() == null) {
        return UserProfile(
          uid: uid,
          displayName: (fallbackName != null && fallbackName.trim().isNotEmpty)
              ? fallbackName.trim()
              : 'Home Cook',
          avatarId: null,
          photoUrl: fallbackPhoto,
        );
      }

      return UserProfile.fromFirestore(
        snapshot.data(),
        uid,
        fallbackDisplayName: fallbackName,
        fallbackPhotoUrl: fallbackPhoto,
      );
    });
  }

  /// Updates displayName and avatarId (nullable) for the signed-in user.
  /// Also updates FirebaseAuth currentUser.displayName.
  Future<void> updateProfile({
    required String displayName,
    required String? avatarId, required String uid,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('Must be signed in to update profile.');
    }

    final trimmedName = displayName.trim();
    if (trimmedName.isEmpty) {
      throw Exception('Name cannot be empty.');
    }
    final finalName = trimmedName.characters.take(40).toString();

    // 1. Update FirebaseAuth display name
    await user.updateDisplayName(finalName);

    // 2. Save to Firestore users/{uid}
    await _userDoc(user.uid).set({
      'displayName': finalName,
      'avatarId': avatarId,
    }, SetOptions(merge: true));
  }
}

// ── Riverpod providers ───────────────────────────────────────────────────────

final userProfileRepositoryProvider = Provider<UserProfileRepository>((ref) {
  return UserProfileRepository(
    FirebaseFirestore.instance,
    FirebaseAuth.instance,
  );
});

/// Streams the profile document for the signed-in user.
/// Falls back to Firebase Auth displayName and photoURL if doc doesn't exist.
final userProfileProvider = StreamProvider<UserProfile?>((ref) {
  final authAsync = ref.watch(authStateProvider);
  final user = authAsync.valueOrNull;
  if (user == null) return Stream.value(null);

  final repository = ref.watch(userProfileRepositoryProvider);
  return repository.watchProfile(user.uid);
});

