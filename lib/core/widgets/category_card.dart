import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../models/category.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

const List<Color> categoryPastelColors = [
  Color(0xFFE8F5E9), // Soft Sage
  Color(0xFFFFF3E0), // Soft Peach
  Color(0xFFFFFDE7), // Soft Butter
  Color(0xFFF3E5F5), // Soft Lavender
  Color(0xFFE1F5FE), // Soft Sky Blue
  Color(0xFFFFEBEE), // Soft Rose
];

/// Card for displaying recipe categories in a grid with soft pastel background
/// or photo tile with gradient overlay and name.
class CategoryCard extends StatelessWidget {
  final CategoryModel category;
  final int index;
  final VoidCallback onTap;

  const CategoryCard({
    super.key,
    required this.category,
    this.index = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = categoryPastelColors[index % categoryPastelColors.length];
    final imageUrl = category.imageUrl?.trim();
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkForestGreen.withAlpha(10),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: hasImage
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => _buildFallbackContent(bgColor),
                        errorWidget: (context, url, error) => _buildFallbackContent(bgColor),
                      ),
                      // Dark-to-transparent gradient at bottom
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              Colors.black.withAlpha(180),
                              Colors.black.withAlpha(60),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.4, 0.8],
                          ),
                        ),
                      ),
                      // Category name in white bold at bottom-left
                      Positioned(
                        left: 12,
                        bottom: 12,
                        right: 12,
                        child: Text(
                          category.name,
                          style: AppTypography.titleSmall.copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                : _buildFallbackContent(bgColor),
          ),
        ),
      ),
    );
  }

  Widget _buildFallbackContent(Color bgColor) {
    return Container(
      color: bgColor,
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Center(
              child: Text(
                category.emoji,
                style: const TextStyle(fontSize: 38),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            category.name,
            textAlign: TextAlign.center,
            style: AppTypography.titleSmall.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
