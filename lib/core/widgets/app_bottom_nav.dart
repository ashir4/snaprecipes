import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Total bottom inset required for scrollable tab content so nothing is obscured.
const double kFloatingBottomBarHeight = 68.0;
const double kFloatingBottomBarMargin = 16.0;
const double kBottomNavContentPadding = kFloatingBottomBarHeight + kFloatingBottomBarMargin + 24.0;

const Duration _kNavAnimDuration = Duration(milliseconds: 250);
const Curve _kNavAnimCurve = Curves.easeOutCubic;

/// Returns the exact bottom padding required for scrollable tab content so it sits nicely above the floating bar.
/// Calculated as: bar height (68) + bar bottom margin (16) + safe area bottom + 16 px padding.
double getBottomNavContentPadding(BuildContext context) {
  final safeBottom = MediaQuery.of(context).padding.bottom;
  return kFloatingBottomBarHeight + kFloatingBottomBarMargin + safeBottom + 16.0;
}

/// Custom FloatingActionButtonLocation that positions the FAB right-aligned directly above the floating bottom navigation bar.
class FloatingAboveBottomNavLocation extends FloatingActionButtonLocation {
  const FloatingAboveBottomNavLocation();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final double fabWidth = scaffoldGeometry.floatingActionButtonSize.width;
    final double fabHeight = scaffoldGeometry.floatingActionButtonSize.height;

    final double contentWidth = scaffoldGeometry.scaffoldSize.width;
    final double contentHeight = scaffoldGeometry.scaffoldSize.height;

    // Right margin 20 px
    final double x = contentWidth - fabWidth - 20.0;

    // Bottom offset = bottom bar height (68) + bar bottom margin (16) + safe area bottom + 28 px
    final double safeBottom = scaffoldGeometry.minViewPadding.bottom;
    final double bottomInset = kFloatingBottomBarHeight + kFloatingBottomBarMargin + safeBottom + 28.0;

    final double y = contentHeight - fabHeight - bottomInset;

    return Offset(x, y);
  }
}

class AppNavItemData {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badgeCount;

  const AppNavItemData({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
  });
}

/// Floating bottom navigation bar with one sliding sage-green pill indicator.
/// Uses the exact same layout, item widget, and pill for every tab in both light and dark modes.
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final List<AppNavItemData> items;
  final ValueChanged<int> onTap;
  final bool isDark;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onTap,
    this.isDark = false,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    final safeBottom = MediaQuery.of(context).padding.bottom;
    final clampedIndex = currentIndex.clamp(0, items.length - 1);

    final barBg = isDark ? const Color(0xFF141816) : AppColors.surfaceWhite;
    final barBorder = isDark ? Colors.white.withAlpha(28) : AppColors.borderLight;
    final barShadow = isDark
        ? Colors.black.withAlpha(110)
        : AppColors.darkForestGreen.withAlpha(18);
    // ~70% white in dark mode; muted grey-green in light mode.
    final inactiveColor = isDark
        ? Colors.white.withAlpha(179)
        : AppColors.darkForestGreen.withAlpha(140);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        kFloatingBottomBarMargin,
        0,
        kFloatingBottomBarMargin,
        kFloatingBottomBarMargin + safeBottom,
      ),
      child: AnimatedContainer(
        duration: _kNavAnimDuration,
        curve: _kNavAnimCurve,
        height: kFloatingBottomBarHeight,
        decoration: BoxDecoration(
          color: barBg,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: barBorder, width: 1),
          boxShadow: [
            BoxShadow(
              color: barShadow,
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          children: [
            // ── Single Sliding Sage Green Pill (active tab only) ──────────
            if (items.length > 1)
              AnimatedAlign(
                duration: _kNavAnimDuration,
                curve: _kNavAnimCurve,
                alignment: Alignment(
                  -1.0 + (clampedIndex / (items.length - 1)) * 2.0,
                  0.0,
                ),
                child: FractionallySizedBox(
                  widthFactor: 1 / items.length,
                  heightFactor: 1.0,
                  child: Padding(
                    padding: const EdgeInsets.all(5.0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.sagePrimary,
                        borderRadius: BorderRadius.circular(23),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.sagePrimary.withAlpha(60),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // ── Shared Tab Items Row (identical widget for all 5 tabs) ───
            Row(
              children: List.generate(items.length, (index) {
                return Expanded(
                  child: _AppNavTabItem(
                    item: items[index],
                    isSelected: clampedIndex == index,
                    isDark: isDark,
                    inactiveColor: inactiveColor,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onTap(index);
                    },
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppNavTabItem extends StatelessWidget {
  final AppNavItemData item;
  final bool isSelected;
  final bool isDark;
  final Color inactiveColor;
  final VoidCallback onTap;

  const _AppNavTabItem({
    required this.item,
    required this.isSelected,
    required this.isDark,
    required this.inactiveColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final targetColor = isSelected ? Colors.white : inactiveColor;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  TweenAnimationBuilder<Color?>(
                    tween: ColorTween(end: targetColor),
                    duration: _kNavAnimDuration,
                    curve: _kNavAnimCurve,
                    builder: (context, color, _) {
                      return Icon(
                        isSelected ? item.activeIcon : item.icon,
                        size: 24,
                        color: color,
                      );
                    },
                  ),
                  if (item.badgeCount > 0)
                    Positioned(
                      top: -4,
                      right: -10,
                      child: AnimatedContainer(
                        duration: _kNavAnimDuration,
                        curve: _kNavAnimCurve,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.red.shade600,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF141816)
                                : Colors.white,
                            width: 1.5,
                          ),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          item.badgeCount > 99
                              ? '99+'
                              : item.badgeCount.toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedDefaultTextStyle(
                  duration: _kNavAnimDuration,
                  curve: _kNavAnimCurve,
                  style: AppTypography.labelSmall.copyWith(
                    fontSize: 10,
                    height: 1.1,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: targetColor,
                  ),
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
