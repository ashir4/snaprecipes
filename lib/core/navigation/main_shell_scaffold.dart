import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/grocery_repository.dart';
import '../../features/reels/reels_feed_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/app_bottom_nav.dart';

/// Branch index of the center Reels tab inside [MainShellScaffold].
const int kReelsTabIndex = 2;

/// Tracks the active bottom-nav branch index so indexed-stack tabs (like Reels)
/// can immediately pause/resume playback when switching tabs.
final activeTabIndexProvider = StateProvider<int>((ref) => 0);

/// Shell scaffold providing persistent custom floating bottom navigation for the 5 core tabs.
class MainShellScaffold extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const MainShellScaffold({
    super.key,
    required this.navigationShell,
  });

  void _onTap(WidgetRef ref, int index) {
    if (index == kReelsTabIndex && navigationShell.currentIndex == kReelsTabIndex) {
      // Re-tapping the Reels icon while already on Reels triggers a fresh shuffle.
      ref.read(reelsRefreshTriggerProvider.notifier).state++;
      return;
    }
    ref.read(activeTabIndexProvider.notifier).state = index;
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = navigationShell.currentIndex;
    final isReels = currentIndex == kReelsTabIndex;

    // Keep provider synced when navigated programmatically (e.g. context.go('/saved')).
    if (ref.read(activeTabIndexProvider) != currentIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (ref.read(activeTabIndexProvider) != currentIndex) {
          ref.read(activeTabIndexProvider.notifier).state = currentIndex;
        }
      });
    }

    final uncheckedCount = ref.watch(uncheckedCountProvider);

    final navItems = [
      const AppNavItemData(
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: 'Home',
      ),
      AppNavItemData(
        icon: Icons.shopping_basket_outlined,
        activeIcon: Icons.shopping_basket_rounded,
        label: 'Grocery',
        badgeCount: uncheckedCount,
      ),
      const AppNavItemData(
        icon: Icons.smart_display_outlined,
        activeIcon: Icons.smart_display_rounded,
        label: 'Reels',
      ),
      const AppNavItemData(
        icon: Icons.bookmark_outline_rounded,
        activeIcon: Icons.bookmark_rounded,
        label: 'Saved',
      ),
      const AppNavItemData(
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        label: 'Profile',
      ),
    ];

    return Scaffold(
      backgroundColor: isReels ? Colors.black : AppColors.creamBackground,
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: AppBottomNav(
        currentIndex: currentIndex,
        items: navItems,
        isDark: isReels,
        onTap: (index) => _onTap(ref, index),
      ),
    );
  }
}
