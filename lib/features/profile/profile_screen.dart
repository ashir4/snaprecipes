import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/app_links.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/utils/avatars.dart';
import '../../core/widgets/settings_group.dart';
import '../../core/widgets/user_avatar.dart';
import '../../data/network_provider.dart';
import '../../data/recipes_provider.dart';
import '../../data/user_profile_repository.dart';
import '../../models/user_profile.dart';
import '../auth/admin_provider.dart';
import '../auth/auth_service.dart';
import '../preferences/default_units_provider.dart';

// ---------------------------------------------------------------------------
// URL constants — now in AppLinks
// ---------------------------------------------------------------------------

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

  Future<void> _handleGoogleSignIn() async {
    if (_isSigningIn) return;
    setState(() => _isSigningIn = true);
    try {
      final service = ref.read(authServiceProvider);
      await service.signInWithGoogle();
    } on AuthException catch (e) {
      if (mounted) _showError(e.message);
    } finally {
      if (mounted) setState(() => _isSigningIn = false);
    }
  }

  void _showComingSoon() {
    showAppSnackBar(context, 'Coming soon!', type: AppSnackBarType.info);
  }

  Future<void> _openPrivacyPolicy() => _LinkHelper.openUrl(
        context,
        AppLinks.privacyPolicyUrl,
      );

  void _showError(String msg) {
    showAppSnackBar(context, msg, type: AppSnackBarType.error);
  }

  @override
  Widget build(BuildContext context) {
    final favCount = ref.watch(favoriteRecipeIdsProvider).length;
    final cookbooks = ref.watch(cookbooksProvider);
    final cookbookCount = cookbooks.where((c) => !c.isDefault).length;
    final notesMap = ref.watch(recipeNotesProvider);
    final notesCount = notesMap.values.where((v) => v.trim().isNotEmpty).length;
    final isUS = ref.watch(defaultUnitsProvider);

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppConstants.screenPadding,
            8,
            AppConstants.screenPadding,
            getBottomNavContentPadding(context),
          ),
          child: ResponsiveContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Feature / sign-in card ──────────────────────────────────
              _FeatureCard(),
              const SizedBox(height: 20),
              _GoogleButton(isLoading: _isSigningIn, onTap: _handleGoogleSignIn),
              const SizedBox(height: 10),
              _SageButton(
                label: 'Sign in with email',
                onTap: () => context.push('/auth/email-sign-in'),
              ),
              const SizedBox(height: 16),
              Center(
                child: GestureDetector(
                  onTap: () => context.push('/auth/email-sign-up'),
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
              const SizedBox(height: 28),

              // ── MY ACTIVITY ─────────────────────────────────────────────
              _ActivityGroup(
                favCount: favCount,
                cookbookCount: cookbookCount,
                notesCount: notesCount,
              ),
              const SizedBox(height: 20),

              // ── PREFERENCES ─────────────────────────────────────────────
              _PreferencesGroup(isUS: isUS, ref: ref),
              const SizedBox(height: 20),

              // ── FOLLOW US / SUPPORT / ABOUT ─────────────────────────
              const _FollowUsGroup(),
              const SizedBox(height: 20),
              const _SupportGroup(),
              const SizedBox(height: 20),
              const _AboutGroup(),
              const SizedBox(height: 20),

              // ── Version ───────────────────────────────────────────────
              const Center(child: _VersionLabel()),
              const SizedBox(height: 24),
            ],
          ),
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

  // ── Sign out ─────────────────────────────────────────────────────────────
  Future<void> _handleSignOut() async {
    final confirmed = await _confirmDialog(
      title: 'Sign out?',
      content: 'You will be signed out of your account.',
      confirmLabel: 'Sign out',
      isDestructive: false,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isSigningOut = true);
    try {
      await ref.read(authServiceProvider).signOut();
    } finally {
      if (mounted) setState(() => _isSigningOut = false);
    }
  }

  Future<String?> _showPasswordReauthDialog() async {
    final ctrl = TextEditingController();
    bool obscure = true;

    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: AppColors.surfaceWhite,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppConstants.cardRadius),
            ),
            title: Text('Confirm Password', style: AppTypography.titleMedium),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Please enter your password to verify account deletion.',
                  style: AppTypography.bodyMedium,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: ctrl,
                  obscureText: obscure,
                  autofocus: true,
                  style: AppTypography.bodyMedium,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: AppColors.textMuted,
                      ),
                      onPressed: () => setDialogState(() => obscure = !obscure),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(null),
                child: Text('Cancel',
                    style: AppTypography.labelLarge
                        .copyWith(color: AppColors.textSecondary)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  final pwd = ctrl.text.trim();
                  if (pwd.isNotEmpty) {
                    Navigator.of(ctx).pop(pwd);
                  }
                },
                child: const Text('Verify & Delete'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ── Delete account ───────────────────────────────────────────────────────
  Future<void> _confirmDeleteAccount() async {
    final confirmed = await _confirmDialog(
      title: 'Delete account?',
      content: 'All your data will be permanently deleted.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isDeletingAccount = true);
    try {
      await ref.read(authServiceProvider).deleteAccount();
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'requires-recent-login' &&
          widget.user.providerData.any((p) => p.providerId == 'password')) {
        final pwd = await _showPasswordReauthDialog();
        if (pwd != null && mounted) {
          try {
            await ref.read(authServiceProvider).reauthenticateWithEmail(pwd);
            await ref.read(authServiceProvider).deleteAccount();
            return;
          } on AuthException catch (reAuthErr) {
            if (mounted) _showError(reAuthErr.message);
            return;
          }
        }
      }
      _showError(e.message);
    } finally {
      if (mounted) setState(() => _isDeletingAccount = false);
    }
  }

  Future<bool?> _confirmDialog({
    required String title,
    required String content,
    required String confirmLabel,
    required bool isDestructive,
  }) =>
      showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surfaceWhite,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: Text(title, style: AppTypography.titleMedium),
          content: Text(content, style: AppTypography.bodyMedium),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Cancel',
                  style: AppTypography.labelLarge
                      .copyWith(color: AppColors.textSecondary)),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                confirmLabel,
                style: AppTypography.labelLarge.copyWith(
                  color: isDestructive ? Colors.red : AppColors.sagePrimary,
                ),
              ),
            ),
          ],
        ),
      );

  void _showError(String msg) {
    showAppSnackBar(context, msg, type: AppSnackBarType.error);
  }

  void _openEditProfileSheet(UserProfile? profile) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _EditProfileSheet(user: widget.user, profile: profile),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final isAdmin = ref.watch(isAdminProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final profile = profileAsync.valueOrNull;

    final favCount = ref.watch(favoriteRecipeIdsProvider).length;
    final cookbooks = ref.watch(cookbooksProvider);
    final cookbookCount = cookbooks.where((c) => !c.isDefault).length;
    final notesMap = ref.watch(recipeNotesProvider);
    final notesCount = notesMap.values.where((v) => v.trim().isNotEmpty).length;
    final isUS = ref.watch(defaultUnitsProvider);

    final displayName = profile?.displayName?.isNotEmpty == true
        ? profile!.displayName!
        : user.displayName ?? 'Home Cook';

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppConstants.screenPadding,
            8,
            AppConstants.screenPadding,
            getBottomNavContentPadding(context),
          ),
          child: ResponsiveContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Account card ──────────────────────────────────────────
              _AccountCard(
                user: user,
                profile: profile,
                displayName: displayName,
                onEditProfile: () => _openEditProfileSheet(profile),
              ),
              const SizedBox(height: 24),

              // ── MY ACTIVITY ───────────────────────────────────────────
              _ActivityGroup(
                favCount: favCount,
                cookbookCount: cookbookCount,
                notesCount: notesCount,
              ),
              const SizedBox(height: 20),

              // ── PREFERENCES ───────────────────────────────────────────
              _PreferencesGroup(isUS: isUS, ref: ref),
              const SizedBox(height: 20),

              // ── FOLLOW US / SUPPORT / ABOUT ───────────────────────────
              const _FollowUsGroup(),
              const SizedBox(height: 20),
              const _SupportGroup(),
              const SizedBox(height: 20),
              const _AboutGroup(),
              const SizedBox(height: 20),

              // ── ACCOUNT ───────────────────────────────────────────────
              SettingsGroup(
                title: 'Account',
                children: [
                  SettingsRow(
                    icon: Icons.logout_rounded,
                    iconColor: AppColors.sagePrimary,
                    title: _isSigningOut ? 'Signing out…' : 'Sign out',
                    isFirst: true,
                    onTap: (_isSigningOut || _isDeletingAccount)
                        ? null
                        : _handleSignOut,
                  ),
                  SettingsRow(
                    icon: Icons.delete_outline_rounded,
                    iconColor: Colors.red.shade400,
                    title: _isDeletingAccount ? 'Deleting…' : 'Delete account',
                    titleColor: Colors.red.shade600,
                    isLast: true,
                    onTap: (_isSigningOut || _isDeletingAccount)
                        ? null
                        : _confirmDeleteAccount,
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── ADMIN ─────────────────────────────────────────────────
              if (isAdmin) ...[
                SettingsGroup(
                  title: 'Admin',
                  children: [
                    SettingsRow(
                      icon: Icons.add_circle_outline_rounded,
                      iconColor: AppColors.sagePrimary,
                      title: 'Add new recipe',
                      isFirst: true,
                      onTap: () {
                        if (!isDeviceOnline(ref)) {
                          showAppSnackBar(context, 'Connect to the internet to do this', type: AppSnackBarType.info);
                          return;
                        }
                        context.push('/admin/add-recipe');
                      },
                    ),
                    SettingsRow(
                      icon: Icons.edit_note_rounded,
                      iconColor: AppColors.sagePrimary,
                      title: 'Manage categories',
                      onTap: () {
                        if (!isDeviceOnline(ref)) {
                          showAppSnackBar(context, 'Connect to the internet to do this', type: AppSnackBarType.info);
                          return;
                        }
                        context.push('/admin/categories');
                      },
                    ),
                    SettingsRow(
                      icon: Icons.cleaning_services_rounded,
                      iconColor: AppColors.sagePrimary,
                      title: 'Clear image cache',
                      isLast: true,
                      onTap: () async {
                        try {
                          PaintingBinding.instance.imageCache.clear();
                          PaintingBinding.instance.imageCache.clearLiveImages();
                          if (context.mounted) {
                            showAppSnackBar(
                              context,
                              'Image cache cleared ✓',
                              type: AppSnackBarType.info,
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            showAppSnackBar(
                              context,
                              'Failed to clear cache: $e',
                              type: AppSnackBarType.error,
                            );
                          }
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],

              // ── Version ───────────────────────────────────────────────
              const Center(child: _VersionLabel()),
            ],
          ),
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// SHARED SECTION WIDGETS
// ===========================================================================

// ── Account card (signed-in) ─────────────────────────────────────────────

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.user,
    required this.profile,
    required this.displayName,
    required this.onEditProfile,
  });

  final User user;
  final UserProfile? profile;
  final String displayName;
  final VoidCallback onEditProfile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkForestGreen.withAlpha(12),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          UserAvatar(
            avatarId: profile?.avatarId,
            photoUrl: user.photoURL,
            name: displayName,
            size: 68,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  user.email ?? '',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: onEditProfile,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.sagePrimary,
                    side: const BorderSide(color: AppColors.sagePrimary, width: 1.5),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'Edit profile',
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.sagePrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── MY ACTIVITY group ─────────────────────────────────────────────────────

class _ActivityGroup extends StatelessWidget {
  const _ActivityGroup({
    required this.favCount,
    required this.cookbookCount,
    required this.notesCount,
  });

  final int favCount;
  final int cookbookCount;
  final int notesCount;

  @override
  Widget build(BuildContext context) {
    return SettingsGroup(
      title: 'My Activity',
      children: [
        SettingsRow(
          icon: Icons.bookmark_rounded,
          iconColor: AppColors.sagePrimary,
          title: 'Saved recipes',
          trailing: favCount > 0 ? '$favCount' : null,
          isFirst: true,
          onTap: () => context.go('/saved'),
        ),
        SettingsRow(
          icon: Icons.collections_bookmark_rounded,
          iconColor: const Color(0xFF8B7355),
          title: 'My cookbooks',
          trailing: cookbookCount > 0 ? '$cookbookCount' : null,
          onTap: () => context.go('/saved'),
        ),
        SettingsRow(
          icon: Icons.sticky_note_2_outlined,
          iconColor: const Color(0xFFE08C4A),
          title: 'My notes',
          trailing: notesCount > 0 ? '$notesCount' : null,
          isLast: true,
          onTap: () => context.push('/my-notes'),
        ),
      ],
    );
  }
}

// ── PREFERENCES group ────────────────────────────────────────────────────

class _PreferencesGroup extends StatelessWidget {
  const _PreferencesGroup({required this.isUS, required this.ref});
  final bool isUS;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    return SettingsGroup(
      title: 'Preferences',
      children: [
        SettingsRow(
          icon: Icons.straighten_rounded,
          iconColor: AppColors.sagePrimary,
          title: 'Default units',
          isFirst: true,
          isLast: true,
          showChevron: false,
          trailingWidget: _UnitsToggle(isUS: isUS, ref: ref),
        ),
      ],
    );
  }
}

class _UnitsToggle extends StatelessWidget {
  const _UnitsToggle({required this.isUS, required this.ref});
  final bool isUS;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => ref.read(defaultUnitsProvider.notifier).toggle(),
      child: Container(
        height: 32,
        decoration: BoxDecoration(
          color: AppColors.lightGreenChip,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ToggleChip(label: 'Metric', selected: !isUS),
            _ToggleChip(label: 'US', selected: isUS),
          ],
        ),
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({required this.label, required this.selected});
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? AppColors.sagePrimary : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: AppTypography.labelSmall.copyWith(
          color: selected ? Colors.white : AppColors.textSecondary,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

// ── Version label ────────────────────────────────────────────────────────

class _VersionLabel extends StatelessWidget {
  const _VersionLabel();

  @override
  Widget build(BuildContext context) {
    return Text(
      'Snap Recipe v1.0.0',
      style: AppTypography.bodySmall.copyWith(
        color: AppColors.textMuted,
        fontSize: 11,
      ),
    );
  }
}

// ===========================================================================
// LINK HELPER
// ===========================================================================

class _LinkHelper {
  _LinkHelper._();

  /// Opens [url] externally. If empty or fails, shows a SnackBar.
  static Future<void> openUrl(BuildContext context, String url) async {
    if (url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null) {
      _snack(context, 'Could not open the link.');
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) _snack(context, 'Could not open the link.');
  }

  /// Opens a mailto link.
  static Future<void> openEmail(
    BuildContext context, {
    required String to,
    required String subject,
    required String body,
  }) async {
    if (to.isEmpty) return;
    final uri = Uri(
      scheme: 'mailto',
      path: to,
      queryParameters: {'subject': subject, 'body': body},
    );
    final ok = await launchUrl(uri);
    if (!ok && context.mounted) _snack(context, 'Could not open the link.');
  }

  static void _snack(BuildContext context, String msg) {
    showAppSnackBar(context, msg, type: AppSnackBarType.info);
  }
}

// ===========================================================================
// FOLLOW US GROUP
// ===========================================================================

class _FollowUsGroup extends StatelessWidget {
  const _FollowUsGroup();

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];

    void addRow({
      required String url,
      required IconData icon,
      required Color color,
      required String title,
    }) {
      if (url.isNotEmpty) {
        rows.add(SettingsRow(
          icon: icon,
          iconColor: color,
          title: title,
          isFirst: rows.isEmpty,
          onTap: () => _LinkHelper.openUrl(context, url),
        ));
      }
    }

    addRow(
      url: AppLinks.facebookPageUrl,
      icon: Icons.facebook_rounded,
      color: const Color(0xFF1877F2),
      title: 'Facebook',
    );
    addRow(
      url: AppLinks.youtubeChannelUrl,
      icon: Icons.play_circle_fill_rounded,
      color: const Color(0xFFFF0000),
      title: 'YouTube',
    );
    addRow(
      url: AppLinks.instagramUrl,
      icon: Icons.camera_alt_rounded,
      color: const Color(0xFFE1306C),
      title: 'Instagram',
    );
    addRow(
      url: AppLinks.tiktokUrl,
      icon: Icons.music_note_rounded,
      color: const Color(0xFF010101),
      title: 'TikTok',
    );

    // Mark the last row
    if (rows.isNotEmpty && rows.last is SettingsRow) {
      final last = rows.last as SettingsRow;
      rows[rows.length - 1] = SettingsRow(
        icon: last.icon,
        iconColor: last.iconColor,
        title: last.title,
        subtitle: last.subtitle,
        trailing: last.trailing,
        trailingWidget: last.trailingWidget,
        titleColor: last.titleColor,
        onTap: last.onTap,
        isFirst: last.isFirst,
        isLast: true,
        showChevron: last.showChevron,
      );
    }

    if (rows.isEmpty) return const SizedBox.shrink();

    return SettingsGroup(title: 'Follow Us', children: rows);
  }
}

// ===========================================================================
// SUPPORT GROUP
// ===========================================================================

class _SupportGroup extends StatelessWidget {
  const _SupportGroup();

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];

    if (AppLinks.supportEmail.isNotEmpty) {
      rows.add(SettingsRow(
        icon: Icons.mail_outline_rounded,
        iconColor: AppColors.sagePrimary,
        title: 'Send feedback',
        isFirst: true,
        onTap: () => _LinkHelper.openEmail(
          context,
          to: AppLinks.supportEmail,
          subject: 'Snap Recipe feedback',
          body: 'App version: 1.0.0\n\n',
        ),
      ));
    }

    if (AppLinks.privacyPolicyUrl.isNotEmpty) {
      rows.add(SettingsRow(
        icon: Icons.privacy_tip_outlined,
        iconColor: const Color(0xFF6B7FD6),
        title: 'Privacy Policy',
        isFirst: rows.isEmpty,
        onTap: () => _LinkHelper.openUrl(context, AppLinks.privacyPolicyUrl),
      ));
    }

    if (AppLinks.termsUrl.isNotEmpty) {
      rows.add(SettingsRow(
        icon: Icons.description_outlined,
        iconColor: const Color(0xFF8B9EB7),
        title: 'Terms of use',
        isFirst: rows.isEmpty,
        onTap: () => _LinkHelper.openUrl(context, AppLinks.termsUrl),
      ));
    }

    // Mark last row
    if (rows.isNotEmpty && rows.last is SettingsRow) {
      final last = rows.last as SettingsRow;
      rows[rows.length - 1] = SettingsRow(
        icon: last.icon,
        iconColor: last.iconColor,
        title: last.title,
        subtitle: last.subtitle,
        trailing: last.trailing,
        trailingWidget: last.trailingWidget,
        titleColor: last.titleColor,
        onTap: last.onTap,
        isFirst: last.isFirst,
        isLast: true,
        showChevron: last.showChevron,
      );
    }

    if (rows.isEmpty) return const SizedBox.shrink();

    return SettingsGroup(title: 'Support', children: rows);
  }
}

// ===========================================================================
// ABOUT GROUP
// ===========================================================================

class _AboutGroup extends StatelessWidget {
  const _AboutGroup();

  void _showAboutSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: AppColors.creamBackground,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderLight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 28),
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.lightGreenChip,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Center(
                child: Text('🍽️', style: TextStyle(fontSize: 36)),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Snap Recipe',
              style: AppTypography.titleLarge.copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 22,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Quick and easy recipes with ASMR videos',
              style: AppTypography.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              'Version 1.0.0',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Made with ❤️ for food lovers',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textMuted,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _shareApp(BuildContext context) {
    final link = AppLinks.appShareUrl.isNotEmpty
        ? AppLinks.appShareUrl
        : AppLinks.facebookPageUrl;
    final text = link.isNotEmpty
        ? 'Check out Snap Recipe - quick and easy recipes with ASMR videos\n$link'
        : 'Check out Snap Recipe - quick and easy recipes with ASMR videos';
    Share.share(text);
  }

  @override
  Widget build(BuildContext context) {
    return SettingsGroup(
      title: 'About',
      children: [
        SettingsRow(
          icon: Icons.info_outline_rounded,
          iconColor: AppColors.sagePrimary,
          title: 'About Snap Recipe',
          isFirst: true,
          onTap: () => _showAboutSheet(context),
        ),
        SettingsRow(
          icon: Icons.share_rounded,
          iconColor: const Color(0xFF5B9BD6),
          title: 'Share the app',
          isLast: true,
          onTap: () => _shareApp(context),
        ),
      ],
    );
  }
}

// ===========================================================================
// SIGNED-OUT WIDGETS
// ===========================================================================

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
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodyMedium,
          ),
        ),
      ],
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.isLoading, required this.onTap});
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                    strokeWidth: 2, color: AppColors.sagePrimary),
              )
            else ...[
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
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
              Flexible(
                child: Text(
                  'Continue with Google',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLarge,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SageButton extends StatelessWidget {
  const _SageButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: onTap == null ? AppColors.sageLight : AppColors.sagePrimary,
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.labelLarge.copyWith(color: AppColors.surfaceWhite),
        ),
      ),
    );
  }
}

// ===========================================================================
// EDIT PROFILE SHEET  (preserved from P1a)
// ===========================================================================

class _EditProfileSheet extends ConsumerStatefulWidget {
  const _EditProfileSheet({required this.user, required this.profile});
  final User user;
  final UserProfile? profile;

  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  late final TextEditingController _nameCtrl;
  String? _selectedAvatarId;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _nameCtrl = TextEditingController(
      text: p?.displayName?.isNotEmpty == true
          ? p!.displayName!
          : widget.user.displayName ?? '',
    );
    _selectedAvatarId = p?.avatarId;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Name is required.');
      return;
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final repo = ref.read(userProfileRepositoryProvider);
      await repo.updateProfile(
        uid: widget.user.uid,
        displayName: name,
        avatarId: _selectedAvatarId,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to save: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.creamBackground,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            const SizedBox(height: 16),
            Text('Edit profile', style: AppTypography.titleMedium),
            const SizedBox(height: 20),

            // Name field
            TextField(
              controller: _nameCtrl,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: 'Display name',
                errorText: _error,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                      color: AppColors.sagePrimary, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Avatar grid
            Text('Choose an avatar', style: AppTypography.labelLarge),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: FoodAvatars.all.length,
              itemBuilder: (_, i) {
                final avatar = FoodAvatars.all[i];
                final selected = _selectedAvatarId == avatar.id;
                return GestureDetector(
                  onTap: () => setState(() => _selectedAvatarId = avatar.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      color: avatar.backgroundColor,
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(
                              color: AppColors.sagePrimary, width: 3)
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(avatar.emoji,
                        style: const TextStyle(fontSize: 28)),
                  ),
                );
              },
            ),

            const SizedBox(height: 10),
            // "Use Google photo" clears avatarId
            if (widget.user.photoURL != null)
              TextButton(
                onPressed: () => setState(() => _selectedAvatarId = null),
                child: Text(
                  'Use Google photo',
                  style: AppTypography.labelMedium
                      .copyWith(color: AppColors.sagePrimary),
                ),
              ),

            const SizedBox(height: 10),

            // Save button
            ElevatedButton(
              onPressed: _isSaving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.sagePrimary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
          ),
        ),
      ),
    );
  }
}
