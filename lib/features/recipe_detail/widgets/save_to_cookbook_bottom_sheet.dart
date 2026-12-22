import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/recipes_provider.dart';

/// Modal bottom sheet for assigning a recipe to one or more cookbooks.
class SaveToCookbookBottomSheet extends ConsumerWidget {
  final String recipeId;

  const SaveToCookbookBottomSheet({
    super.key,
    required this.recipeId,
  });

  void _showCreateCookbookDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();
    String? errorMessage;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: AppColors.creamBackground,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text('New Cookbook', style: AppTypography.titleLarge),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  style: AppTypography.bodyMedium.copyWith(color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'e.g. Summer Smoothies, Weekend Bakes',
                    errorText: errorMessage,
                  ),
                ),
              ],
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
                  final success = ref.read(cookbooksProvider.notifier).createCookbook(name);
                  if (!success) {
                    setDialogState(() => errorMessage = 'A cookbook with this name already exists');
                    return;
                  }
                  // Automatically add recipe to the newly created cookbook
                  final cookbooks = ref.read(cookbooksProvider);
                  final created = cookbooks.firstWhere((c) => c.name.toLowerCase() == name.toLowerCase());
                  ref.read(cookbooksProvider.notifier).addRecipeToCookbook(created.id, recipeId);

                  Navigator.pop(dialogContext);
                },
                child: const Text('Create & Add'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cookbooks = ref.watch(cookbooksProvider);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.creamBackground,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textMuted.withAlpha(100),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Header Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Save to Cookbook',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleMedium.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.pop(context),
                  color: AppColors.textMuted,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // "+ New Cookbook" Button
            Material(
              color: AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                onTap: () => _showCreateCookbookDialog(context, ref),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: AppColors.lightGreenChip,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: AppColors.sagePrimary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'New Cookbook',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLarge.copyWith(
                            color: AppColors.sagePrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Cookbooks list
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: cookbooks.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final cookbook = cookbooks[index];
                  final isInside = cookbook.recipeIds.contains(recipeId);

                  return Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.darkForestGreen.withAlpha(6),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Material(
                      color: AppColors.surfaceWhite,
                      borderRadius: BorderRadius.circular(16),
                      child: CheckboxListTile(
                        value: isInside,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        activeColor: AppColors.sagePrimary,
                        checkColor: Colors.white,
                        title: Text(
                          cookbook.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.titleSmall.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${cookbook.recipeIds.length} recipe${cookbook.recipeIds.length == 1 ? '' : 's'}',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                        onChanged: (checked) {
                          if (checked == true) {
                            ref.read(cookbooksProvider.notifier).addRecipeToCookbook(cookbook.id, recipeId);
                          } else {
                            ref.read(cookbooksProvider.notifier).removeRecipeFromCookbook(cookbook.id, recipeId);
                          }
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

