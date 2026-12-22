import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_network_image.dart';
import '../../data/recipes_provider.dart';
import '../../models/recipe.dart';
import '../recipe_detail/widgets/note_section.dart';

const Color _kDeleteRed = Color(0xFFBA1A1A);

/// Screen that lists all recipes the user has added a personal note to.
class MyNotesScreen extends ConsumerWidget {
  const MyNotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesMap = ref.watch(recipeNotesProvider);
    final recipesAsync = ref.watch(recipesProvider);

    // Preserve insertion order; ignore empty/whitespace-only entries.
    final noteEntries =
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
        error: (_, _) => const Center(child: Text('Could not load recipes.')),
        data: (recipes) {
          final byId = <String, Recipe>{for (final r in recipes) r.id: r};
          final items = noteEntries
              .map((entry) {
                final recipe = byId[entry.key];
                if (recipe == null) return null;
                return (recipe: recipe, note: entry.value.trim());
              })
              .whereType<({Recipe recipe, String note})>()
              .toList();

          if (items.isEmpty) {
            return const _EmptyNotesState();
          }

          return SafeArea(
            top: false,
            child: ResponsiveContent(
              child: ListView.separated(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return _NoteCard(
                    key: ValueKey('note-card-${item.recipe.id}'),
                    recipe: item.recipe,
                    note: item.note,
                    onTap: () => context.push('/recipe/${item.recipe.id}'),
                    onEdit: () => showNoteEditorSheet(
                      context,
                      ref,
                      recipeId: item.recipe.id,
                      initialText: item.note,
                    ),
                    onDelete: () =>
                        deleteNoteWithUndo(context, ref, item.recipe.id),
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

// ---------------------------------------------------------------------------
// Note card with swipe-to-delete, 3-dot menu, and smooth collapse animation
// ---------------------------------------------------------------------------

class _NoteCard extends StatefulWidget {
  const _NoteCard({
    super.key,
    required this.recipe,
    required this.note,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final Recipe recipe;
  final String note;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  State<_NoteCard> createState() => _NoteCardState();
}

class _NoteCardState extends State<_NoteCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _removeCtrl;
  late final Animation<double> _sizeAnimation;
  late final Animation<double> _fadeAnimation;
  bool _isRemoving = false;

  @override
  void initState() {
    super.initState();
    _removeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: 1.0,
    );
    final curved = CurvedAnimation(
      parent: _removeCtrl,
      curve: Curves.easeInOutCubic,
    );
    _sizeAnimation = curved;
    _fadeAnimation = curved;
  }

  @override
  void dispose() {
    _removeCtrl.dispose();
    super.dispose();
  }

  Future<void> _animateAndDelete() async {
    if (_isRemoving) return;
    _isRemoving = true;
    await _removeCtrl.reverse();
    if (mounted) {
      widget.onDelete();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizeTransition(
      sizeFactor: _sizeAnimation,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Dismissible(
          key: ValueKey('dismiss-note-${widget.recipe.id}'),
          direction: DismissDirection.endToStart,
          onDismissed: (_) => widget.onDelete(),
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: _kDeleteRed,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.white,
                  size: 22,
                ),
                SizedBox(width: 6),
                Text(
                  'Delete',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          child: Material(
            color: AppColors.surfaceWhite,
            borderRadius: BorderRadius.circular(20),
            elevation: 0,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.darkForestGreen.withAlpha(10),
                      blurRadius: 14,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Shared RecipeImage helper (imageUrl → video thumbnail → placeholder)
                      ClipRRect(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          bottomLeft: Radius.circular(20),
                        ),
                        child: SizedBox(
                          width: 90,
                          child: RecipeImage(
                            recipe: widget.recipe,
                            width: 90,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      // Name + note preview
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.recipe.name,
                                style: AppTypography.titleSmall.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 6),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 1),
                                    child: Icon(
                                      Icons.note_alt_rounded,
                                      size: 14,
                                      color: AppColors.sagePrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      widget.note,
                                      style: AppTypography.bodySmall.copyWith(
                                        color: AppColors.textSecondary,
                                        height: 1.35,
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

                      // 3-dot action menu (replaces ">" chevron)
                      Align(
                        alignment: Alignment.center,
                        child: PopupMenuButton<String>(
                          tooltip: 'Note options',
                          color: AppColors.surfaceWhite,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          icon: Icon(
                            Icons.more_vert_rounded,
                            color: AppColors.textMuted,
                            size: 20,
                          ),
                          onSelected: (value) {
                            if (value == 'edit') {
                              widget.onEdit();
                            } else if (value == 'delete') {
                              _animateAndDelete();
                            }
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem<String>(
                              value: 'edit',
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.edit_rounded,
                                    size: 18,
                                    color: AppColors.sagePrimary,
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      'Edit note',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.bodyMedium.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'delete',
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: _kDeleteRed,
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      'Delete note',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.bodyMedium.copyWith(
                                        color: _kDeleteRed,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------

class _EmptyNotesState extends StatelessWidget {
  const _EmptyNotesState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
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
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Open a recipe and add your own tips',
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
