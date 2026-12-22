import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../data/recipes_provider.dart';

const Color _kDeleteRed = Color(0xFFBA1A1A);

/// Deletes the personal note for [recipeId] from local storage with light haptic
/// and shows a 5-second Undo snackbar that restores the exact note in the same position.
///
/// Only the note is removed — recipe, favorites, cookbooks, and grocery list are untouched.
void deleteNoteWithUndo(
  BuildContext context,
  WidgetRef ref,
  String recipeId,
) {
  final notesMap = ref.read(recipeNotesProvider);
  final entries = notesMap.entries.toList();
  final previousIndex = entries.indexWhere((e) => e.key == recipeId);
  if (previousIndex == -1) return;

  final previousText = entries[previousIndex].value;
  if (previousText.trim().isEmpty) return;

  HapticFeedback.lightImpact();
  ref.read(recipeNotesProvider.notifier).removeNote(recipeId);

  showAppSnackBar(
    context,
    'Note deleted',
    type: AppSnackBarType.info,
    actionLabel: 'Undo',
    duration: const Duration(seconds: 5),
    onAction: () {
      ref
          .read(recipeNotesProvider.notifier)
          .restoreNoteAt(recipeId, previousText, previousIndex);
    },
  );
}

/// Shared bottom sheet to add, edit, or delete a personal note for [recipeId].
/// Used by both Recipe Detail and My Notes.
void showNoteEditorSheet(
  BuildContext context,
  WidgetRef ref, {
  required String recipeId,
  required String initialText,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return _NoteEditorSheetContent(
        parentContext: context,
        parentRef: ref,
        recipeId: recipeId,
        initialText: initialText,
      );
    },
  );
}

class _NoteEditorSheetContent extends StatefulWidget {
  const _NoteEditorSheetContent({
    required this.parentContext,
    required this.parentRef,
    required this.recipeId,
    required this.initialText,
  });

  final BuildContext parentContext;
  final WidgetRef parentRef;
  final String recipeId;
  final String initialText;

  @override
  State<_NoteEditorSheetContent> createState() =>
      _NoteEditorSheetContentState();
}

class _NoteEditorSheetContentState extends State<_NoteEditorSheetContent> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleSave() {
    final text = _controller.text.trim();
    final hadNote = widget.initialText.trim().isNotEmpty;
    Navigator.pop(context);

    if (text.isEmpty) {
      if (hadNote && widget.parentContext.mounted) {
        deleteNoteWithUndo(widget.parentContext, widget.parentRef, widget.recipeId);
      } else {
        widget.parentRef
            .read(recipeNotesProvider.notifier)
            .removeNote(widget.recipeId);
      }
      return;
    }

    widget.parentRef
        .read(recipeNotesProvider.notifier)
        .setNote(widget.recipeId, text);
  }

  void _handleDelete() {
    Navigator.pop(context);
    if (widget.parentContext.mounted) {
      deleteNoteWithUndo(
        widget.parentContext,
        widget.parentRef,
        widget.recipeId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasExistingNote = widget.initialText.trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.creamBackground,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                Text(
                  hasExistingNote ? 'Edit Personal Note' : 'Add Personal Note',
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Record custom tweaks, spice adjustments, or preparation reminders.',
                  style: AppTypography.bodySmall,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _controller,
                  maxLines: 4,
                  autofocus: true,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                  ),
                  decoration: const InputDecoration(
                    hintText:
                        'e.g. Added an extra splash of vanilla, baked 2 mins longer...',
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (hasExistingNote)
                      TextButton.icon(
                        onPressed: _handleDelete,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: _kDeleteRed,
                        ),
                        label: Text(
                          'Delete note',
                          style: AppTypography.labelMedium.copyWith(
                            color: _kDeleteRed,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            'Cancel',
                            style: AppTypography.labelMedium.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: _handleSave,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.sagePrimary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Save Note',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Note section allowing users to add, edit, or delete personal cooking notes for a recipe.
class NoteSection extends ConsumerWidget {
  final String recipeId;

  const NoteSection({
    super.key,
    required this.recipeId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note =
        ref.watch(recipeNotesProvider.select((map) => map[recipeId]))?.trim() ??
            '';

    if (note.isNotEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.sageLight.withAlpha(120)),
          boxShadow: [
            BoxShadow(
              color: AppColors.darkForestGreen.withAlpha(10),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.note_alt_rounded,
                  color: AppColors.sagePrimary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Personal Note',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              note,
              style: AppTypography.bodyMedium.copyWith(
                color: AppColors.textPrimary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => showNoteEditorSheet(
                    context,
                    ref,
                    recipeId: recipeId,
                    initialText: note,
                  ),
                  icon: const Icon(
                    Icons.edit_rounded,
                    size: 14,
                    color: AppColors.sagePrimary,
                  ),
                  label: Text(
                    'Edit Note',
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.sagePrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => deleteNoteWithUndo(context, ref, recipeId),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 15,
                    color: _kDeleteRed,
                  ),
                  label: Text(
                    'Delete note',
                    style: AppTypography.labelSmall.copyWith(
                      color: _kDeleteRed,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => showNoteEditorSheet(
          context,
          ref,
          recipeId: recipeId,
          initialText: '',
        ),
        icon: const Icon(
          Icons.note_add_rounded,
          size: 18,
          color: AppColors.sagePrimary,
        ),
        label: Text(
          'Add Note',
          style: AppTypography.labelMedium.copyWith(
            color: AppColors.sagePrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: AppColors.sagePrimary, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }
}
