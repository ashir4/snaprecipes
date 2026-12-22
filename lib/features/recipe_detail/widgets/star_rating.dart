import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// Renders [count] stars (filled, half, or empty) for a given [rating].
/// When [interactive] is true, tapping a star calls [onRatingChanged].
class StarRating extends StatelessWidget {
  final double rating;
  final int count;
  final double size;
  final bool interactive;
  final ValueChanged<int>? onRatingChanged;

  const StarRating({
    super.key,
    required this.rating,
    this.count = 5,
    this.size = 18,
    this.interactive = false,
    this.onRatingChanged,
  });

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(count, (i) {
          final filled = rating >= i + 1;
          final half = !filled && rating >= i + 0.5;
          final icon = filled
              ? Icons.star_rounded
              : half
                  ? Icons.star_half_rounded
                  : Icons.star_border_rounded;
          final color =
              (filled || half) ? AppColors.starGold : AppColors.textMuted;

          if (interactive) {
            return GestureDetector(
              onTap: () => onRatingChanged?.call(i + 1),
              child: Icon(icon, size: size, color: color),
            );
          }
          return Icon(icon, size: size, color: color);
        }),
      ),
    );
  }
}

