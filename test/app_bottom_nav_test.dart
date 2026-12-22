import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snap_recipe/core/theme/app_colors.dart';
import 'package:snap_recipe/core/theme/app_theme.dart';
import 'package:snap_recipe/core/widgets/app_bottom_nav.dart';

const _items = [
  AppNavItemData(
    icon: Icons.home_outlined,
    activeIcon: Icons.home_rounded,
    label: 'Home',
  ),
  AppNavItemData(
    icon: Icons.shopping_basket_outlined,
    activeIcon: Icons.shopping_basket_rounded,
    label: 'Grocery',
    badgeCount: 3,
  ),
  AppNavItemData(
    icon: Icons.smart_display_outlined,
    activeIcon: Icons.smart_display_rounded,
    label: 'Reels',
  ),
  AppNavItemData(
    icon: Icons.bookmark_outline_rounded,
    activeIcon: Icons.bookmark_rounded,
    label: 'Saved',
  ),
  AppNavItemData(
    icon: Icons.person_outline_rounded,
    activeIcon: Icons.person_rounded,
    label: 'Profile',
  ),
];

void main() {
  testWidgets(
    'only active tab has sage green pill, all 5 tabs share equal size & baseline',
    (tester) async {
      int currentIndex = 0;

      Widget buildApp() => MaterialApp(
            theme: AppTheme.lightTheme,
            home: StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: const SizedBox.shrink(),
                  bottomNavigationBar: AppBottomNav(
                    currentIndex: currentIndex,
                    items: _items,
                    isDark: currentIndex == 2,
                    onTap: (index) => setState(() => currentIndex = index),
                  ),
                );
              },
            ),
          );

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      Rect? lightBarRect;
      Rect? darkBarRect;

      for (int i = 0; i < _items.length; i++) {
        await tester.tap(find.text(_items[i].label));
        await tester.pumpAndSettle();

        // Exactly ONE sage-green pill decoration exists on every tab.
        final sageBoxes = tester
            .widgetList<DecoratedBox>(find.byType(DecoratedBox))
            .where((box) {
              final d = box.decoration;
              return d is BoxDecoration && d.color == AppColors.sagePrimary;
            })
            .toList();
        expect(sageBoxes.length, 1,
            reason: 'Tab ${_items[i].label} should show exactly 1 green pill');

        // Confirm bar geometry is identical in light and dark modes.
        final barRect = tester.getRect(find.byType(AnimatedContainer).first);
        if (i == 0) lightBarRect = barRect;
        if (i == 2) darkBarRect = barRect;

        // Every tab icon is 24 px.
        final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
        expect(icons.length, 5);
        for (final icon in icons) {
          expect(icon.size, 24);
        }

        // All 5 labels share the exact same vertical center (same baseline).
        final labelYs = _items
            .map((item) => tester.getCenter(find.text(item.label)).dy)
            .toList();
        for (final y in labelYs) {
          expect((y - labelYs.first).abs(), lessThan(0.5),
              reason: 'All labels must share the same baseline on tab $i');
        }
      }

      expect(darkBarRect, lightBarRect);
    },
  );
}

