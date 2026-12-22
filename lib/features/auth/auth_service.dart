import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

// ---------------------------------------------------------------------------
// Riverpod providers
// ---------------------------------------------------------------------------

/// Streams the currently signed-in Firebase [User], or `null` when signed out.
final authStateProvider = StreamProvider<User?>(
  (ref) => FirebaseAuth.instance.authStateChanges(),
);

/// Provides the [AuthService] singleton.
final authServiceProvider = Provider<AuthService>(
  (ref) => AuthService(FirebaseAuth.instance),
);

// ---------------------------------------------------------------------------
// AuthService
// ---------------------------------------------------------------------------

class AuthService {
  AuthService(this._auth);

  final FirebaseAuth _auth;

  GoogleSignIn get _googleSignIn => GoogleSignIn.instance;

  // -------------------------------------------------------------------------
  // Sign in with Email & Password
  // -------------------------------------------------------------------------
  Future<User?> signInWithEmail(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );
      return credential.user;
    } on FirebaseAuthException catch (e) {
      throw AuthException(
        code: e.code,
        message: _friendlyMessage(e.code),
        original: e,
      );
    } catch (e) {
      throw AuthException(
        code: 'unknown',
        message: 'Sign-in failed. Please try again.',
        original: e,
      );
    }
  }

  // -------------------------------------------------------------------------
  // Sign up with Email & Password
  // -------------------------------------------------------------------------
  Future<User?> signUpWithEmail(String name, String email, String password) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );
      final user = credential.user;
      if (user != null) {
        final trimmedName = name.trim();
        if (trimmedName.isNotEmpty) {
          await user.updateDisplayName(trimmedName);
        }

        // Create Firestore document users/{uid}
        try {
          final docRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
          await docRef.set({
            'displayName': trimmedName,
            'email': email.trim(),
            'createdAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        } catch (_) {}

        // Send verification email
        try {
          await user.sendEmailVerification();
        } catch (_) {}
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw AuthException(
        code: e.code,
        message: _friendlyMessage(e.code),
        original: e,
      );
    } catch (e) {
      throw AuthException(
        code: 'unknown',
        message: 'Registration failed. Please try again.',
        original: e,
      );
    }
  }

  // -------------------------------------------------------------------------
  // Send Password Reset Email
  // -------------------------------------------------------------------------
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthException(
        code: e.code,
        message: _friendlyMessage(e.code),
        original: e,
      );
    } catch (e) {
      throw AuthException(
        code: 'unknown',
        message: 'Could not send password reset email.',
        original: e,
      );
    }
  }

  // -------------------------------------------------------------------------
  // Send Email Verification
  // -------------------------------------------------------------------------
  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await user.sendEmailVerification();
    } catch (_) {}
  }

  // -------------------------------------------------------------------------
  // Re-authenticate with Email
  // -------------------------------------------------------------------------
  Future<void> reauthenticateWithEmail(String password) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) return;
    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: password.trim(),
      );
      await user.reauthenticateWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      throw AuthException(
        code: e.code,
        message: _friendlyMessage(e.code),
        original: e,
      );
    } catch (e) {
      throw AuthException(
        code: 'unknown',
        message: 'Re-authentication failed.',
        original: e,
      );
    }
  }

  // -------------------------------------------------------------------------
  // Sign in with Google
  // -------------------------------------------------------------------------
  Future<User?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount googleUser =
          await _googleSignIn.authenticate();

      final GoogleSignInAuthentication googleAuth =
          googleUser.authentication;

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      final UserCredential userCredential =
          await _auth.signInWithCredential(credential);

      return userCredential.user;
    } on FirebaseAuthException catch (e) {
      throw AuthException(
        code: e.code,
        message: _friendlyMessage(e.code),
        original: e,
      );
    } catch (e) {
      final msg = e.toString();
      if (_isCancellation(msg)) return null;
      throw AuthException(
        code: 'unknown',
        message: 'Sign-in failed. Please try again.',
        original: e,
      );
    }
  }

  // -------------------------------------------------------------------------
  // Sign out
  // -------------------------------------------------------------------------
  Future<void> signOut() async {
    try {
      await _auth.signOut();
      await _googleSignIn.signOut();
    } catch (_) {}
  }

  // -------------------------------------------------------------------------
  // Delete account
  // -------------------------------------------------------------------------
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final isGoogleUser = user.providerData.any((p) => p.providerId == 'google.com');

    try {
      if (isGoogleUser) {
        await _reauthenticateWithGoogle(user);
      }
      await user.delete();
      if (isGoogleUser) {
        await _googleSignIn.signOut();
      }
    } on FirebaseAuthException catch (e) {
      throw AuthException(
        code: e.code,
        message: _friendlyMessage(e.code),
        original: e,
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException(
        code: 'unknown',
        message: 'Could not delete account. Please try again.',
        original: e,
      );
    }
  }

  // -------------------------------------------------------------------------
  // Private helpers
  // -------------------------------------------------------------------------

  Future<void> _reauthenticateWithGoogle(User user) async {
    try {
      final GoogleSignInAccount googleUser = await _googleSignIn.authenticate();
      final GoogleSignInAuthentication googleAuth =
          googleUser.authentication;

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      await user.reauthenticateWithCredential(credential);
    } catch (e) {
      final msg = e.toString();
      if (_isCancellation(msg)) {
        throw const AuthException(
          code: 'cancelled',
          message: 'Re-authentication was cancelled.',
        );
      }
      rethrow;
    }
  }

  bool _isCancellation(String errorMsg) {
    final lower = errorMsg.toLowerCase();
    return lower.contains('cancel') ||
        lower.contains('access_denied') ||
        lower.contains('sign_in_canceled') ||
        lower.contains('sign in canceled');
  }

  String _friendlyMessage(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Wrong email or password.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'weak-password':
        return 'Password should be at least 6 characters.';
      case 'network-request-failed':
        return 'No internet connection. Please check your network.';
      case 'too-many-requests':
        return 'Too many attempts, try again later.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with a different sign-in method.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'requires-recent-login':
        return 'Please verify your password to continue.';
      case 'cancelled':
        return 'Action was cancelled.';
      default:
        return 'Authentication error ($code). Please try again.';
    }
  }
}

// ---------------------------------------------------------------------------
// Typed error
// ---------------------------------------------------------------------------

class AuthException implements Exception {
  const AuthException({
    required this.code,
    required this.message,
    this.original,
  });

  final String code;
  final String message;
  final Object? original;

  @override
  String toString() => 'AuthException($code): $message';
}
