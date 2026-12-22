import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../models/category.dart';
import '../../models/recipe.dart';

/// Quietly precaches recipe and category display images in the background
/// for offline browsing using CachedNetworkImageProvider.
class ImagePrecacheService {
  static final Set<String> _cachedUrls = {};

  static Future<void> precacheRecipesAndCategories(
    BuildContext context, {
    required List<Recipe> recipes,
    required List<CategoryModel> categories,
    required Set<String> savedRecipeIds,
  }) async {
    final urlsToCache = <String>[];

    // 1. Saved recipes (highest priority)
    for (final recipe in recipes) {
      if (savedRecipeIds.contains(recipe.id)) {
        final img = recipe.displayImage;
        if (img != null && img.isNotEmpty && !_cachedUrls.contains(img)) {
          urlsToCache.add(img);
        }
      }
    }

    // 2. All other recipes displayImage
    for (final recipe in recipes) {
      final img = recipe.displayImage;
      if (img != null && img.isNotEmpty && !_cachedUrls.contains(img)) {
        urlsToCache.add(img);
      }
    }

    // 3. Category images
    for (final cat in categories) {
      final img = cat.imageUrl;
      if (img != null && img.isNotEmpty && !_cachedUrls.contains(img)) {
        urlsToCache.add(img);
      }
    }

    // Precache sequentially in low-priority background ticks
    for (final url in urlsToCache) {
      if (!context.mounted) break;
      _cachedUrls.add(url);
      try {
        precacheImage(CachedNetworkImageProvider(url), context).catchError((_) {});
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 100));
    }
  }
}
