import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/tag_chip.dart';
import '../../data/category_repository.dart';
import '../../data/recipes_provider.dart';
import '../../models/recipe.dart';

/// Screen detailing a specific cookbook, showing its recipes with rename/delete and remove capabilities.
class CookbookDetailScreen extends ConsumerWidget {
  final String cookbookId;

  const CookbookDetailScreen({
    super.key,
    required this.cookbookId,
  });

  void _showRenameDialog(BuildContext context, WidgetRef ref, String currentName) {
    final controller = TextEditingController(text: currentName);
    String? errorMessage;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: AppColors.creamBackground,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text('Rename Cookbook', style: AppTypography.titleLarge),
            content: TextField(
              controller: controller,
              autofocus: true,
              style: AppTypography.bodyMedium.copyWith(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Cookbook name',
                errorText: errorMessage,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text('Cancel', style: AppTypography.labelMedium.copyWith(color: AppColors.textMuted)),
              ),
              ElevatedButton(
                onPressed: () {
                  final name = controller.text.trim();
                  if (name.isEmpty) {
                    setDialogState(() => errorMessage = 'Name cannot be empty');
                    return;
                  }
                  final success = ref.read(cookbooksProvider.notifier).renameCookbook(cookbookId, name);
                  if (!success) {
                    setDialogState(() => errorMessage = 'A cookbook with this name already exists');
                    return;
                  }
                  Navigator.pop(dialogContext);
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, WidgetRef ref, String cookbookName) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.creamBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Delete Cookbook', style: AppTypography.titleLarge),
        content: Text(
          'Are you sure you want to delete "$cookbookName"? The recipes will not be deleted.',
          style: AppTypography.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel', style: AppTypography.labelMedium.copyWith(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.favoriteRed),
            onPressed: () {
              ref.read(cookbooksProvider.notifier).deleteCookbook(cookbookId);
              Navigator.pop(dialogContext);
              context.pop();
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _removeRecipe(BuildContext context, WidgetRef ref, String recipeId, String recipeName, String cookbookName) {
    ref.read(cookbooksProvider.notifier).removeRecipeFromCookbook(cookbookId, recipeId);

    showAppSnackBar(
      context,
      'Removed "$recipeName" from $cookbookName',
      type: AppSnackBarType.info,
      actionLabel: 'Undo',
      onAction: () {
        ref.read(cookbooksProvider.notifier).addRecipeToCookbook(cookbookId, recipeId);
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cookbooks = ref.watch(cookbooksProvider);
    final allRecipesAsync = ref.watch(recipesProvider);
    final allRecipes = allRecipesAsync.maybeWhen(
      data: (r) => r,
      orElse: () => <Recipe>[],
    );

    final cookbook = cookbooks.cast<dynamic>().firstWhere(
          (c) => c.id == cookbookId,
          orElse: () => null,
        );

    if (cookbook == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cookbook')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.book_outlined, size: 64, color: AppColors.textMuted),
              const SizedBox(height: 16),
              Text('Cookbook Not Found', style: AppTypography.titleLarge),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => context.pop(),
                child: const Text('Back to My Recipes'),
              ),
            ],
          ),
        ),
      );
    }

    final recipes = allRecipes.where((r) => cookbook.recipeIds.contains(r.id)).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              cookbook.name,
              style: AppTypography.titleLarge.copyWith(fontSize: 18),
            ),
            Text(
              '${recipes.length} recipe${recipes.length == 1 ? '' : 's'}',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
        actions: [
          if (!cookbook.isDefault)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              onSelected: (value) {
                if (value == 'rename') {
                  _showRenameDialog(context, ref, cookbook.name);
                } else if (value == 'delete') {
                  _showDeleteDialog(context, ref, cookbook.name);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'rename',
                  child: Row(
                    children: [
                      Icon(Icons.edit_rounded, size: 18, color: AppColors.darkForestGreen),
                      SizedBox(width: 10),
                      Text('Rename cookbook'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.favoriteRed),
                      SizedBox(width: 10),
                      Text('Delete cookbook', style: TextStyle(color: AppColors.favoriteRed)),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: recipes.isEmpty
            ? const EmptyState(
                icon: Icons.auto_stories_rounded,
                title: 'This cookbook is empty',
                message: 'Open any recipe and tap the bookmark icon to add it to this collection.',
              )
            : ResponsiveContent(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = gridColumnsForWidth(MediaQuery.sizeOf(context).width);
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
                      physics: const BouncingScrollPhysics(),
                      itemCount: recipes.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        mainAxisExtent: recipeGridMainAxisExtent(
                          context,
                          columns: columns,
                          contentWidth: constraints.maxWidth,
                        ),
                      ),
                      itemBuilder: (context, index) {
                        final recipe = recipes[index];
                        return _CookbookRecipeItem(
                          recipe: recipe,
                          onTap: () => context.push('/recipe/${recipe.id}'),
                          onRemove: () => _removeRecipe(context, ref, recipe.id, recipe.name, cookbook.name),
                        );
                      },
                    );
                  },
                ),
              ),
      ),
    );
  }
}

class _CookbookRecipeItem extends ConsumerWidget {
  final Recipe recipe;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _CookbookRecipeItem({
    required this.recipe,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoryModel = ref.watch(categoryByIdProvider(recipe.category));
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkForestGreen.withAlpha(10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onRemove,
          borderRadius: BorderRadius.circular(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Image with Remove button
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                      child: RecipeImage(
                        recipe: recipe,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: Tooltip(
                        message: 'Remove from cookbook',
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: onRemove,
                            customBorder: const CircleBorder(),
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: Center(
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withAlpha(230),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withAlpha(25),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.remove_rounded,
                                    color: AppColors.textSecondary,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Title, Tag & Prep Time
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.name,
                      style: AppTypography.titleSmall.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: TagChip(
                            label: '${categoryModel.emoji} ${categoryModel.name}',
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.access_time_rounded, size: 11, color: AppColors.textMuted),
                            const SizedBox(width: 3),
                            Text(
                              recipe.prepTimeFormatted,
                              maxLines: 1,
                              softWrap: false,
                              style: AppTypography.labelSmall.copyWith(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

