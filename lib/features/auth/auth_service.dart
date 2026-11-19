import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

// ---------------------------------------------------------------------------
// google_sign_in ^7.x API notes
//
// v7 is a full redesign:
//   • No more GoogleSignIn() constructor — use GoogleSignIn.instance (singleton)
//   • initialize() must be called once before any auth call (done in main.dart)
//   • signIn() is gone → use authenticate()
//   • accessToken moved to authorization; Firebase only needs idToken, which
//     is still in GoogleSignInAuthentication.idToken
//
// serverClientId (if you ever need it):
//   Firebase console → Project Settings → General → Your apps →
//   pick the Web app entry (or Google Cloud Console → APIs & Services →
//   Credentials → OAuth 2.0 client of type "Web application") → Client ID
//   Pass it to GoogleSignIn.instance.initialize(serverClientId: '...')
//   in main.dart, NOT here.
// ---------------------------------------------------------------------------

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

  // Convenience getter — the singleton never changes.
  GoogleSignIn get _googleSignIn => GoogleSignIn.instance;

  // -------------------------------------------------------------------------
  // Sign in with Google
  //
  // Returns the signed-in [User] on success.
  // Returns `null` if the user cancelled the picker without signing in.
  // Throws [AuthException] for Firebase / network errors — never crashes.
  // -------------------------------------------------------------------------
  Future<User?> signInWithGoogle() async {
    try {
      // Trigger the Google account picker (v7 API).
      // authenticate() throws if the user cancels — we catch that below.
      final GoogleSignInAccount googleUser =
          await _googleSignIn.authenticate();

      // Obtain the ID token from the signed-in account.
      // In v7 accessToken lives under authorizationClient; Firebase only
      // needs the idToken so we don't need to call authorizationForScopes.
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
        // accessToken intentionally omitted — not needed for Firebase sign-in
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
      // Covers user-cancelled picker, network errors, platform exceptions.
      final msg = e.toString();
      // "Sign in cancelled" / "access_denied" means the user pressed Back.
      if (_isCancellation(msg)) return null;
      throw AuthException(
        code: 'unknown',
        message: 'Sign-in failed. Please try again.',
        original: e,
      );
    }
  }

  // -------------------------------------------------------------------------
  // Sign out (Firebase + Google)
  // -------------------------------------------------------------------------
  Future<void> signOut() async {
    try {
      await _auth.signOut();
      await _googleSignIn.signOut();
    } catch (_) {
      // Best-effort: ignore errors during sign-out.
    }
  }

  // -------------------------------------------------------------------------
  // Delete the Firebase account and revoke the Google token
  //
  // Sensitive operations require re-authentication; this method
  // re-authenticates transparently before deleting.
  // -------------------------------------------------------------------------
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      await _reauthenticateWithGoogle(user);
      await user.delete();
      await _googleSignIn.signOut();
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
          await googleUser.authentication;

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
      case 'account-exists-with-different-credential':
        return 'An account already exists with a different sign-in method.';
      case 'invalid-credential':
        return 'The sign-in credential is invalid or has expired.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'network-request-failed':
        return 'No internet connection. Please check your network.';
      case 'requires-recent-login':
        return 'Please sign in again to continue.';
      case 'cancelled':
        return 'Re-authentication was cancelled.';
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
