import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

enum AppSnackBarType {
  info,
  success,
  error,
}

Timer? _activeSnackBarTimer;

/// Displays a themed, auto-dismissing SnackBar that never stacks or stays on screen indefinitely.
void showAppSnackBar(
  BuildContext context,
  String message, {
  AppSnackBarType type = AppSnackBarType.info,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 2),
}) {
  final messenger = ScaffoldMessenger.of(context);

  // Clear/hide any active snackbars immediately so they never queue or stack
  _activeSnackBarTimer?.cancel();
  messenger.hideCurrentSnackBar();

  final IconData iconData;
  final Color bgColor;
  final Color textColor = Colors.white;
  final Color actionColor;

  switch (type) {
    case AppSnackBarType.success:
      iconData = Icons.check_circle_outline_rounded;
      bgColor = AppColors.darkForestGreen;
      actionColor = AppColors.sageLight;
      break;
    case AppSnackBarType.error:
      iconData = Icons.error_outline_rounded;
      bgColor = const Color(0xFFBA1A1A);
      actionColor = Colors.white;
      break;
    case AppSnackBarType.info:
      iconData = Icons.info_outline_rounded;
      bgColor = AppColors.darkForestGreen;
      actionColor = AppColors.sageLight;
      break;
  }

  // Scaffold already positions floating SnackBars above the bottomNavigationBar
  // (on tab screens), keyboard, or system bottom inset (on pushed screens).
  // Do NOT add MediaQuery.padding.bottom here — inside MainShellScaffold
  // (extendBody: true) it equals the entire nav bar height and double-offsets
  // the SnackBar high up the screen.
  const snackBarMargin = EdgeInsets.fromLTRB(16, 0, 16, 12);

  final snackBar = SnackBar(
    duration: duration,
    behavior: SnackBarBehavior.floating,
    dismissDirection: DismissDirection.down,
    margin: snackBarMargin,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    backgroundColor: bgColor,
    content: Row(
      children: [
        Icon(iconData, color: textColor, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: AppTypography.bodyMedium.copyWith(
              color: textColor,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
    action: (actionLabel != null && onAction != null)
        ? SnackBarAction(
            label: actionLabel,
            textColor: actionColor,
            onPressed: () {
              _activeSnackBarTimer?.cancel();
              messenger.hideCurrentSnackBar();
              onAction();
            },
          )
        : null,
  );

  messenger.showSnackBar(snackBar);

  // Explicit timer safety: force dismissal after duration so SnackBarAction never keeps it open indefinitely
  _activeSnackBarTimer?.cancel();
  _activeSnackBarTimer = Timer(duration + const Duration(milliseconds: 100), () {
    try {
      messenger.hideCurrentSnackBar();
    } catch (_) {}
  });
}
