import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/category_repository.dart';
import '../../data/recipe_repository.dart';
import '../../models/category.dart';
import '../../models/ingredient.dart';
import '../../models/nutrition.dart';
import '../../models/recipe.dart';

// ---------------------------------------------------------------------------
// YouTube URL parser
// Accepts: watch?v=ID, youtu.be/ID, shorts/ID, embed/ID or bare 11-char ID
// Returns the video ID, or null if invalid.
// ---------------------------------------------------------------------------
String? _parseYouTubeId(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  final uri = Uri.tryParse(trimmed);
  if (uri != null && uri.hasAuthority) {
    final host = uri.host.replaceFirst('www.', '');
    if (host == 'youtu.be') {
      final id = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '';
      return _validId(id);
    }
    if (host == 'youtube.com') {
      if (uri.queryParameters.containsKey('v')) {
        return _validId(uri.queryParameters['v']!);
      }
      final segments = uri.pathSegments;
      if (segments.length >= 2 &&
          (segments[0] == 'shorts' || segments[0] == 'embed')) {
        return _validId(segments[1]);
      }
    }
  }
  return _validId(trimmed);
}

String? _validId(String id) {
  final clean = id.trim();
  if (RegExp(r'^[A-Za-z0-9_\-]{11}$').hasMatch(clean)) return clean;
  return null;
}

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
  const AddRecipeScreen({super.key});

  @override
  ConsumerState<AddRecipeScreen> createState() => _AddRecipeScreenState();
}

class _AddRecipeScreenState extends ConsumerState<AddRecipeScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;

  // ── Basic field controllers ────────────────────────────────────────────────
  final _nameCtrl = TextEditingController();
  final _prepTimeCtrl = TextEditingController();
  final _servingsCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController();
  final _youtubeCtrl = TextEditingController();
  final _imageUrlCtrl = TextEditingController();
  final _equipmentCtrl = TextEditingController();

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
  void dispose() {
    _nameCtrl.dispose();
    _prepTimeCtrl.dispose();
    _servingsCtrl.dispose();
    _tagsCtrl.dispose();
    _youtubeCtrl.dispose();
    _imageUrlCtrl.dispose();
    _equipmentCtrl.dispose();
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

    // Parse YouTube link
    final youtubeRaw = _youtubeCtrl.text.trim();
    String? youtubeId;
    if (youtubeRaw.isNotEmpty) {
      youtubeId = _parseYouTubeId(youtubeRaw);
      if (youtubeId == null) {
        _showError('Invalid YouTube link. Paste a valid YouTube URL or video ID.');
        return;
      }
    }

    // Parse comma-separated fields
    List<String> _splitComma(String raw) =>
        raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

    final tags = _splitComma(_tagsCtrl.text);
    final equipment = _splitComma(_equipmentCtrl.text);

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

    // Build nutrition (treat empty fields as 0)
    double _parseDouble(TextEditingController ctrl) =>
        double.tryParse(ctrl.text.trim()) ?? 0.0;

    final nutrition = Nutrition(
      calories: int.tryParse(_caloriesCtrl.text.trim()) ?? 0,
      protein: _parseDouble(_proteinCtrl),
      carbs: _parseDouble(_carbsCtrl),
      fat: _parseDouble(_fatCtrl),
      sugar: _parseDouble(_sugarCtrl),
      fiber: _parseDouble(_fiberCtrl),
      sodium: _parseDouble(_sodiumCtrl),
    );

    final categoriesAsync = ref.read(categoriesProvider);
    final categories = categoriesAsync.valueOrNull ?? [];
    final categoryId = _selectedCategoryId ??
        (categories.isNotEmpty ? categories.first.id : null);

    if (categoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please create categories first in Profile > Admin'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final recipe = Recipe(
      id: '',
      name: _nameCtrl.text.trim(),
      category: categoryId,
      prepTimeMinutes: int.parse(_prepTimeCtrl.text.trim()),
      difficulty: _difficulty,
      imageUrl: _imageUrlCtrl.text.trim(),
      videoUrl: '',
      youtubeVideoId: youtubeId,
      tags: tags,
      ingredients: ingredients,
      equipment: equipment,
      steps: steps,
      servings: int.parse(_servingsCtrl.text.trim()),
      nutrition: nutrition,
    );

    setState(() => _isSaving = true);
    try {
      await ref.read(recipeRepositoryProvider).addRecipe(recipe);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Recipe "${recipe.name}" saved!'),
          backgroundColor: AppColors.sagePrimary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) _showError('Failed to save recipe: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: const Text('Add new recipe'),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.screenPadding,
              vertical: 12,
            ),
            children: [
              // ── Name ───────────────────────────────────────────────────────
              _SectionLabel('Recipe name *'),
              _Field(
                controller: _nameCtrl,
                hint: 'e.g. Mango Lassi',
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name is required' : null,
              ),

              _gap(),

              // ── Category ───────────────────────────────────────────────────
              _SectionLabel('Category *'),
              if (ref.watch(categoriesProvider).valueOrNull?.isEmpty ?? true)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Text(
                    'Create categories first in Profile > Admin',
                    style: AppTypography.bodySmall
                        .copyWith(color: AppColors.textSecondary),
                  ),
                )
              else ...[
                Builder(builder: (context) {
                  final categories =
                      ref.watch(categoriesProvider).valueOrNull ?? [];
                  final currentVal = (_selectedCategoryId != null &&
                          categories.any((c) => c.id == _selectedCategoryId))
                      ? _selectedCategoryId!
                      : categories.first.id;

                  return _DropdownField<String>(
                    value: currentVal,
                    items: categories.map((c) => c.id).toList(),
                    labelOf: (id) {
                      final cat = categories.firstWhere(
                        (c) => c.id == id,
                        orElse: () => CategoryModel.fallback(id),
                      );
                      return '${cat.emoji} ${cat.name}';
                    },
                    onChanged: (v) => setState(() => _selectedCategoryId = v),
                  );
                }),
              ],

              _gap(),

              // ── Prep time ──────────────────────────────────────────────────
              _SectionLabel('Prep time (minutes) *'),
              _Field(
                controller: _prepTimeCtrl,
                hint: 'e.g. 10',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Required';
                  final n = int.tryParse(v.trim());
                  if (n == null || n <= 0) return 'Enter a positive number';
                  return null;
                },
              ),

              _gap(),

              // ── Difficulty ─────────────────────────────────────────────────
              _SectionLabel('Difficulty'),
              _DropdownField<RecipeDifficulty>(
                value: _difficulty,
                items: RecipeDifficulty.values,
                labelOf: (d) => d.label,
                onChanged: (v) => setState(() => _difficulty = v!),
              ),

              _gap(),

              // ── Servings ───────────────────────────────────────────────────
              _SectionLabel('Servings *'),
              _Field(
                controller: _servingsCtrl,
                hint: 'e.g. 2',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Required';
                  final n = int.tryParse(v.trim());
                  if (n == null || n <= 0) return 'Enter a positive number';
                  return null;
                },
              ),

              _gap(),

              // ── Tags ───────────────────────────────────────────────────────
              _SectionLabel('Tags (comma separated)'),
              _Field(
                controller: _tagsCtrl,
                hint: 'e.g. Quick Prep, Vegan, Kid Friendly',
              ),

              _gap(),

              // ── YouTube link ───────────────────────────────────────────────
              _SectionLabel('YouTube link'),
              _Field(
                controller: _youtubeCtrl,
                hint: 'Paste any YouTube URL or video ID',
                keyboardType: TextInputType.url,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  if (_parseYouTubeId(v.trim()) == null) {
                    return 'Invalid YouTube link';
                  }
                  return null;
                },
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 4),
                child: Text(
                  'Accepts: watch?v=, youtu.be/, shorts/, embed/ or bare 11-char ID',
                  style: AppTypography.bodySmall,
                ),
              ),

              _gap(),

              // ── Image URL ──────────────────────────────────────────────────
              _SectionLabel('Image URL (optional)'),
              _Field(
                controller: _imageUrlCtrl,
                hint: 'https://…',
                keyboardType: TextInputType.url,
              ),

              _gap(),

              // ── Equipment ──────────────────────────────────────────────────
              _SectionLabel('Equipment (comma separated)'),
              _Field(
                controller: _equipmentCtrl,
                hint: 'e.g. Blender, Measuring Cups',
              ),

              _gap(),

              // ── Ingredients ────────────────────────────────────────────────
              _DividerLabel('Ingredients'),
              ..._buildIngredientRows(),
              const SizedBox(height: 10),
              _AddRowButton(
                label: 'Add ingredient',
                onTap: _addIngredientRow,
              ),

              _gap(),

              // ── Nutrition ──────────────────────────────────────────────────
              _DividerLabel('Nutrition Facts (optional, per serving)'),
              _buildNutritionSection(),

              _gap(),

              // ── Steps / Instructions ───────────────────────────────────────
              _DividerLabel('Instructions'),
              ..._buildStepRows(),
              const SizedBox(height: 10),
              _AddRowButton(
                label: 'Add step',
                onTap: _addStepRow,
              ),

              const SizedBox(height: 32),

              // ── Save button ────────────────────────────────────────────────
              _SaveButton(isSaving: _isSaving, onTap: _isSaving ? null : _save),

              const SizedBox(height: 24),
            ],
          ),
        ),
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
              // Name row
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
                  // Remove button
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
              // Quantity + Unit row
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
                      decoration: _inlineDecoration('Quantity'),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Required';
                        final n = double.tryParse(v.trim());
                        if (n == null || n <= 0) return '> 0';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatefulBuilder(
                      builder: (context, setLocal) {
                        return DropdownButtonFormField<String>(
                          value: row.unit,
                          style: AppTypography.bodyMedium,
                          dropdownColor: AppColors.surfaceWhite,
                          decoration: _inlineDecoration('Unit'),
                          items: _metricUnits
                              .map((u) => DropdownMenuItem(
                                    value: u,
                                    child: Text(u),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setLocal(() => row.unit = v);
                            }
                          },
                        );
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

  // ── Nutrition section builder ─────────────────────────────────────────────

  Widget _buildNutritionSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        children: [
          // Row 1: Calories (full width, prominent)
          _NutritionField(
            controller: _caloriesCtrl,
            label: 'Calories (kcal)',
            hint: 'e.g. 320',
            isInteger: true,
          ),
          const SizedBox(height: 10),
          // Row 2: Protein + Carbs
          Row(
            children: [
              Expanded(
                child: _NutritionField(
                  controller: _proteinCtrl,
                  label: 'Protein (g)',
                  hint: '0',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _NutritionField(
                  controller: _carbsCtrl,
                  label: 'Carbs (g)',
                  hint: '0',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Row 3: Fat + Sugar
          Row(
            children: [
              Expanded(
                child: _NutritionField(
                  controller: _fatCtrl,
                  label: 'Fat (g)',
                  hint: '0',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _NutritionField(
                  controller: _sugarCtrl,
                  label: 'Sugar (g)',
                  hint: '0',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Row 4: Fiber + Sodium
          Row(
            children: [
              Expanded(
                child: _NutritionField(
                  controller: _fiberCtrl,
                  label: 'Fiber (g)',
                  hint: '0',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _NutritionField(
                  controller: _sodiumCtrl,
                  label: 'Sodium (mg)',
                  hint: '0',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Step rows builder ─────────────────────────────────────────────────────

  List<Widget> _buildStepRows() {
    if (_stepCtrls.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            'No steps yet. Tap "Add step" to begin.',
            style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted),
          ),
        ),
      ];
    }

    return List.generate(_stepCtrls.length, (i) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Step number badge
            Container(
              margin: const EdgeInsets.only(top: 14),
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                color: AppColors.lightGreenChip,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '${i + 1}',
                  style: AppTypography.labelSmall.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkForestGreen,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: _stepCtrls[i],
                maxLines: 3,
                minLines: 2,
                style: AppTypography.bodyMedium,
                decoration: InputDecoration(
                  hintText: 'Describe step ${i + 1}…',
                  hintStyle: AppTypography.bodyMedium
                      .copyWith(color: AppColors.textMuted),
                  filled: true,
                  fillColor: AppColors.surfaceWhite,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(AppConstants.cardRadius),
                    borderSide:
                        const BorderSide(color: AppColors.borderLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(AppConstants.cardRadius),
                    borderSide:
                        const BorderSide(color: AppColors.borderLight),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(AppConstants.cardRadius),
                    borderSide: const BorderSide(
                        color: AppColors.sagePrimary, width: 1.5),
                  ),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter a step' : null,
              ),
            ),
            const SizedBox(width: 6),
            // Remove button
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Material(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  onTap: () => _removeStepRow(i),
                  borderRadius: BorderRadius.circular(10),
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.close_rounded,
                        size: 18, color: Colors.red),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

// ===========================================================================
// Private helper widgets
// ===========================================================================

Widget _gap() => const SizedBox(height: 20);

InputDecoration _inlineDecoration(String hint) {
  return InputDecoration(
    hintText: hint,
    hintStyle: AppTypography.bodySmall.copyWith(color: AppColors.textMuted),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.borderLight),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.borderLight),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.sagePrimary, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Colors.red),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Colors.red, width: 1.5),
    ),
  );
}

// ── Section label ──────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: AppTypography.labelLarge),
    );
  }
}

// ── Divider with label for major sections ─────────────────────────────────

class _DividerLabel extends StatelessWidget {
  const _DividerLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(child: Container(height: 1, color: AppColors.borderLight)),
          const SizedBox(width: 10),
          Text(
            text,
            style: AppTypography.labelMedium.copyWith(
              color: AppColors.sageDark,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1, color: AppColors.borderLight)),
        ],
      ),
    );
  }
}

// ── Add Row Button ────────────────────────────────────────────────────────

class _AddRowButton extends StatelessWidget {
  const _AddRowButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(
            color: AppColors.sagePrimary,
            width: 1.5,
          ),
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          color: AppColors.lightGreenChip.withAlpha(80),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add_circle_outline_rounded,
                size: 18, color: AppColors.sagePrimary),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTypography.labelMedium.copyWith(
                color: AppColors.sagePrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Text field ────────────────────────────────────────────────────────────

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    this.hint,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final FormFieldValidator<String>? validator;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      maxLines: maxLines,
      validator: validator,
      style: AppTypography.bodyLarge,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTypography.bodyMedium,
        filled: true,
        fillColor: AppColors.surfaceWhite,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          borderSide:
              const BorderSide(color: AppColors.sagePrimary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          borderSide: const BorderSide(color: Colors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
      ),
    );
  }
}

// ── Dropdown ─────────────────────────────────────────────────────────────

class _DropdownField<T> extends StatelessWidget {
  const _DropdownField({
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
  });

  final T value;
  final List<T> items;
  final String Function(T) labelOf;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      value: value,
      onChanged: onChanged,
      style: AppTypography.bodyLarge,
      dropdownColor: AppColors.surfaceWhite,
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.surfaceWhite,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          borderSide:
              const BorderSide(color: AppColors.sagePrimary, width: 1.5),
        ),
      ),
      items: items
          .map((item) => DropdownMenuItem<T>(
                value: item,
                child: Text(labelOf(item)),
              ))
          .toList(),
    );
  }
}

// ── Nutrition field (compact, label above) ────────────────────────────────

class _NutritionField extends StatelessWidget {
  const _NutritionField({
    required this.controller,
    required this.label,
    this.hint = '0',
    this.isInteger = false,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final bool isInteger;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.labelSmall.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 4),
        TextFormField(
          controller: controller,
          keyboardType: isInteger
              ? TextInputType.number
              : const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: isInteger
              ? [FilteringTextInputFormatter.digitsOnly]
              : [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
          style: AppTypography.bodyMedium,
          decoration: _inlineDecoration(hint),
        ),
      ],
    );
  }
}

// ── Save button ───────────────────────────────────────────────────────────

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.isSaving, required this.onTap});
  final bool isSaving;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSaving ? AppColors.sageLight : AppColors.sagePrimary,
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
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
                'Save recipe',
                style: AppTypography.labelLarge
                    .copyWith(color: AppColors.surfaceWhite),
              ),
      ),
    );
  }
}
