import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/recipes_provider.dart';
import '../../models/recipe.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'app_network_image.dart';
import 'new_badge.dart';

/// Card for vertical 9:16 ASMR video preview with play button and bottom gradient.
class VideoCard extends ConsumerWidget {
  final Recipe recipe;
  final VoidCallback onTap;
  final double width;
  final double height;

  const VideoCard({
    super.key,
    required this.recipe,
    required this.onTap,
    this.width = 140,
    this.height = 248,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isNew = ref.watch(isNewRecipeProvider(recipe));

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkForestGreen.withAlpha(20),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Thumbnail image
                AppNetworkImage(
                  imageUrl: recipe.displayImage,
                  fit: BoxFit.cover,
                ),

                // Center Play Icon with translucent circular glass
                Center(
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.black.withAlpha(90),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withAlpha(180),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),

                // NEW Badge (top-left 10 px inset)
                if (isNew)
                  const Positioned(
                    top: 10,
                    left: 10,
                    child: NewBadge(),
                  ),

                // Bottom gradient with recipe name
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 24, 10, 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withAlpha(180),
                          Colors.black.withAlpha(230),
                        ],
                      ),
                    ),
                    child: Text(
                      recipe.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
