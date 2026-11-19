import 'package:flutter/material.dart';
import '../../models/cookbook.dart';
import '../../models/recipe.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'app_network_image.dart';

/// 2-column grid card displaying a cookbook with an image collage of up to 3 recipes.
class CookbookCard extends StatelessWidget {
  final Cookbook cookbook;
  final List<Recipe> recipes;
  final VoidCallback onTap;

  const CookbookCard({
    super.key,
    required this.cookbook,
    required this.recipes,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Collect images from the recipes inside this cookbook
    final images = recipes.map((r) => r.imageUrl).take(3).toList();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkForestGreen.withAlpha(12),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Image Collage Header
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  child: _buildCollage(images),
                ),
              ),

              // Title and Recipe Count
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (cookbook.isDefault) ...[
                          const Icon(
                            Icons.favorite_rounded,
                            size: 14,
                            color: AppColors.favoriteRed,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Expanded(
                          child: Text(
                            cookbook.name,
                            style: AppTypography.titleSmall.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${cookbook.recipeIds.length} recipe${cookbook.recipeIds.length == 1 ? '' : 's'}',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCollage(List<String> images) {
    if (images.isEmpty) {
      return Container(
        color: AppColors.lightGreenChip.withAlpha(120),
        child: Center(
          child: Icon(
            cookbook.isDefault ? Icons.favorite_rounded : Icons.auto_stories_rounded,
            size: 38,
            color: cookbook.isDefault ? AppColors.favoriteRed.withAlpha(180) : AppColors.sagePrimary,
          ),
        ),
      );
    }

    if (images.length == 1) {
      return AppNetworkImage(
        imageUrl: images[0],
        fit: BoxFit.cover,
      );
    }

    if (images.length == 2) {
      return Row(
        children: [
          Expanded(
            child: AppNetworkImage(
              imageUrl: images[0],
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: AppNetworkImage(
              imageUrl: images[1],
              fit: BoxFit.cover,
            ),
          ),
        ],
      );
    }

    // 3 images: One large on top, two small below
    return Column(
      children: [
        Expanded(
          flex: 6,
          child: SizedBox.expand(
            child: AppNetworkImage(
              imageUrl: images[0],
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Expanded(
          flex: 4,
          child: Row(
            children: [
              Expanded(
                child: SizedBox.expand(
                  child: AppNetworkImage(
                    imageUrl: images[1],
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Expanded(
                child: SizedBox.expand(
                  child: AppNetworkImage(
                    imageUrl: images[2],
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

