import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../models/recipe.dart';
import '../theme/app_colors.dart';

/// Reusable cached network image with a soft placeholder and graceful fallback.
///
/// Accepts an optional [imageUrl] (e.g. from `recipe.displayImage`).
/// If [imageUrl] is empty or null but [youtubeVideoId] is set, falls back to YouTube thumbnail.
/// If no image is available, displays a soft placeholder.
class AppNetworkImage extends StatelessWidget {
  final String? imageUrl;
  final String? youtubeVideoId;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const AppNetworkImage({
    super.key,
    required this.imageUrl,
    this.youtubeVideoId,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    String? url = imageUrl?.trim();
    if (url != null && url.isEmpty) url = null;

    if (url == null && youtubeVideoId != null && youtubeVideoId!.trim().isNotEmpty) {
      url = 'https://img.youtube.com/vi/${youtubeVideoId!.trim()}/hqdefault.jpg';
    }

    Widget image;

    if (url != null && url.isNotEmpty) {
      image = CachedNetworkImage(
        imageUrl: url,
        width: width,
        height: height,
        fit: fit,
        placeholder: (context, url) => _Placeholder(width: width, height: height),
        errorWidget: (context, url, error) =>
            _Placeholder(width: width, height: height),
      );
    } else {
      image = _Placeholder(width: width, height: height);
    }

    if (borderRadius != null) {
      image = ClipRRect(borderRadius: borderRadius!, child: image);
    }

    return image;
  }
}

class _Placeholder extends StatelessWidget {
  final double? width;
  final double? height;
  const _Placeholder({this.width, this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      color: AppColors.lightGreenChip.withAlpha(180),
      child: const Center(
        child: Icon(
          Icons.local_cafe_outlined,
          color: AppColors.sageDark,
          size: 28,
        ),
      ),
    );
  }
}

/// Shared widget for displaying a recipe's cover image across cards, collages,
/// and lists. Reuses [Recipe.displayImage] (copied thumbnailUrl → Bunny video
/// thumbnail → imageUrl → YouTube thumbnail) and shows the placeholder only
/// while loading, on error, or when the recipe has no image.
class RecipeImage extends StatelessWidget {
  final Recipe recipe;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const RecipeImage({
    super.key,
    required this.recipe,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return AppNetworkImage(
      imageUrl: recipe.displayImage,
      width: width,
      height: height,
      fit: fit,
      borderRadius: borderRadius,
    );
  }
}
