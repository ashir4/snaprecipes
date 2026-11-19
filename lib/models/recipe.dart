import 'ingredient.dart';
import 'nutrition.dart';

/// Major categorization groups in Snap Recipe.
enum CategoryGroup {
  drinks('Drinks'),
  food('Food');

  final String label;
  const CategoryGroup(this.label);
}

/// Category enum for all recipes across drinks and quick foods.
enum Category {
  smoothie('Smoothies', CategoryGroup.drinks),
  juice('Juices', CategoryGroup.drinks),
  milkshake('Milkshakes', CategoryGroup.drinks),
  lemonade('Lemonades', CategoryGroup.drinks),
  cake('Cakes', CategoryGroup.food),
  dessert('Desserts', CategoryGroup.food),
  snack('Snacks', CategoryGroup.food),
  breakfast('Breakfast', CategoryGroup.food),
  quickMeal('Quick Meals', CategoryGroup.food),
  healthy('Healthy', CategoryGroup.food);

  final String label;
  final CategoryGroup group;
  const Category(this.label, this.group);

  bool get isDrink => group == CategoryGroup.drinks;
  bool get isFood => group == CategoryGroup.food;

  static Category fromString(String value) {
    return Category.values.firstWhere(
      (cat) => cat.name.toLowerCase() == value.toLowerCase(),
      orElse: () => Category.smoothie,
    );
  }
}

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
  final Category category;
  final int prepTimeMinutes;
  final RecipeDifficulty difficulty;
  final String imageUrl;
  final String videoUrl;
  final String? youtubeVideoId;
  final List<String> tags;
  final List<Ingredient> ingredients;
  final List<String> equipment;
  final List<String> steps;
  final int servings;
  final Nutrition nutrition;
  final bool isFavorite;

  const Recipe({
    required this.id,
    required this.name,
    required this.category,
    required this.prepTimeMinutes,
    required this.difficulty,
    this.imageUrl = '',
    required this.videoUrl,
    this.youtubeVideoId,
    required this.tags,
    required this.ingredients,
    required this.equipment,
    required this.steps,
    required this.servings,
    required this.nutrition,
    this.isFavorite = false,
  });

  String get prepTimeFormatted => '$prepTimeMinutes min';

  Recipe copyWith({
    String? id,
    String? name,
    Category? category,
    int? prepTimeMinutes,
    RecipeDifficulty? difficulty,
    String? imageUrl,
    String? videoUrl,
    String? youtubeVideoId,
    List<String>? tags,
    List<Ingredient>? ingredients,
    List<String>? equipment,
    List<String>? steps,
    int? servings,
    Nutrition? nutrition,
    bool? isFavorite,
  }) {
    return Recipe(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      prepTimeMinutes: prepTimeMinutes ?? this.prepTimeMinutes,
      difficulty: difficulty ?? this.difficulty,
      imageUrl: imageUrl ?? this.imageUrl,
      videoUrl: videoUrl ?? this.videoUrl,
      youtubeVideoId: youtubeVideoId ?? this.youtubeVideoId,
      tags: tags ?? this.tags,
      ingredients: ingredients ?? this.ingredients,
      equipment: equipment ?? this.equipment,
      steps: steps ?? this.steps,
      servings: servings ?? this.servings,
      nutrition: nutrition ?? this.nutrition,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category.name,
      'prepTimeMinutes': prepTimeMinutes,
      'difficulty': difficulty.name,
      'imageUrl': imageUrl,
      'videoUrl': videoUrl,
      'youtubeVideoId': youtubeVideoId,
      'tags': tags,
      'ingredients': ingredients.map((x) => x.toMap()).toList(),
      'equipment': equipment,
      'steps': steps,
      'servings': servings,
      'nutrition': nutrition.toMap(),
      'isFavorite': isFavorite,
    };
  }

  factory Recipe.fromMap(Map<String, dynamic> map) {
    return Recipe(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      category: Category.fromString(map['category'] as String? ?? ''),
      prepTimeMinutes: (map['prepTimeMinutes'] as num?)?.toInt() ?? 5,
      difficulty: RecipeDifficulty.fromString(map['difficulty'] as String? ?? 'easy'),
      imageUrl: map['imageUrl'] as String? ?? '',
      videoUrl: map['videoUrl'] as String? ?? '',
      youtubeVideoId: map['youtubeVideoId'] as String?,
      tags: List<String>.from(map['tags'] as List? ?? []),
      ingredients: (map['ingredients'] as List? ?? [])
          .map((item) => Ingredient.fromMap(item as Map<String, dynamic>))
          .toList(),
      equipment: List<String>.from(map['equipment'] as List? ?? []),
      steps: List<String>.from(map['steps'] as List? ?? []),
      servings: (map['servings'] as num?)?.toInt() ?? 1,
      nutrition: Nutrition.fromMap(map['nutrition'] as Map<String, dynamic>? ?? {}),
      isFavorite: map['isFavorite'] as bool? ?? false,
    );
  }

  factory Recipe.fromFirestore(Map data, String id) {
    return Recipe(
      id: id.isNotEmpty ? id : (data['id'] as String? ?? ''),
      name: data['name'] as String? ?? '',
      category: Category.fromString(data['category'] as String? ?? ''),
      prepTimeMinutes: (data['prepTimeMinutes'] as num?)?.toInt() ?? 5,
      difficulty: RecipeDifficulty.fromString(data['difficulty'] as String? ?? 'easy'),
      imageUrl: data['imageUrl'] as String? ?? '',
      videoUrl: data['videoUrl'] as String? ?? '',
      youtubeVideoId: data['youtubeVideoId'] as String?,
      tags: List<String>.from(data['tags'] as List? ?? []),
      ingredients: (data['ingredients'] as List? ?? [])
          .map((item) => Ingredient.fromMap(Map<String, dynamic>.from(item as Map)))
          .toList(),
      equipment: List<String>.from(data['equipment'] as List? ?? []),
      steps: List<String>.from(data['steps'] as List? ?? []),
      servings: (data['servings'] as num?)?.toInt() ?? 1,
      nutrition: data['nutrition'] != null
          ? Nutrition.fromMap(Map<String, dynamic>.from(data['nutrition'] as Map))
          : Nutrition.fromMap(const {}),
      isFavorite: data['isFavorite'] as bool? ?? false,
    );
  }

  @override
  String toString() => 'Recipe(id: $id, name: $name, category: ${category.name})';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Recipe && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
