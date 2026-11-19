import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Returns the best available image URL for a recipe:
///   1. imageUrl if non-empty
///   2. YouTube HQ thumbnail if youtubeVideoId is non-empty
///   3. null (caller should show placeholder)
String? resolveRecipeImageUrl({
  required String imageUrl,
  required String? youtubeVideoId,
}) {
  if (imageUrl.isNotEmpty) return imageUrl;
  if (youtubeVideoId != null && youtubeVideoId.isNotEmpty) {
    return 'https://img.youtube.com/vi/$youtubeVideoId/hqdefault.jpg';
  }
  return null;
}

/// Reusable cached network image with a soft placeholder and graceful fallback.
///
/// Pass [imageUrl] and optionally [youtubeVideoId]. If [imageUrl] is empty but
/// [youtubeVideoId] is set, the YouTube HQ thumbnail is used automatically.
/// If neither is available a soft-green icon placeholder is shown.
class AppNetworkImage extends StatelessWidget {
  final String imageUrl;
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
    final url = resolveRecipeImageUrl(
      imageUrl: imageUrl,
      youtubeVideoId: youtubeVideoId,
    );

    Widget image;

    if (url != null) {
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
