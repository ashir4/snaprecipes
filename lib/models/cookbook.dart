/// Model representing a user cookbook collection.
class Cookbook {
  final String id;
  final String name;
  final List<String> recipeIds;
  final DateTime createdAt;

  const Cookbook({
    required this.id,
    required this.name,
    required this.recipeIds,
    required this.createdAt,
  });

  /// The default "Favorites" cookbook cannot be deleted or renamed.
  bool get isDefault => id == 'favorites';

  Cookbook copyWith({
    String? id,
    String? name,
    List<String>? recipeIds,
    DateTime? createdAt,
  }) {
    return Cookbook(
      id: id ?? this.id,
      name: name ?? this.name,
      recipeIds: recipeIds ?? this.recipeIds,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'recipeIds': recipeIds,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Cookbook.fromMap(Map<String, dynamic> map) {
    return Cookbook(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? 'Cookbook',
      recipeIds: List<String>.from(map['recipeIds'] as List? ?? []),
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  @override
  String toString() => 'Cookbook(id: $id, name: $name, recipes: ${recipeIds.length})';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Cookbook && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

