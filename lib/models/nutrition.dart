/// Nutritional information for a recipe serving.
class Nutrition {
  final int calories; // kcal
  final double protein; // grams
  final double carbs; // grams
  final double fat; // grams
  final double sugar; // grams
  final double fiber; // grams
  final double sodium; // mg

  const Nutrition({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.sugar,
    required this.fiber,
    required this.sodium,
  });

  String get caloriesFormatted => '$calories kcal';
  String get proteinFormatted => '${protein.toStringAsFixed(protein.truncateToDouble() == protein ? 0 : 1)}g';
  String get carbsFormatted => '${carbs.toStringAsFixed(carbs.truncateToDouble() == carbs ? 0 : 1)}g';
  String get fatFormatted => '${fat.toStringAsFixed(fat.truncateToDouble() == fat ? 0 : 1)}g';
  String get sugarFormatted => '${sugar.toStringAsFixed(sugar.truncateToDouble() == sugar ? 0 : 1)}g';
  String get fiberFormatted => '${fiber.toStringAsFixed(fiber.truncateToDouble() == fiber ? 0 : 1)}g';
  String get sodiumFormatted => '${sodium.toStringAsFixed(0)}mg';

  Nutrition scale({
    required int servings,
    required int baseServings,
  }) {
    final s = servings / (baseServings > 0 ? baseServings : 1);
    return Nutrition(
      calories: (calories * s).round(),
      protein: protein * s,
      carbs: carbs * s,
      fat: fat * s,
      sugar: sugar * s,
      fiber: fiber * s,
      sodium: sodium * s,
    );
  }

  Nutrition copyWith({
    int? calories,
    double? protein,
    double? carbs,
    double? fat,
    double? sugar,
    double? fiber,
    double? sodium,
  }) {
    return Nutrition(
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
      sugar: sugar ?? this.sugar,
      fiber: fiber ?? this.fiber,
      sodium: sodium ?? this.sodium,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'sugar': sugar,
      'fiber': fiber,
      'sodium': sodium,
    };
  }

  factory Nutrition.fromMap(Map<String, dynamic> map) {
    return Nutrition(
      calories: (map['calories'] as num?)?.toInt() ?? 0,
      protein: (map['protein'] as num?)?.toDouble() ?? 0.0,
      carbs: (map['carbs'] as num?)?.toDouble() ?? 0.0,
      fat: (map['fat'] as num?)?.toDouble() ?? 0.0,
      sugar: (map['sugar'] as num?)?.toDouble() ?? 0.0,
      fiber: (map['fiber'] as num?)?.toDouble() ?? 0.0,
      sodium: (map['sodium'] as num?)?.toDouble() ?? 0.0,
    );
  }

  @override
  String toString() {
    return 'Nutrition(calories: $calories, protein: ${protein}g, carbs: ${carbs}g, fat: ${fat}g)';
  }
}

