import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_network_image.dart';
import '../../data/recipes_provider.dart';

/// Screen that lists all recipes the user has added a personal note to.
class MyNotesScreen extends ConsumerWidget {
  const MyNotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesMap = ref.watch(recipeNotesProvider);
    final recipesAsync = ref.watch(recipesProvider);

    // Filter to only recipes that have a non-empty note.
    final noteRecipeIds =
        notesMap.entries.where((e) => e.value.trim().isNotEmpty).toList();

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: const Text('My Notes'),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: AppColors.darkForestGreen,
      ),
      body: recipesAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.sagePrimary),
        ),
        error: (_, __) => const Center(child: Text('Could not load recipes.')),
        data: (recipes) {
          // Build a list of (recipeId, note) pairs where the recipe exists.
          final items = noteRecipeIds
              .map((entry) {
                final recipe = recipes.cast<dynamic>().firstWhere(
                      (r) => r.id == entry.key,
                      orElse: () => null,
                    );
                if (recipe == null) return null;
                return (recipe: recipe, note: entry.value.trim());
              })
              .whereType<({dynamic recipe, String note})>()
              .toList();

          if (items.isEmpty) {
            return _EmptyNotesState();
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = items[index];
              return _NoteCard(
                recipe: item.recipe,
                note: item.note,
                onTap: () => context.push('/recipe/${item.recipe.id}'),
              );
            },
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Note card
// ---------------------------------------------------------------------------

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.recipe,
    required this.note,
    required this.onTap,
  });

  final dynamic recipe;
  final String note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.darkForestGreen.withAlpha(10),
              blurRadius: 14,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            // Recipe thumbnail
            ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                bottomLeft: Radius.circular(20),
              ),
              child: SizedBox(
                width: 90,
                height: 90,
                child: recipe.imageUrl != null && (recipe.imageUrl as String).isNotEmpty
                    ? AppNetworkImage(
                        imageUrl: recipe.imageUrl as String,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        color: AppColors.lightGreenChip,
                        child: const Icon(
                          Icons.restaurant_rounded,
                          color: AppColors.sagePrimary,
                          size: 32,
                        ),
                      ),
              ),
            ),

            const SizedBox(width: 14),

            // Name + note preview
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.name as String? ?? 'Recipe',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.note_alt_rounded,
                          size: 14,
                          color: AppColors.sagePrimary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            note,
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------

class _EmptyNotesState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.lightGreenChip,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.sticky_note_2_outlined,
                color: AppColors.sagePrimary,
                size: 40,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No notes yet',
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Open any recipe and tap "Add Note" to jot\ndown your personal cooking tips.',
              style: AppTypography.bodyMedium.copyWith(
                color: AppColors.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

