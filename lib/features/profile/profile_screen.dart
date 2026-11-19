import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/seed_service.dart';
import '../auth/admin_provider.dart';
import '../auth/auth_service.dart';

// ---------------------------------------------------------------------------
// URL constants
// ---------------------------------------------------------------------------

class _Urls {
  _Urls._();
  /// Replace with your real Privacy Policy URL when available.
  static const String privacyPolicy = 'https://example.com/privacy-policy';
}

// ---------------------------------------------------------------------------
// Root screen — switches between signed-out and signed-in views
// ---------------------------------------------------------------------------

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);

    return authState.when(
      loading: () => const Scaffold(
        backgroundColor: AppColors.creamBackground,
        body: Center(child: CircularProgressIndicator(color: AppColors.sagePrimary)),
      ),
      error: (_, __) => const Scaffold(
        backgroundColor: AppColors.creamBackground,
        body: Center(child: Text('Something went wrong.')),
      ),
      data: (user) =>
          user == null ? const _SignedOutProfile() : _SignedInProfile(user: user),
    );
  }
}

// ===========================================================================
// SIGNED-OUT VIEW
// ===========================================================================

class _SignedOutProfile extends ConsumerStatefulWidget {
  const _SignedOutProfile();

  @override
  ConsumerState<_SignedOutProfile> createState() => _SignedOutProfileState();
}

class _SignedOutProfileState extends ConsumerState<_SignedOutProfile> {
  bool _isSigningIn = false;
  bool _isSeeding = false;

  // -------------------------------------------------------------------------
  // Google sign-in
  // -------------------------------------------------------------------------
  Future<void> _handleGoogleSignIn() async {
    if (_isSigningIn) return;
    setState(() => _isSigningIn = true);
    try {
      final service = ref.read(authServiceProvider);
      final user = await service.signInWithGoogle();
      if (user == null && mounted) {
        // User cancelled — do nothing
      }
    } on AuthException catch (e) {
      if (mounted) _showError(e.message);
    } finally {
      if (mounted) setState(() => _isSigningIn = false);
    }
  }

  // -------------------------------------------------------------------------
  // Coming-soon actions
  // -------------------------------------------------------------------------
  void _showComingSoon() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Coming soon!'),
        backgroundColor: AppColors.sagePrimary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Privacy policy
  // -------------------------------------------------------------------------
  Future<void> _openPrivacyPolicy() async {
    final uri = Uri.parse(_Urls.privacyPolicy);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      _showError('Could not open the Privacy Policy.');
    }
  }

  // -------------------------------------------------------------------------
  // Debug seed
  // -------------------------------------------------------------------------
  Future<void> _handleSeedRecipes() async {
    setState(() => _isSeeding = true);
    try {
      await seedRecipes();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sample recipes uploaded successfully!'),
            backgroundColor: AppColors.sagePrimary,
          ),
        );
      }
    } catch (e) {
      if (mounted) _showError('Failed to upload recipes: $e');
    } finally {
      if (mounted) setState(() => _isSeeding = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.screenPadding,
            vertical: 8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Feature card ────────────────────────────────────────────
              _FeatureCard(),

              const SizedBox(height: 28),

              // ── Continue with Google ─────────────────────────────────────
              _GoogleButton(
                isLoading: _isSigningIn,
                onTap: _handleGoogleSignIn,
              ),

              const SizedBox(height: 12),

              // ── Sign in with email ───────────────────────────────────────
              _SageButton(
                label: 'Sign in with email',
                onTap: _showComingSoon,
              ),

              const SizedBox(height: 20),

              // ── Create an account ────────────────────────────────────────
              Center(
                child: GestureDetector(
                  onTap: _showComingSoon,
                  child: Text(
                    'Create an account',
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.sagePrimary,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.sagePrimary,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // ── Privacy Policy ───────────────────────────────────────────
              Center(
                child: GestureDetector(
                  onTap: _openPrivacyPolicy,
                  child: Text(
                    'Privacy Policy',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textMuted,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.textMuted,
                    ),
                  ),
                ),
              ),

              // ── Debug ────────────────────────────────────────────────────
              if (kDebugMode) ...[
                const SizedBox(height: 32),
                _DebugSeedButton(isSeeding: _isSeeding, onTap: _handleSeedRecipes),
              ],

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// SIGNED-IN VIEW
// ===========================================================================

class _SignedInProfile extends ConsumerStatefulWidget {
  const _SignedInProfile({required this.user});
  final User user;

  @override
  ConsumerState<_SignedInProfile> createState() => _SignedInProfileState();
}

class _SignedInProfileState extends ConsumerState<_SignedInProfile> {
  bool _isSigningOut = false;
  bool _isDeletingAccount = false;
  bool _isSeeding = false;

  // -------------------------------------------------------------------------
  // Sign out
  // -------------------------------------------------------------------------
  Future<void> _handleSignOut() async {
    setState(() => _isSigningOut = true);
    try {
      await ref.read(authServiceProvider).signOut();
    } finally {
      if (mounted) setState(() => _isSigningOut = false);
    }
  }

  // -------------------------------------------------------------------------
  // Delete account
  // -------------------------------------------------------------------------
  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        ),
        title: Text('Delete account?', style: AppTypography.titleMedium),
        content: Text(
          'All your data will be permanently deleted. '
          'You will be asked to sign in again to confirm.',
          style: AppTypography.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: AppTypography.labelLarge
                  .copyWith(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Delete',
              style: AppTypography.labelLarge.copyWith(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeletingAccount = true);
    try {
      await ref.read(authServiceProvider).deleteAccount();
    } on AuthException catch (e) {
      if (!mounted) return;
      // If re-login failed or was cancelled, show a clear message.
      final isReloginIssue = e.code == 'requires-recent-login' || e.code == 'cancelled';
      _showError(
        isReloginIssue
            ? 'Please sign in again to verify it\'s you, then try deleting your account.'
            : e.message,
      );
    } finally {
      if (mounted) setState(() => _isDeletingAccount = false);
    }
  }

  // -------------------------------------------------------------------------
  // Debug seed
  // -------------------------------------------------------------------------
  Future<void> _handleSeedRecipes() async {
    setState(() => _isSeeding = true);
    try {
      await seedRecipes();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sample recipes uploaded successfully!'),
            backgroundColor: AppColors.sagePrimary,
          ),
        );
      }
    } catch (e) {
      if (mounted) _showError('Failed to upload recipes: $e');
    } finally {
      if (mounted) setState(() => _isSeeding = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final isAdmin = ref.watch(isAdminProvider);

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.screenPadding,
            vertical: 8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Avatar + name + email ─────────────────────────────────────
              _UserCard(user: user),

              const SizedBox(height: 28),

              // ── Admin: Add new recipe ─────────────────────────────────────
              if (isAdmin) ...[
                _AdminButton(
                  onTap: () => context.push('/admin/add-recipe'),
                ),
                const SizedBox(height: 16),
              ],

              // ── Sign out ──────────────────────────────────────────────────
              _SageButton(
                label: _isSigningOut ? 'Signing out…' : 'Sign out',
                onTap: _isSigningOut ? null : _handleSignOut,
              ),

              const SizedBox(height: 12),

              // ── Delete account ────────────────────────────────────────────
              Center(
                child: GestureDetector(
                  onTap: (_isDeletingAccount) ? null : _confirmDeleteAccount,
                  child: _isDeletingAccount
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.red,
                          ),
                        )
                      : Text(
                          'Delete account',
                          style: AppTypography.bodyMedium.copyWith(
                            color: Colors.red,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                            decorationColor: Colors.red,
                          ),
                        ),
                ),
              ),

              // ── Debug ─────────────────────────────────────────────────────
              if (kDebugMode) ...[
                const SizedBox(height: 32),
                _DebugSeedButton(isSeeding: _isSeeding, onTap: _handleSeedRecipes),
              ],

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// SHARED WIDGETS
// ===========================================================================

// ── Feature card (signed-out) ────────────────────────────────────────────────

class _FeatureCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.lightGreenChip,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Make yourself at home', style: AppTypography.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Sign in to leave reviews and tell us what you made.',
            style: AppTypography.bodyMedium,
          ),
          const SizedBox(height: 20),
          _FeatureRow(
            icon: Icons.rate_review_outlined,
            label: 'Leave reviews on recipes',
          ),
          const SizedBox(height: 12),
          _FeatureRow(
            icon: Icons.check_circle_outline_rounded,
            label: 'Mark recipes you have made',
          ),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.sagePrimary, size: 20),
        const SizedBox(width: 10),
        Text(label, style: AppTypography.bodyLarge),
      ],
    );
  }
}

// ── User card (signed-in) ────────────────────────────────────────────────────

class _UserCard extends StatelessWidget {
  const _UserCard({required this.user});
  final User user;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          // Avatar
          CircleAvatar(
            radius: 32,
            backgroundColor: AppColors.lightGreenChip,
            backgroundImage: (user.photoURL != null && user.photoURL!.isNotEmpty)
                ? NetworkImage(user.photoURL!)
                : null,
            child: (user.photoURL == null || user.photoURL!.isEmpty)
                ? const Icon(Icons.person_rounded, size: 36, color: AppColors.sagePrimary)
                : null,
          ),
          const SizedBox(width: 16),
          // Name + email
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (user.displayName != null && user.displayName!.isNotEmpty)
                  Text(
                    user.displayName!,
                    style: AppTypography.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                if (user.email != null && user.email!.isNotEmpty)
                  Text(
                    user.email!,
                    style: AppTypography.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Admin button ──────────────────────────────────────────────────────────────

class _AdminButton extends StatelessWidget {
  const _AdminButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.lightGreenChip,
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          border: Border.all(color: AppColors.sagePrimary, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add_circle_outline_rounded,
                color: AppColors.sagePrimary, size: 20),
            const SizedBox(width: 8),
            Text(
              'Add new recipe',
              style: AppTypography.labelLarge
                  .copyWith(color: AppColors.sagePrimary),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Google button ────────────────────────────────────────────────────────────

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.isLoading, required this.onTap});
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          border: Border.all(color: AppColors.borderLight, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.sagePrimary,
                ),
              )
            else ...[
              // Simple "G" mark using a styled text — no SVG dependency needed
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.lightGreenChip,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  'G',
                  style: AppTypography.labelMedium.copyWith(
                    color: AppColors.sagePrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text('Continue with Google', style: AppTypography.labelLarge),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Sage-green filled button ──────────────────────────────────────────────────

class _SageButton extends StatelessWidget {
  const _SageButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: onTap == null ? AppColors.sageLight : AppColors.sagePrimary,
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        ),
        child: Text(
          label,
          style: AppTypography.labelLarge.copyWith(color: AppColors.surfaceWhite),
        ),
      ),
    );
  }
}

// ── Debug seed button ─────────────────────────────────────────────────────────

class _DebugSeedButton extends StatelessWidget {
  const _DebugSeedButton({required this.isSeeding, required this.onTap});
  final bool isSeeding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: isSeeding ? null : onTap,
      icon: isSeeding
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : const Icon(Icons.cloud_upload_outlined),
      label: const Text('Upload sample recipes (debug)'),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.sagePrimary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
