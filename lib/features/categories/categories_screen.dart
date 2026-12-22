import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/category_card.dart';
import '../../data/category_repository.dart';
import '../auth/admin_provider.dart';

/// Screen listing all available recipe categories.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final isAdmin = ref.watch(isAdminProvider);

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: const Text('All Categories'),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (isAdmin)
            IconButton(
              icon: const Icon(Icons.settings_outlined, color: AppColors.sagePrimary),
              tooltip: 'Manage Categories',
              onPressed: () => context.push('/admin/categories'),
            ),
        ],
      ),
      body: categoriesAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.sagePrimary),
        ),
        error: (err, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded,
                    size: 44, color: AppColors.textMuted),
                const SizedBox(height: 12),
                Text('Could not load categories',
                    style: AppTypography.titleMedium),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => ref.invalidate(categoriesProvider),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.sagePrimary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (categories) {
          if (categories.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🍽️', style: TextStyle(fontSize: 48)),
                    const SizedBox(height: 12),
                    Text('No categories available',
                        style: AppTypography.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      'Check back later for exciting new category collections!',
                      style: AppTypography.bodyMedium
                          .copyWith(color: AppColors.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return SafeArea(
            top: false,
            child: ResponsiveContent(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final columns =
                      gridColumnsForWidth(MediaQuery.sizeOf(context).width);
                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: categories.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      mainAxisExtent: categoryGridMainAxisExtent(
                        context,
                        columns: columns,
                        contentWidth: constraints.maxWidth,
                      ),
                    ),
                    itemBuilder: (context, index) {
                      final cat = categories[index];
                      return CategoryCard(
                        category: cat,
                        index: index,
                        onTap: () => context.push('/recipes?category=${cat.id}'),
                      );
                    },
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
