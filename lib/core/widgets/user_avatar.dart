import 'package:cached_network_image/cached_network_image.dart';
import 'package:characters/characters.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/avatars.dart';

/// Reusable user avatar widget.
///
/// Priority:
///   1. Chosen avatar (emoji on its pastel circle) first (if [avatarId] is valid).
///   2. Else the photo URL (if [photoUrl] is non-empty).
///   3. Else the first letter of the [name] on a sage-green circle.
class UserAvatar extends StatelessWidget {
  final String? avatarId;
  final String? photoUrl;
  final String? name;
  final double size;

  const UserAvatar({
    super.key,
    this.avatarId,
    this.photoUrl,
    this.name,
    this.size = 40.0,
  });

  @override
  Widget build(BuildContext context) {
    // 1. Food avatar emoji on pastel circle
    final foodAvatar = FoodAvatars.findById(avatarId);
    if (foodAvatar != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: foodAvatar.backgroundColor,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text(
          foodAvatar.emoji,
          style: TextStyle(
            fontSize: size * 0.52,
            height: 1.0,
          ),
        ),
      );
    }

    // 2. Photo URL
    if (photoUrl != null && photoUrl!.trim().isNotEmpty) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: photoUrl!.trim(),
          width: size,
          height: size,
          fit: BoxFit.cover,
          placeholder: (_, __) => _fallbackLetter(),
          errorWidget: (_, __, ___) => _fallbackLetter(),
        ),
      );
    }

    // 3. First letter of name on sage-green circle
    return _fallbackLetter();
  }

  Widget _fallbackLetter() {
    final trimmed = name?.trim() ?? '';
    final letter = trimmed.isNotEmpty
        ? trimmed.characters.first.toUpperCase()
        : '?';

    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.sagePrimary,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.45,
          fontWeight: FontWeight.w700,
          height: 1.0,
        ),
      ),
    );
  }
}

