import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/bunny_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../data/network_provider.dart';
import '../../core/utils/bunny_utils.dart';
import '../../data/category_repository.dart';
import '../../data/recipe_repository.dart';
import '../../data/recipes_provider.dart';
import '../../models/category.dart';
import '../../models/ingredient.dart';
import '../../models/nutrition.dart';
import '../../models/recipe.dart';
import '../home/recipe_of_the_day_provider.dart';

// ---------------------------------------------------------------------------
// Unit conversion helpers (metric → US)
// ---------------------------------------------------------------------------

const _metricUnits = ['g', 'kg', 'ml', 'l', 'tsp', 'tbsp', 'cup', 'pcs'];

/// Returns (usQuantity, usUnit) from a metric quantity + unit.
(double, String) _toUs(double metric, String metricUnit) {
  switch (metricUnit) {
    case 'g':
      return (metric * 0.035274, 'oz');
    case 'kg':
      return (metric * 2.20462, 'lb');
    case 'ml':
      return (metric * 0.033814, 'fl oz');
    case 'l':
      return (metric * 4.22675, 'cup');
    case 'tsp':
    case 'tbsp':
    case 'cup':
    case 'pcs':
    default:
      return (metric, metricUnit);
  }
}

// ---------------------------------------------------------------------------
// Row state for a dynamic ingredient row
// ---------------------------------------------------------------------------

class _IngredientRow {
  final TextEditingController nameCtrl;
  final TextEditingController qtyCtrl;
  String unit;

  _IngredientRow()
      : nameCtrl = TextEditingController(),
        qtyCtrl = TextEditingController(),
        unit = 'g';

  void dispose() {
    nameCtrl.dispose();
    qtyCtrl.dispose();
  }
}

// ===========================================================================
// Add Recipe Screen
// ===========================================================================

class AddRecipeScreen extends ConsumerStatefulWidget {
  const AddRecipeScreen({super.key, this.recipeId});
  final String? recipeId;

  @override
  ConsumerState<AddRecipeScreen> createState() => _AddRecipeScreenState();
}

class _AddRecipeScreenState extends ConsumerState<AddRecipeScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;
  bool _didPrefill = false;

  // ── Basic field controllers ────────────────────────────────────────────────
  final _nameCtrl = TextEditingController();
  final _prepTimeCtrl = TextEditingController();
  final _servingsCtrl = TextEditingController();
  final _bunnyCtrl = TextEditingController();
  final _bunnyThumbCtrl = TextEditingController();
  final _featuredDateCtrl = TextEditingController();
  final _imageUrlCtrl = TextEditingController();

  // ── Dropdown state ─────────────────────────────────────────────────────────
  String? _selectedCategoryId;
  RecipeDifficulty _difficulty = RecipeDifficulty.easy;

  // ── Ingredients ───────────────────────────────────────────────────────────
  final List<_IngredientRow> _ingredientRows = [];

  // ── Nutrition (optional) ─────────────────────────────────────────────────
  final _caloriesCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();
  final _sugarCtrl = TextEditingController();
  final _fiberCtrl = TextEditingController();
  final _sodiumCtrl = TextEditingController();

  // ── Steps ─────────────────────────────────────────────────────────────────
  final List<TextEditingController> _stepCtrls = [];

  @override
  void initState() {
    super.initState();
    _bunnyCtrl.addListener(_onBunnyUrlChanged);
    _bunnyThumbCtrl.addListener(() => setState(() {}));
  }

  void _onBunnyUrlChanged() {
    final input = _bunnyCtrl.text.trim();
    if (input.toLowerCase().contains('thumbnail') && input.startsWith('http')) {
      if (_bunnyThumbCtrl.text.trim().isEmpty) {
        _bunnyThumbCtrl.text = input;
      }
    }
    setState(() {});
  }

  void _prefill(Recipe recipe) {
    if (_didPrefill) return;
    _didPrefill = true;
    _nameCtrl.text = recipe.name;
    _prepTimeCtrl.text = recipe.prepTimeMinutes.toString();
    _servingsCtrl.text = recipe.servings.toString();
    _bunnyCtrl.text = recipe.bunnyVideoId ?? recipe.youtubeVideoId ?? '';
    _bunnyThumbCtrl.text = recipe.thumbnailUrl ?? '';
    _featuredDateCtrl.text = recipe.featuredDate ?? '';
    _imageUrlCtrl.text = recipe.imageUrl;
    _selectedCategoryId = recipe.category;
    _difficulty = recipe.difficulty;

    _ingredientRows.clear();
    for (final ing in recipe.ingredients) {
      final row = _IngredientRow();
      row.nameCtrl.text = ing.name;
      row.qtyCtrl.text = ing.metricAmount.toString();
      row.unit = ing.metricUnit;
      _ingredientRows.add(row);
    }
    if (_ingredientRows.isEmpty) {
      _ingredientRows.add(_IngredientRow());
    }

    _stepCtrls.clear();
    for (final step in recipe.steps) {
      _stepCtrls.add(TextEditingController(text: step));
    }
    if (_stepCtrls.isEmpty) {
      _stepCtrls.add(TextEditingController());
    }

    final n = recipe.nutrition;
    _caloriesCtrl.text = n.calories > 0 ? n.calories.toString() : '';
    _proteinCtrl.text = n.protein > 0 ? n.protein.toString() : '';
    _carbsCtrl.text = n.carbs > 0 ? n.carbs.toString() : '';
    _fatCtrl.text = n.fat > 0 ? n.fat.toString() : '';
    _sugarCtrl.text = n.sugar > 0 ? n.sugar.toString() : '';
    _fiberCtrl.text = n.fiber > 0 ? n.fiber.toString() : '';
    _sodiumCtrl.text = n.sodium > 0 ? n.sodium.toString() : '';
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _prepTimeCtrl.dispose();
    _servingsCtrl.dispose();
    _bunnyCtrl.dispose();
    _bunnyThumbCtrl.dispose();
    _featuredDateCtrl.dispose();
    _imageUrlCtrl.dispose();
    _caloriesCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
    _sugarCtrl.dispose();
    _fiberCtrl.dispose();
    _sodiumCtrl.dispose();
    for (final row in _ingredientRows) {
      row.dispose();
    }
    for (final ctrl in _stepCtrls) {
      ctrl.dispose();
    }
    super.dispose();
  }

  // ── Ingredient helpers ────────────────────────────────────────────────────

  void _addIngredientRow() {
    setState(() => _ingredientRows.add(_IngredientRow()));
  }

  void _removeIngredientRow(int index) {
    final row = _ingredientRows.removeAt(index);
    row.dispose();
    setState(() {});
  }

  // ── Step helpers ──────────────────────────────────────────────────────────

  void _addStepRow() {
    setState(() => _stepCtrls.add(TextEditingController()));
  }

  void _removeStepRow(int index) {
    final ctrl = _stepCtrls.removeAt(index);
    ctrl.dispose();
    setState(() {});
  }

  // ── Save ───────────────────────────────────────────────────────────────────
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (!isDeviceOnline(ref)) {
      showAppSnackBar(context, 'Connect to the internet to do this', type: AppSnackBarType.info);
      return;
    }

    // Parse Bunny Stream link or bare ID
    final bunnyRaw = _bunnyCtrl.text.trim();
    String? bunnyVideoId;
    if (bunnyRaw.isNotEmpty) {
      bunnyVideoId = parseBunnyVideoId(bunnyRaw);
      if (bunnyVideoId == null) {
        _showError('Invalid Bunny link or video ID');
        return;
      }
    }

    final bunnyThumbRaw = _bunnyThumbCtrl.text.trim();
    final thumbnailUrl = bunnyThumbRaw.isNotEmpty ? bunnyThumbRaw : null;

    // Build ingredients list
    final ingredients = <Ingredient>[];
    for (final row in _ingredientRows) {
      final name = row.nameCtrl.text.trim();
      if (name.isEmpty) continue;
      final qty = double.tryParse(row.qtyCtrl.text.trim()) ?? 0.0;
      final (usQty, usUnit) = _toUs(qty, row.unit);
      ingredients.add(Ingredient(
        name: name,
        metricAmount: qty,
        metricUnit: row.unit,
        usAmount: double.parse(usQty.toStringAsFixed(4)),
        usUnit: usUnit,
      ));
    }

    // Build steps list
    final steps = _stepCtrls
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    // Build nutrition
    double parseDouble(TextEditingController ctrl) =>
        double.tryParse(ctrl.text.trim()) ?? 0.0;

    final nutrition = Nutrition(
      calories: int.tryParse(_caloriesCtrl.text.trim()) ?? 0,
      protein: parseDouble(_proteinCtrl),
      carbs: parseDouble(_carbsCtrl),
      fat: parseDouble(_fatCtrl),
      sugar: parseDouble(_sugarCtrl),
      fiber: parseDouble(_fiberCtrl),
      sodium: parseDouble(_sodiumCtrl),
    );

    final categoriesAsync = ref.read(categoriesProvider);
    final categories = categoriesAsync.valueOrNull ?? [];
    final categoryId = _selectedCategoryId ??
        (categories.isNotEmpty ? categories.first.id : null);

    if (categoryId == null) {
      showAppSnackBar(
        context,
        'Please create categories first in Profile > Admin',
        type: AppSnackBarType.error,
      );
      return;
    }

    final featuredDateRaw = _featuredDateCtrl.text.trim();
    if (featuredDateRaw.isNotEmpty) {
      final existingFeatured = await ref
          .read(recipeRepositoryProvider)
          .getRecipeByFeaturedDate(featuredDateRaw, excludeRecipeId: widget.recipeId);
      if (existingFeatured != null && mounted) {
        final replaceConfirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.surfaceWhite,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text('Replace Recipe of the Day?', style: AppTypography.titleMedium),
            content: Text(
              'Recipe "${existingFeatured.name}" is already featured on $featuredDateRaw. Do you want to replace it?',
              style: AppTypography.bodyMedium,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.sagePrimary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Replace'),
              ),
            ],
          ),
        );

        if (replaceConfirmed != true) return;
        await ref.read(recipeRepositoryProvider).clearFeaturedDate(existingFeatured.id);
      }
    }

    final recipe = Recipe(
      id: widget.recipeId ?? '',
      name: _nameCtrl.text.trim(),
      category: categoryId,
      prepTimeMinutes: int.parse(_prepTimeCtrl.text.trim()),
      difficulty: _difficulty,
      imageUrl: _imageUrlCtrl.text.trim(),
      thumbnailUrl: thumbnailUrl,
      videoUrl: '',
      bunnyVideoId: bunnyVideoId,
      ingredients: ingredients,
      steps: steps,
      servings: int.parse(_servingsCtrl.text.trim()),
      nutrition: nutrition,
      featuredDate: featuredDateRaw.isNotEmpty ? featuredDateRaw : null,
    );

    setState(() => _isSaving = true);
    try {
      if (widget.recipeId != null) {
        await ref.read(recipeRepositoryProvider).updateRecipe(recipe);
      } else {
        await ref.read(recipeRepositoryProvider).addRecipe(recipe);
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        widget.recipeId != null
            ? 'Recipe updated successfully!'
            : 'Recipe added successfully!',
        type: AppSnackBarType.success,
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) _showError('Failed to save recipe: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String msg) {
    showAppSnackBar(context, msg, type: AppSnackBarType.error);
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (widget.recipeId != null && !_didPrefill) {
      final recipe = ref.watch(recipeByIdProvider(widget.recipeId!));
      if (recipe != null) {
        _prefill(recipe);
      }
    }

    final categoriesAsync = ref.watch(categoriesProvider);
    final categories = categoriesAsync.valueOrNull ?? [];

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: Text(widget.recipeId != null ? 'Edit Recipe' : 'Add New Recipe'),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppConstants.screenPadding),
          child: ResponsiveContent(
            child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Name ───────────────────────────────────────────────────
                _SectionLabel('Recipe Name *'),
                _Field(
                  controller: _nameCtrl,
                  hint: 'e.g. Mango Passionfruit Smoothie',
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                ),

                _gap(),

                // ── Category Dropdown ─────────────────────────────────────
                _SectionLabel('Category *'),
                _buildCategoryDropdown(categories),

                _gap(),

                // ── Prep Time & Servings Row ─────────────────────────────
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SectionLabel('Prep Time (min) *'),
                          _Field(
                            controller: _prepTimeCtrl,
                            hint: '5',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly
                            ],
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Required'
                                : null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SectionLabel('Servings *'),
                          _Field(
                            controller: _servingsCtrl,
                            hint: '1',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly
                            ],
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Required'
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                _gap(),

                // ── Difficulty ──────────────────────────────────────────────
                _SectionLabel('Difficulty'),
                _buildDifficultySelector(),

                _gap(),

                // ── Bunny video link ───────────────────────────────────────
                _SectionLabel('Bunny video link'),
                _Field(
                  controller: _bunnyCtrl,
                  hint: 'Paste Bunny video link or video ID',
                  keyboardType: TextInputType.url,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    if (parseBunnyVideoId(v.trim()) == null) {
                      return 'Invalid Bunny link or video ID';
                    }
                    return null;
                  },
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: Text(
                    'Accepts HLS link (.m3u8), direct play link, thumbnail link, or the video ID',
                    style: AppTypography.bodySmall,
                  ),
                ),

                _gap(),

                // ── Bunny thumbnail link ───────────────────────────────────
                _SectionLabel('Bunny thumbnail link (optional)'),
                _Field(
                  controller: _bunnyThumbCtrl,
                  hint: 'Paste Thumbnail URL from Bunny (optional)',
                  keyboardType: TextInputType.url,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final trimmed = v.trim();
                    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
                      return 'Please enter a valid https image link';
                    }
                    return null;
                  },
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: Text(
                    'Use this if you picked a custom thumbnail in Bunny',
                    style: AppTypography.bodySmall,
                  ),
                ),

                _buildBunnyPreview(),

                _gap(),

                // ── Featured Date (Recipe of the Day) ────────────────────────
                _SectionLabel('Feature as Recipe of the Day (optional)'),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () async {
                          final defaultDay =
                              DateTime.tryParse(recipeDayKeyFor(DateTime.now())) ??
                                  DateTime.now();
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _featuredDateCtrl.text.isNotEmpty
                                ? DateTime.tryParse(_featuredDateCtrl.text) ??
                                    defaultDay
                                : defaultDay,
                            firstDate: DateTime(2025),
                            lastDate: DateTime(2030),
                          );
                          if (picked != null) {
                            final formatted =
                                "${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
                            setState(() => _featuredDateCtrl.text = formatted);
                          }
                        },
                        child: AbsorbPointer(
                          child: _Field(
                            controller: _featuredDateCtrl,
                            hint: 'Select Date (yyyy-MM-dd)',
                          ),
                        ),
                      ),
                    ),
                    if (_featuredDateCtrl.text.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => setState(() => _featuredDateCtrl.clear()),
                        child: const Text('Clear', style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Shows from 7:00 PM (Pakistan) on this date, for 24 hours',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),

                _gap(),

                // ── Image URL ──────────────────────────────────────────────
                _SectionLabel('Image URL (optional)'),
                _Field(
                  controller: _imageUrlCtrl,
                  hint: 'https://…',
                  keyboardType: TextInputType.url,
                ),

                _gap(),

                // ── Ingredients ────────────────────────────────────────────
                _DividerLabel('Ingredients'),
                ..._buildIngredientRows(),
                const SizedBox(height: 10),
                _AddRowButton(
                  label: 'Add ingredient',
                  onTap: _addIngredientRow,
                ),

                _gap(),

                // ── Nutrition ──────────────────────────────────────────────
                _DividerLabel('Nutrition Facts (optional, per serving)'),
                _buildNutritionSection(),

                _gap(),

                // ── Steps / Instructions ───────────────────────────────────
                _DividerLabel('Instructions'),
                ..._buildStepRows(),
                const SizedBox(height: 10),
                _AddRowButton(
                  label: 'Add step',
                  onTap: _addStepRow,
                ),

                const SizedBox(height: 32),

                // ── Save button ────────────────────────────────────────────
                _SaveButton(isSaving: _isSaving, onTap: _isSaving ? null : _save),

                const SizedBox(height: 24),
              ],
            ),
          ),
          ),
        ),
      ),
    );
  }

  Widget _buildBunnyPreview() {
    final input = _bunnyCtrl.text.trim();
    final customThumb = _bunnyThumbCtrl.text.trim();

    final id = parseBunnyVideoId(input);
    final previewUrl = customThumb.isNotEmpty
        ? customThumb
        : (id != null ? bunnyThumbnailUrl(id) : null);

    if (previewUrl == null) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.sagePrimary),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              previewUrl,
              width: 160,
              height: 90,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  width: 160,
                  height: 90,
                  color: Colors.amber.shade50,
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.warning_amber_rounded,
                          color: Colors.amber, size: 20),
                      const SizedBox(height: 4),
                      Text(
                        'Could not load preview, check the link',
                        style: AppTypography.bodySmall.copyWith(
                          fontSize: 10,
                          color: Colors.amber.shade900,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.check_circle_rounded,
                        color: AppColors.sagePrimary, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Video found',
                      style: AppTypography.titleSmall
                          .copyWith(color: AppColors.sagePrimary),
                    ),
                  ],
                ),
                if (id != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'ID: $id',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Ingredient rows builder ───────────────────────────────────────────────

  List<Widget> _buildIngredientRows() {
    if (_ingredientRows.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            'No ingredients yet. Tap "Add ingredient" to begin.',
            style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted),
          ),
        ),
      ];
    }

    return List.generate(_ingredientRows.length, (i) {
      final row = _ingredientRows[i];
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: BorderRadius.circular(AppConstants.cardRadius),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: row.nameCtrl,
                      style: AppTypography.bodyMedium,
                      decoration: _inlineDecoration('Ingredient name'),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter a name'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      onTap: () => _removeIngredientRow(i),
                      borderRadius: BorderRadius.circular(10),
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(Icons.close_rounded,
                            size: 18, color: Colors.red),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  SizedBox(
                    width: 100,
                    child: TextFormField(
                      controller: row.qtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d*')),
                      ],
                      style: AppTypography.bodyMedium,
                      decoration: _inlineDecoration('Qty (e.g. 150)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: row.unit,
                      style: AppTypography.bodyMedium,
                      decoration: _inlineDecoration('Unit'),
                      items: _metricUnits
                          .map((u) => DropdownMenuItem(
                                value: u,
                                child: Text(u),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => row.unit = val);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }

  // ── Step rows builder ─────────────────────────────────────────────────────

  List<Widget> _buildStepRows() {
    return List.generate(_stepCtrls.length, (i) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: AppColors.sagePrimary,
              child: Text(
                '${i + 1}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: _stepCtrls[i],
                maxLines: 2,
                style: AppTypography.bodyMedium,
                decoration: _inlineDecoration('Step ${i + 1} instruction…'),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded,
                  size: 20, color: Colors.red),
              onPressed: () => _removeStepRow(i),
            ),
          ],
        ),
      );
    });
  }

  // ── Category Dropdown Builder ─────────────────────────────────────────────

  Widget _buildCategoryDropdown(List<CategoryModel> categories) {
    if (categories.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Text('No categories found. Create one in Profile > Admin.',
            style: AppTypography.bodySmall.copyWith(color: Colors.red)),
      );
    }

    final selected = _selectedCategoryId ?? categories.first.id;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: categories.any((c) => c.id == selected) ? selected : categories.first.id,
          isExpanded: true,
          style: AppTypography.bodyLarge,
          items: categories
              .map((c) => DropdownMenuItem(
                    value: c.id,
                    child: Text('${c.emoji}  ${c.name}'),
                  ))
              .toList(),
          onChanged: (val) => setState(() => _selectedCategoryId = val),
        ),
      ),
    );
  }

  // ── Difficulty Selector ───────────────────────────────────────────────────

  Widget _buildDifficultySelector() {
    return Row(
      children: RecipeDifficulty.values.map((d) {
        final isSelected = _difficulty == d;
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _difficulty = d),
            child: Container(
              margin: EdgeInsets.only(
                  right: d == RecipeDifficulty.easy ? 8 : 0),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.sagePrimary : AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? AppColors.sagePrimary : AppColors.borderLight,
                ),
              ),
              child: Center(
                child: Text(
                  d.label,
                  style: AppTypography.labelLarge.copyWith(
                    color: isSelected ? Colors.white : AppColors.darkForestGreen,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Nutrition Section ─────────────────────────────────────────────────────

  Widget _buildNutritionSection() {
    Widget nutField(String label, TextEditingController ctrl) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: TextFormField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
            style: AppTypography.bodyMedium,
            decoration: _inlineDecoration(label),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            nutField('Calories (kcal)', _caloriesCtrl),
            nutField('Protein (g)', _proteinCtrl),
          ],
        ),
        Row(
          children: [
            nutField('Carbs (g)', _carbsCtrl),
            nutField('Fat (g)', _fatCtrl),
          ],
        ),
        Row(
          children: [
            nutField('Sugar (g)', _sugarCtrl),
            nutField('Fiber (g)', _fiberCtrl),
          ],
        ),
        Row(
          children: [
            nutField('Sodium (mg)', _sodiumCtrl),
            const Spacer(),
          ],
        ),
      ],
    );
  }

  // ── Form helpers ──────────────────────────────────────────────────────────

  InputDecoration _inlineDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTypography.bodySmall.copyWith(color: AppColors.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderLight),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderLight),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.sagePrimary, width: 1.5),
      ),
    );
  }

  Widget _gap() => const SizedBox(height: 18);
}

// ---------------------------------------------------------------------------
// Custom form widgets
// ---------------------------------------------------------------------------

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: AppTypography.labelLarge.copyWith(color: AppColors.darkForestGreen),
      ),
    );
  }
}

class _DividerLabel extends StatelessWidget {
  final String text;
  const _DividerLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.titleSmall.copyWith(
                color: AppColors.sagePrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(child: Divider(color: AppColors.borderLight)),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;

  const _Field({
    required this.controller,
    required this.hint,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: AppTypography.bodyLarge,
      validator: validator,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTypography.bodyMedium.copyWith(color: AppColors.textMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.sagePrimary, width: 1.5),
        ),
      ),
    );
  }
}

class _AddRowButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _AddRowButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.add_rounded, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.sagePrimary,
        side: const BorderSide(color: AppColors.sagePrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  final bool isSaving;
  final VoidCallback? onTap;

  const _SaveButton({required this.isSaving, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.sagePrimary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: isSaving
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Text(
                'Save Recipe',
                style: AppTypography.labelLarge.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }
}
