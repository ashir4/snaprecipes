import 'package:flutter/material.dart';

/// Represents a predefined food avatar with an emoji and a pastel background color.
class FoodAvatar {
  final String id;
  final String emoji;
  final Color backgroundColor;

  const FoodAvatar({
    required this.id,
    required this.emoji,
    required this.backgroundColor,
  });
}

/// Catalog of 16 food avatars.
abstract final class FoodAvatars {
  static const List<FoodAvatar> all = [
    FoodAvatar(id: 'strawberry', emoji: '🍓', backgroundColor: Color(0xFFFFE5E5)),
    FoodAvatar(id: 'avocado', emoji: '🥑', backgroundColor: Color(0xFFE8F5E9)),
    FoodAvatar(id: 'lemon', emoji: '🍋', backgroundColor: Color(0xFFFFFDE7)),
    FoodAvatar(id: 'mango', emoji: '🥭', backgroundColor: Color(0xFFFFF3E0)),
    FoodAvatar(id: 'banana', emoji: '🍌', backgroundColor: Color(0xFFFFF9C4)),
    FoodAvatar(id: 'blueberry', emoji: '🫐', backgroundColor: Color(0xFFE8EAF6)),
    FoodAvatar(id: 'donut', emoji: '🍩', backgroundColor: Color(0xFFFCE4EC)),
    FoodAvatar(id: 'cupcake', emoji: '🧁', backgroundColor: Color(0xFFF3E5F5)),
    FoodAvatar(id: 'smoothie', emoji: '🥤', backgroundColor: Color(0xFFE0F7FA)),
    FoodAvatar(id: 'cookie', emoji: '🍪', backgroundColor: Color(0xFFEFEBE9)),
    FoodAvatar(id: 'pizza', emoji: '🍕', backgroundColor: Color(0xFFFFEBEE)),
    FoodAvatar(id: 'salad', emoji: '🥗', backgroundColor: Color(0xFFF1F8E9)),
    FoodAvatar(id: 'watermelon', emoji: '🍉', backgroundColor: Color(0xFFFFEBEE)),
    FoodAvatar(id: 'peach', emoji: '🍑', backgroundColor: Color(0xFFFFE0B2)),
    FoodAvatar(id: 'coconut', emoji: '🥥', backgroundColor: Color(0xFFECEFF1)),
    FoodAvatar(id: 'kiwi', emoji: '🥝', backgroundColor: Color(0xFFDCEDC8)),
  ];

  /// Finds a [FoodAvatar] by its [id], or returns `null` if not found.
  static FoodAvatar? findById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final avatar in all) {
      if (avatar.id == id) return avatar;
    }
    return null;
  }
}

