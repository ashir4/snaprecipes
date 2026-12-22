import 'package:flutter/material.dart';

/// Width breakpoint where grids switch from 2 columns to 3 columns.
const double kTabletBreakpoint = 600.0;

/// Maximum reading/content width on tablets and wide screens.
const double kMaxContentWidth = 700.0;

/// Maximum system font scale factor supported across the app.
const double kMaxTextScaleFactor = 1.3;

/// Returns 2 columns below [kTabletBreakpoint] and 3 columns at or above it.
int gridColumnsForWidth(double width) => width >= kTabletBreakpoint ? 3 : 2;

/// Computes a content-aware card height (`mainAxisExtent`) for recipe grids
/// so the image keeps a pleasing proportion and the text footer grows with
/// system text scale without ever clipping or overflowing.
double recipeGridMainAxisExtent(
  BuildContext context, {
  required int columns,
  required double contentWidth,
  double horizontalPadding = 20.0,
  double crossAxisSpacing = 14.0,
}) {
  final textScale =
      MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, kMaxTextScaleFactor);
  final available =
      (contentWidth - horizontalPadding * 2 - crossAxisSpacing * (columns - 1))
          .clamp(120.0, double.infinity);
  final cardWidth = available / columns;
  final imageHeight = (cardWidth * 0.92).clamp(110.0, 210.0);
  // Title (13px) + gap (6) + chip/time row (~22) + vertical padding (20) + safety buffer
  final footerHeight = 68.0 * textScale;
  return imageHeight + footerHeight;
}

/// Computes a content-aware card height (`mainAxisExtent`) for cookbook grids.
double cookbookGridMainAxisExtent(
  BuildContext context, {
  required int columns,
  required double contentWidth,
  double horizontalPadding = 20.0,
  double crossAxisSpacing = 14.0,
}) {
  final textScale =
      MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, kMaxTextScaleFactor);
  final available =
      (contentWidth - horizontalPadding * 2 - crossAxisSpacing * (columns - 1))
          .clamp(120.0, double.infinity);
  final cardWidth = available / columns;
  final collageHeight = (cardWidth * 0.82).clamp(100.0, 190.0);
  final footerHeight = 68.0 * textScale;
  return collageHeight + footerHeight;
}

/// Computes a content-aware card height (`mainAxisExtent`) for category grids.
double categoryGridMainAxisExtent(
  BuildContext context, {
  required int columns,
  required double contentWidth,
  double horizontalPadding = 16.0,
  double crossAxisSpacing = 14.0,
}) {
  final textScale =
      MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, kMaxTextScaleFactor);
  final available =
      (contentWidth - horizontalPadding * 2 - crossAxisSpacing * (columns - 1))
          .clamp(120.0, double.infinity);
  final cardWidth = available / columns;
  return (cardWidth * 0.82).clamp(110.0, 180.0) + (textScale - 1.0) * 28.0;
}

/// Centers content on wide screens and constrains reading width to [maxWidth].
class ResponsiveContent extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ResponsiveContent({
    super.key,
    required this.child,
    this.maxWidth = kMaxContentWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

