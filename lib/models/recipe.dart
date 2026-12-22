import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/bunny_config.dart';
import 'ingredient.dart';
import 'nutrition.dart';

/// Difficulty level for recipes.
enum RecipeDifficulty {
  easy('Easy'),
  medium('Medium');

  final String label;
  const RecipeDifficulty(this.label);

  static RecipeDifficulty fromString(String value) {
    return RecipeDifficulty.values.firstWhere(
      (d) => d.name.toLowerCase() == value.toLowerCase(),
      orElse: () => RecipeDifficulty.easy,
    );
  }
}

/// Core model representing a recipe in Snap Recipe.
class Recipe {
  final String id;
  final String name;
  final String category;
  final int prepTimeMinutes;
  final RecipeDifficulty difficulty;
  final String imageUrl;
  final String? thumbnailUrl;
  final String videoUrl;
  final String? youtubeVideoId;
  final String? bunnyVideoId;
  final List<Ingredient> ingredients;
  final List<String> steps;
  final int servings;
  final Nutrition nutrition;
  final bool isFavorite;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? featuredDate;

  const Recipe({
    required this.id,
    required this.name,
    required this.category,
    required this.prepTimeMinutes,
    required this.difficulty,
    this.imageUrl = '',
    this.thumbnailUrl,
    required this.videoUrl,
    this.youtubeVideoId,
    this.bunnyVideoId,
    required this.ingredients,
    required this.steps,
    required this.servings,
    required this.nutrition,
    this.isFavorite = false,
    this.createdAt,
    this.updatedAt,
    this.featuredDate,
  });

  String get prepTimeFormatted => '$prepTimeMinutes min';

  /// Returns the best thumbnail image URL for this recipe.
  /// Order:
  /// a) [thumbnailUrl] if not empty (exact link copied from Bunny dashboard)
  /// b) else [bunnyThumbnailUrl(bunnyVideoId)] if [bunnyVideoId] exists
  /// c) else [imageUrl]
  /// d) else YouTube thumbnail if [youtubeVideoId] exists
  /// e) else null (soft placeholder)
  String? get displayImage {
    final thumb = thumbnailUrl?.trim();
    if (thumb != null && thumb.isNotEmpty) {
      return thumb;
    }
    final bunny = bunnyVideoId?.trim();
    if (bunny != null && bunny.isNotEmpty) {
      return bunnyThumbnailUrl(bunny);
    }
    final img = imageUrl.trim();
    if (img.isNotEmpty) {
      return img;
    }
    final yt = youtubeVideoId?.trim();
    if (yt != null && yt.isNotEmpty) {
      return 'https://img.youtube.com/vi/$yt/hqdefault.jpg';
    }
    return null;
  }

  Recipe copyWith({
    String? id,
    String? name,
    String? category,
    int? prepTimeMinutes,
    RecipeDifficulty? difficulty,
    String? imageUrl,
    String? thumbnailUrl,
    String? videoUrl,
    String? youtubeVideoId,
    String? bunnyVideoId,
    List<Ingredient>? ingredients,
    List<String>? steps,
    int? servings,
    Nutrition? nutrition,
    bool? isFavorite,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? featuredDate,
  }) {
    return Recipe(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      prepTimeMinutes: prepTimeMinutes ?? this.prepTimeMinutes,
      difficulty: difficulty ?? this.difficulty,
      imageUrl: imageUrl ?? this.imageUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      videoUrl: videoUrl ?? this.videoUrl,
      youtubeVideoId: youtubeVideoId ?? this.youtubeVideoId,
      bunnyVideoId: bunnyVideoId ?? this.bunnyVideoId,
      ingredients: ingredients ?? this.ingredients,
      steps: steps ?? this.steps,
      servings: servings ?? this.servings,
      nutrition: nutrition ?? this.nutrition,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      featuredDate: featuredDate ?? this.featuredDate,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'prepTimeMinutes': prepTimeMinutes,
      'difficulty': difficulty.name,
      'imageUrl': imageUrl,
      'thumbnailUrl': thumbnailUrl,
      'videoUrl': videoUrl,
      'youtubeVideoId': youtubeVideoId,
      'bunnyVideoId': bunnyVideoId,
      'ingredients': ingredients.map((x) => x.toMap()).toList(),
      'steps': steps,
      'servings': servings,
      'nutrition': nutrition.toMap(),
      'isFavorite': isFavorite,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      if (featuredDate != null && featuredDate!.trim().isNotEmpty)
        'featuredDate': featuredDate!.trim(),
    };
  }

  factory Recipe.fromMap(Map<String, dynamic> map) {
    final bunnyRaw = (map['bunnyVideoId'] as String?)?.trim();
    final ytRaw = (map['youtubeVideoId'] as String?)?.trim();

    DateTime? createdAt;
    final rawCreated = map['createdAt'];
    if (rawCreated is String) {
      createdAt = DateTime.tryParse(rawCreated);
    } else if (rawCreated is int) {
      createdAt = DateTime.fromMillisecondsSinceEpoch(rawCreated);
    }

    DateTime? updatedAt;
    final rawUpdated = map['updatedAt'];
    if (rawUpdated is String) {
      updatedAt = DateTime.tryParse(rawUpdated);
    } else if (rawUpdated is int) {
      updatedAt = DateTime.fromMillisecondsSinceEpoch(rawUpdated);
    }

    return Recipe(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      category: map['category'] as String? ?? 'smoothie',
      prepTimeMinutes: (map['prepTimeMinutes'] as num?)?.toInt() ?? 5,
      difficulty: RecipeDifficulty.fromString(map['difficulty'] as String? ?? 'easy'),
      imageUrl: map['imageUrl'] as String? ?? '',
      thumbnailUrl: map['thumbnailUrl'] as String?,
      videoUrl: map['videoUrl'] as String? ?? '',
      youtubeVideoId: (ytRaw != null && ytRaw.isNotEmpty) ? ytRaw : null,
      bunnyVideoId: (bunnyRaw != null && bunnyRaw.isNotEmpty) ? bunnyRaw : null,
      ingredients: (map['ingredients'] as List? ?? [])
          .map((item) => Ingredient.fromMap(item as Map<String, dynamic>))
          .toList(),
      steps: List<String>.from(map['steps'] as List? ?? []),
      servings: (map['servings'] as num?)?.toInt() ?? 1,
      nutrition: Nutrition.fromMap(map['nutrition'] as Map<String, dynamic>? ?? {}),
      isFavorite: map['isFavorite'] as bool? ?? false,
      createdAt: createdAt,
      updatedAt: updatedAt,
      featuredDate: (map['featuredDate'] as String?)?.trim(),
    );
  }

  factory Recipe.fromFirestore(Map data, String id) {
    final bunnyRaw = (data['bunnyVideoId'] as String?)?.trim();
    final ytRaw = (data['youtubeVideoId'] as String?)?.trim();

    DateTime? createdAt;
    final rawCreated = data['createdAt'];
    if (rawCreated is Timestamp) {
      createdAt = rawCreated.toDate();
    } else if (rawCreated is String) {
      createdAt = DateTime.tryParse(rawCreated);
    } else if (rawCreated is int) {
      createdAt = DateTime.fromMillisecondsSinceEpoch(rawCreated);
    }

    DateTime? updatedAt;
    final rawUpdated = data['updatedAt'];
    if (rawUpdated is Timestamp) {
      updatedAt = rawUpdated.toDate();
    } else if (rawUpdated is String) {
      updatedAt = DateTime.tryParse(rawUpdated);
    } else if (rawUpdated is int) {
      updatedAt = DateTime.fromMillisecondsSinceEpoch(rawUpdated);
    }

    return Recipe(
      id: id.isNotEmpty ? id : (data['id'] as String? ?? ''),
      name: data['name'] as String? ?? '',
      category: data['category'] as String? ?? 'smoothie',
      prepTimeMinutes: (data['prepTimeMinutes'] as num?)?.toInt() ?? 5,
      difficulty: RecipeDifficulty.fromString(data['difficulty'] as String? ?? 'easy'),
      imageUrl: data['imageUrl'] as String? ?? '',
      thumbnailUrl: data['thumbnailUrl'] as String?,
      videoUrl: data['videoUrl'] as String? ?? '',
      youtubeVideoId: (ytRaw != null && ytRaw.isNotEmpty) ? ytRaw : null,
      bunnyVideoId: (bunnyRaw != null && bunnyRaw.isNotEmpty) ? bunnyRaw : null,
      ingredients: (data['ingredients'] as List? ?? [])
          .map((item) => Ingredient.fromMap(Map<String, dynamic>.from(item as Map)))
          .toList(),
      steps: List<String>.from(data['steps'] as List? ?? []),
      servings: (data['servings'] as num?)?.toInt() ?? 1,
      nutrition: data['nutrition'] != null
          ? Nutrition.fromMap(Map<String, dynamic>.from(data['nutrition'] as Map))
          : Nutrition.fromMap(const {}),
      isFavorite: data['isFavorite'] as bool? ?? false,
      createdAt: createdAt,
      updatedAt: updatedAt,
      featuredDate: (data['featuredDate'] as String?)?.trim(),
    );
  }

  @override
  String toString() => 'Recipe(id: $id, name: $name, category: $category)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Recipe && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
