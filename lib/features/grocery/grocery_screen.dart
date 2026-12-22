import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../data/grocery_catalog.dart';
import '../../data/grocery_repository.dart';
import '../../models/grocery_item.dart';

class GroceryScreen extends ConsumerStatefulWidget {
  const GroceryScreen({super.key});

  @override
  ConsumerState<GroceryScreen> createState() => _GroceryScreenState();
}

class _GroceryScreenState extends ConsumerState<GroceryScreen> {
  final TextEditingController _addCtrl = TextEditingController();
  final FocusNode _addFocus = FocusNode();
  String _searchQuery = '';
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    _addCtrl.addListener(() {
      setState(() {
        _searchQuery = _addCtrl.text;
        _showSuggestions = _searchQuery.trim().isNotEmpty;
      });
    });
  }

  @override
  void dispose() {
    _addCtrl.dispose();
    _addFocus.dispose();
    super.dispose();
  }

  void _addItem(String name, {String? unit}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    final (_, _, defaultUnit) = aisleAndEmojiFor(trimmed);
    final effectiveUnit = (unit != null && unit.trim().isNotEmpty) ? unit.trim() : defaultUnit;

    ref.read(groceryProvider.notifier).addCustom(
          name: trimmed,
          quantity: 1.0,
          unit: effectiveUnit,
        );

    _addCtrl.clear();
    setState(() => _showSuggestions = false);
    _addFocus.requestFocus();
  }

  void _openQuantityDialog(GroceryItem item) {
    showDialog(
      context: context,
      builder: (ctx) => _QuantityUnitDialog(item: item),
    );
  }

  void _shareList() {
    final items = ref.read(groceryProvider).items;
    final text = buildShareText(items, includeChecked: false);
    SharePlus.instance.share(ShareParams(text: text, subject: 'Monthly Grocery List'));
  }

  void _confirmAction({
    required String title,
    required String content,
    required String confirmText,
    required VoidCallback onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: AppTypography.titleMedium),
        content: Text(content, style: AppTypography.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              onConfirm();
            },
            child: Text(confirmText, style: const TextStyle(color: AppColors.sagePrimary)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groceryState = ref.watch(groceryProvider);
    final items = groceryState.items;
    final totalCount = items.length;
    final checkedCount = items.where((i) => i.checked).length;

    // Unchecked items first, checked items at the bottom
    final uncheckedItems = items.where((i) => !i.checked).toList()
      ..sort((a, b) => b.addedAt.compareTo(a.addedAt));
    final checkedItems = items.where((i) => i.checked).toList()
      ..sort((a, b) => b.addedAt.compareTo(a.addedAt));

    final suggestions = searchCatalog(_searchQuery);

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Grocery List'),
            Text(
              '$checkedCount of $totalCount items',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded, color: AppColors.textPrimary),
            tooltip: 'Share list',
            onPressed: _shareList,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: AppColors.textPrimary),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            onSelected: (value) {
              switch (value) {
                case 'uncheck_all':
                  _confirmAction(
                    title: 'Uncheck All?',
                    content: 'This will uncheck all items.',
                    confirmText: 'Uncheck All',
                    onConfirm: () => ref.read(groceryProvider.notifier).uncheckAll(),
                  );
                  break;
                case 'clear_checked':
                  _confirmAction(
                    title: 'Clear Checked?',
                    content: 'Remove all checked items from the list.',
                    confirmText: 'Clear Checked',
                    onConfirm: () => ref.read(groceryProvider.notifier).clearChecked(),
                  );
                  break;
                case 'clear_all':
                  _confirmAction(
                    title: 'Clear All?',
                    content: 'Remove all items from your grocery list.',
                    confirmText: 'Clear All',
                    onConfirm: () {
                      ref.read(groceryProvider.notifier).clearAll();
                      showAppSnackBar(
                        context,
                        'Grocery list cleared',
                        type: AppSnackBarType.info,
                        actionLabel: 'Undo',
                        onAction: () => ref.read(groceryProvider.notifier).undoRemove(),
                      );
                    },
                  );
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'uncheck_all', child: Text('Uncheck all')),
              const PopupMenuItem(value: 'clear_checked', child: Text('Clear checked')),
              const PopupMenuItem(value: 'clear_all', child: Text('Clear all')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: ResponsiveContent(
          child: Column(
            children: [
            // ── Add Field + Suggestions ────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.darkForestGreen.withAlpha(8),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _addCtrl,
                      focusNode: _addFocus,
                      style: AppTypography.bodyLarge,
                      onSubmitted: (val) {
                        if (val.trim().isNotEmpty) {
                          _addItem(val.trim());
                        }
                      },
                      decoration: InputDecoration(
                        hintText: 'Add item (e.g. milk)',
                        hintStyle: AppTypography.bodyMedium
                            .copyWith(color: AppColors.textMuted, fontSize: 13),
                        prefixIcon: const Icon(Icons.add_shopping_cart_rounded,
                            color: AppColors.sagePrimary, size: 20),
                        suffixIcon: _addCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded,
                                    size: 18, color: AppColors.textMuted),
                                onPressed: () {
                                  _addCtrl.clear();
                                  setState(() => _showSuggestions = false);
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ),

                  // Suggestions dropdown
                  if (_showSuggestions && suggestions.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      constraints: const BoxConstraints(maxHeight: 200),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(15),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: suggestions.length,
                        itemBuilder: (context, index) {
                          final cat = suggestions[index];
                          return ListTile(
                            leading: Text(cat.emoji, style: const TextStyle(fontSize: 22)),
                            title: Text(cat.name, style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                            onTap: () => _addItem(cat.name, unit: cat.defaultUnit),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // ── List or Empty State ────────────────────────────────────────
            Expanded(
              child: items.isEmpty
                  ? _buildEmptyState()
                  : ListView(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, getBottomNavContentPadding(context)),
                      children: [
                        ...uncheckedItems.map((item) => _GroceryRow(
                              item: item,
                              onToggle: () => ref.read(groceryProvider.notifier).toggleChecked(item.id),
                              onTapQuantity: () => _openQuantityDialog(item),
                              onDismissed: () {
                                ref.read(groceryProvider.notifier).removeItem(item.id);
                                showAppSnackBar(
                                  context,
                                  'Removed "${item.name}"',
                                  type: AppSnackBarType.info,
                                  actionLabel: 'Undo',
                                  onAction: () => ref.read(groceryProvider.notifier).undoRemove(),
                                );
                              },
                            )),
                        if (checkedItems.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_outline_rounded,
                                    size: 18, color: AppColors.sagePrimary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Completed (${checkedItems.length})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.titleSmall.copyWith(
                                      color: AppColors.sagePrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          ...checkedItems.map((item) => _GroceryRow(
                                item: item,
                                onToggle: () => ref.read(groceryProvider.notifier).toggleChecked(item.id),
                                onTapQuantity: () => _openQuantityDialog(item),
                                onDismissed: () {
                                  ref.read(groceryProvider.notifier).removeItem(item.id);
                                  showAppSnackBar(
                                    context,
                                    'Removed "${item.name}"',
                                    type: AppSnackBarType.info,
                                    actionLabel: 'Undo',
                                    onAction: () => ref.read(groceryProvider.notifier).undoRemove(),
                                  );
                                },
                              )),
                        ],
                      ],
                    ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🛒', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            Text('Your list is empty', style: AppTypography.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Type above to add items',
              style: AppTypography.bodyMedium.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
// Grocery Row with Swipe-to-Delete
// ===========================================================================

class _GroceryRow extends StatelessWidget {
  final GroceryItem item;
  final VoidCallback onToggle;
  final VoidCallback onTapQuantity;
  final VoidCallback onDismissed;

  const _GroceryRow({
    required this.item,
    required this.onToggle,
    required this.onTapQuantity,
    required this.onDismissed,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: Colors.red.shade400,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) => onDismissed(),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.darkForestGreen.withAlpha(6),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              // Checkbox
              GestureDetector(
                onTap: onToggle,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: item.checked ? AppColors.sagePrimary : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: item.checked ? AppColors.sagePrimary : AppColors.textMuted,
                      width: 2,
                    ),
                  ),
                  child: item.checked
                      ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                      : null,
                ),
              ),
              const SizedBox(width: 12),

              // Emoji
              Text(item.emoji, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 12),

              // Name
              Expanded(
                child: Text(
                  item.name,
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    decoration: item.checked ? TextDecoration.lineThrough : null,
                    color: item.checked ? AppColors.textMuted : AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              const SizedBox(width: 8),

              // Quantity & Unit (Tap to edit)
              GestureDetector(
                onTap: onTapQuantity,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.lightGreenChip.withAlpha(120),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${_formatQty(item.quantity ?? 1)}${item.unit != null && item.unit!.isNotEmpty ? ' ${item.unit}' : ''}',
                    style: AppTypography.labelMedium.copyWith(
                      color: item.checked ? AppColors.textMuted : AppColors.sageDark,
                      fontWeight: FontWeight.w700,
                      decoration: item.checked ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatQty(double val) {
    if (val == val.roundToDouble()) {
      return val.round().toString();
    }
    return val.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
  }
}

// ===========================================================================
// Quantity & Unit Dialog
// ===========================================================================

class _QuantityUnitDialog extends ConsumerStatefulWidget {
  final GroceryItem item;

  const _QuantityUnitDialog({required this.item});

  @override
  ConsumerState<_QuantityUnitDialog> createState() => _QuantityUnitDialogState();
}

class _QuantityUnitDialogState extends ConsumerState<_QuantityUnitDialog> {
  late double _qty;
  String? _unit;

  @override
  void initState() {
    super.initState();
    _qty = widget.item.quantity ?? 1.0;
    _unit = widget.item.unit;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceWhite,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text('Edit Quantity — ${widget.item.name}', style: AppTypography.titleMedium),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: () => setState(() => _qty = (_qty - 1).clamp(0.1, 999)),
                icon: const Icon(Icons.remove_circle_outline_rounded, size: 28),
                color: AppColors.sagePrimary,
              ),
              const SizedBox(width: 16),
              Text(
                _qty == _qty.roundToDouble() ? _qty.round().toString() : _qty.toStringAsFixed(1),
                style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 16),
              IconButton(
                onPressed: () => setState(() => _qty = (_qty + 1).clamp(0.1, 999)),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 28),
                color: AppColors.sagePrimary,
              ),
            ],
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _unit,
            items: groceryUnits
                .map((u) => DropdownMenuItem(value: u.key, child: Text(u.label)))
                .toList(),
            onChanged: (v) => setState(() => _unit = v),
            decoration: const InputDecoration(labelText: 'Unit'),
          ),
        ],
      ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
        ),
        ElevatedButton(
          onPressed: () {
            ref.read(groceryProvider.notifier).updateItem(
                  id: widget.item.id,
                  quantity: _qty,
                  unit: _unit,
                );
            Navigator.pop(context);
          },
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.sagePrimary, foregroundColor: Colors.white),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
