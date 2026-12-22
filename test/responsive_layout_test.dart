import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:snap_recipe/core/navigation/main_shell_scaffold.dart';
import 'package:snap_recipe/core/theme/app_theme.dart';
import 'package:snap_recipe/core/utils/responsive.dart';
import 'package:snap_recipe/core/widgets/app_bottom_nav.dart';
import 'package:snap_recipe/data/category_repository.dart';
import 'package:snap_recipe/data/network_provider.dart';
import 'package:snap_recipe/data/recipes_provider.dart';
import 'package:snap_recipe/data/review_repository.dart';
import 'package:snap_recipe/features/admin/add_recipe_screen.dart';
import 'package:snap_recipe/features/admin/manage_categories_screen.dart';
import 'package:snap_recipe/features/auth/admin_provider.dart';
import 'package:snap_recipe/features/auth/auth_service.dart';
import 'package:snap_recipe/features/auth/email_sign_in_screen.dart';
import 'package:snap_recipe/features/auth/email_sign_up_screen.dart';
import 'package:snap_recipe/features/categories/categories_screen.dart';
import 'package:snap_recipe/features/grocery/grocery_screen.dart';
import 'package:snap_recipe/features/home/home_screen.dart';
import 'package:snap_recipe/features/my_notes/my_notes_screen.dart';
import 'package:snap_recipe/features/perfect_match/perfect_match_results_screen.dart';
import 'package:snap_recipe/features/perfect_match/perfect_match_screen.dart';
import 'package:snap_recipe/features/profile/profile_screen.dart';
import 'package:snap_recipe/features/recipe_detail/recipe_detail_screen.dart';
import 'package:snap_recipe/features/recipe_detail/recipe_reviews_screen.dart';
import 'package:snap_recipe/features/recipe_detail/widgets/review_sheet.dart';
import 'package:snap_recipe/features/recipe_detail/widgets/save_to_cookbook_bottom_sheet.dart';
import 'package:snap_recipe/features/recipes/recipes_screen.dart';
import 'package:snap_recipe/features/reels/reels_screen.dart';
import 'package:snap_recipe/features/saved/cookbook_detail_screen.dart';
import 'package:snap_recipe/features/saved/saved_screen.dart';
import 'package:snap_recipe/features/videos/videos_screen.dart';
import 'package:snap_recipe/models/category.dart';
import 'package:snap_recipe/models/cookbook.dart';
import 'package:snap_recipe/models/grocery_item.dart';
import 'package:snap_recipe/models/ingredient.dart';
import 'package:snap_recipe/models/nutrition.dart';
import 'package:snap_recipe/models/recipe.dart';
import 'package:snap_recipe/models/review.dart';

final _sampleCategories = <CategoryModel>[
  CategoryModel(
    id: 'chocolates-and-candy',
    name: 'Chocolates & Candy Confections',
    emoji: '🍫',
    group: 'food',
    order: 1,
    createdAt: DateTime(2025, 1, 1),
  ),
  CategoryModel(
    id: 'smoothie',
    name: 'Ultra Creamy Smoothies & Shakes',
    emoji: '🥤',
    group: 'drinks',
    order: 2,
    createdAt: DateTime(2025, 1, 1),
  ),
  CategoryModel(
    id: 'dessert',
    name: 'Desserts',
    emoji: '🍨',
    group: 'food',
    order: 3,
    createdAt: DateTime(2025, 1, 1),
  ),
  CategoryModel(
    id: 'breakfast',
    name: 'Breakfast',
    emoji: '🥞',
    group: 'food',
    order: 4,
    createdAt: DateTime(2025, 1, 1),
  ),
];

final _sampleRecipes = <Recipe>[
  Recipe(
    id: 'rec-long-1',
    name:
        'Ultra Creamy Triple Chocolate Peanut Butter Cheesecake Smoothie Bowl Deluxe',
    category: 'chocolates-and-candy',
    prepTimeMinutes: 15,
    difficulty: RecipeDifficulty.easy,
    imageUrl: '',
    videoUrl: '',
    bunnyVideoId: '11111111-1111-1111-1111-111111111111',
    ingredients: const [
      Ingredient(
        name: 'Organic Extra Creamy Unsweetened Dark Chocolate Hazelnut Spread',
        metricAmount: 150,
        metricUnit: 'g',
        usAmount: 0.6,
        usUnit: 'cup',
      ),
      Ingredient(
        name: 'Frozen Ripe Banana',
        metricAmount: 200,
        metricUnit: 'g',
        usAmount: 2,
        usUnit: 'medium',
      ),
      Ingredient(
        name: 'Whole Milk',
        metricAmount: 240,
        metricUnit: 'ml',
        usAmount: 1,
        usUnit: 'cup',
      ),
    ],
    steps: const [
      'Blend all ingredients together until very smooth and velvety.',
      'Pour into a tall chilled glass and top with chocolate shavings.',
    ],
    servings: 2,
    nutrition: const Nutrition(
      calories: 320,
      protein: 10,
      carbs: 42,
      fat: 14,
      sugar: 22,
      fiber: 6,
      sodium: 95,
    ),
    createdAt: DateTime(2025, 1, 1),
  ),
  Recipe(
    id: 'rec-2',
    name: 'Homemade Vanilla Cup Ice Cream With Fresh Strawberries',
    category: 'smoothie',
    prepTimeMinutes: 10,
    difficulty: RecipeDifficulty.medium,
    imageUrl: '',
    videoUrl: '',
    bunnyVideoId: '11111111-1111-1111-1111-111111111111',
    ingredients: const [
      Ingredient(
        name: 'Whole Milk',
        metricAmount: 200,
        metricUnit: 'ml',
        usAmount: 0.8,
        usUnit: 'cup',
      ),
      Ingredient(
        name: 'Fresh Strawberries',
        metricAmount: 120,
        metricUnit: 'g',
        usAmount: 1,
        usUnit: 'cup',
      ),
    ],
    steps: const ['Mix well and chill for 2 hours.'],
    servings: 1,
    nutrition: const Nutrition(
      calories: 210,
      protein: 5,
      carbs: 28,
      fat: 9,
      sugar: 20,
      fiber: 2,
      sodium: 60,
    ),
    createdAt: DateTime(2025, 1, 2),
  ),
  Recipe(
    id: 'rec-3',
    name: 'Quick Berry Yogurt Parfait',
    category: 'breakfast',
    prepTimeMinutes: 5,
    difficulty: RecipeDifficulty.easy,
    imageUrl: '',
    videoUrl: '',
    bunnyVideoId: '11111111-1111-1111-1111-111111111111',
    ingredients: const [
      Ingredient(
        name: 'Greek Yogurt',
        metricAmount: 180,
        metricUnit: 'g',
        usAmount: 0.75,
        usUnit: 'cup',
      ),
    ],
    steps: const ['Layer yogurt and berries in a glass.'],
    servings: 1,
    nutrition: const Nutrition(
      calories: 180,
      protein: 14,
      carbs: 22,
      fat: 4,
      sugar: 12,
      fiber: 3,
      sodium: 55,
    ),
    createdAt: DateTime(2025, 1, 3),
  ),
];

final _sampleReviews = <Review>[
  Review(
    userId: 'u1',
    userName: 'Super Long Reviewer Display Name That Should Ellipsize Cleanly',
    userAvatar: 'strawberry',
    rating: 5,
    comment: 'Absolutely delicious and super easy to make on a busy weeknight!',
    madeIt: true,
    createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
  ),
  Review(
    userId: 'u2',
    userName: 'Home Cook',
    rating: 4,
    comment: 'Really creamy texture.',
    madeIt: false,
    createdAt: DateTime.now().subtract(const Duration(days: 3)),
    updatedAt: DateTime.now().subtract(const Duration(days: 3)),
  ),
];

final _testSizes = <(String, Size)>[
  ('320x568', const Size(320, 568)),
  ('360x640', const Size(360, 640)),
  ('412x915', const Size(412, 915)),
  ('800x1280', const Size(800, 1280)),
];

const _testScales = <double>[1.0, 1.3];

Future<SharedPreferences> _initPrefs() async {
  final favIds = _sampleRecipes.map((r) => r.id).toList();
  final cookbooks = [
    Cookbook(
      id: 'favorites',
      name: 'Favorites',
      recipeIds: favIds,
      createdAt: DateTime(2025, 1, 1),
    ).toMap(),
    Cookbook(
      id: 'custom-1',
      name: 'My Super Favorite Quick Weeknight Family Dessert Collection',
      recipeIds: favIds,
      createdAt: DateTime(2025, 1, 2),
    ).toMap(),
  ];
  final groceryItems = [
    GroceryItem(
      id: 'g1',
      name: 'Organic Extra Creamy Unsweetened Dark Chocolate Hazelnut Spread',
      emoji: '🍫',
      aisle: GroceryAisle.spicesPantry,
      quantity: 2,
      unit: 'jars',
      checked: false,
      addedAt: DateTime(2025, 1, 1),
    ).toMap(),
    GroceryItem(
      id: 'g2',
      name: 'Whole Milk',
      emoji: '🥛',
      aisle: GroceryAisle.dairyEggs,
      quantity: 1,
      unit: 'L',
      checked: true,
      addedAt: DateTime(2025, 1, 2),
    ).toMap(),
  ];
  final notes = {
    'rec-long-1':
        'Added a pinch of sea salt and chilled for 30 minutes before blending for extra creamy texture.',
  };

  SharedPreferences.setMockInitialValues({
    'snap_recipe_has_initialized_defaults': true,
    'snap_recipe_favorite_ids': favIds,
    'snap_recipe_cookbooks': jsonEncode(cookbooks),
    'snap_recipe_notes': jsonEncode(notes),
    'snap_recipe_grocery_list_v1': jsonEncode(groceryItems),
  });
  return SharedPreferences.getInstance();
}

Future<void> _pumpAndAssertNoOverflow(
  WidgetTester tester, {
  required Widget child,
  required SharedPreferences prefs,
  required Size size,
  required double textScale,
  List<Override> extraOverrides = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final errors = <FlutterErrorDetails>[];
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    errors.add(details);
  };

  try {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          recipesProvider.overrideWith((ref) => Stream.value(_sampleRecipes)),
          categoriesProvider
              .overrideWith((ref) => Stream.value(_sampleCategories)),
          isOnlineProvider.overrideWith((ref) => Stream.value(true)),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          isAdminProvider.overrideWithValue(false),
          reviewsProvider
              .overrideWith((ref, id) => Stream.value(_sampleReviews)),
          ratingSummaryProvider.overrideWith(
            (ref, id) => const RatingSummary(averageRating: 4.5, reviewCount: 2),
          ),
          myReviewProvider.overrideWith((ref, id) => null),
          ...extraOverrides,
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, w) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.0,
            maxScaleFactor: kMaxTextScaleFactor,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: w ?? const SizedBox.shrink(),
            ),
          ),
          home: child,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
  } finally {
    FlutterError.onError = originalOnError;
  }

  final overflowErrors = errors
      .where((e) => e.exceptionAsString().contains('overflowed'))
      .toList();
  expect(
    overflowErrors,
    isEmpty,
    reason:
        'Overflow errors at ${size.width.toInt()}x${size.height.toInt()} (scale $textScale):\n'
        '${overflowErrors.map((e) => e.exceptionAsString()).join('\n')}',
  );

  // Also fail on unexpected layout exceptions.
  expect(
    errors,
    isEmpty,
    reason:
        'Flutter errors at ${size.width.toInt()}x${size.height.toInt()} (scale $textScale):\n'
        '${errors.map((e) => e.exceptionAsString()).join('\n')}',
  );
}

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    prefs = await _initPrefs();
  });

  final screens = <(String, Widget Function(), List<Override>)>[
    ('HomeScreen', () => const HomeScreen(), const []),
    ('RecipesScreen', () => const RecipesScreen(), const []),
    ('CategoriesScreen', () => const CategoriesScreen(), const []),
    ('VideosScreen', () => const VideosScreen(), const []),
    ('SavedScreen', () => const SavedScreen(), const []),
    (
      'CookbookDetailScreen',
      () => const CookbookDetailScreen(cookbookId: 'favorites'),
      const [],
    ),
    ('PerfectMatchScreen', () => const PerfectMatchScreen(), const []),
    (
      'PerfectMatchResultsScreen',
      () => const PerfectMatchResultsScreen(selectedKeys: ['whole milk']),
      const [],
    ),
    ('GroceryScreen', () => const GroceryScreen(), const []),
    ('MyNotesScreen', () => const MyNotesScreen(), const []),
    (
      'RecipeDetailScreen',
      () => const RecipeDetailScreen(recipeId: 'rec-long-1'),
      const [],
    ),
    (
      'RecipeReviewsScreen',
      () => const RecipeReviewsScreen(recipeId: 'rec-long-1'),
      const [],
    ),
    ('ProfileScreen (signed out)', () => const ProfileScreen(), const []),
    ('EmailSignInScreen', () => const EmailSignInScreen(), const []),
    ('EmailSignUpScreen', () => const EmailSignUpScreen(), const []),
    ('ManageCategoriesScreen', () => const ManageCategoriesScreen(), const []),
    ('AddRecipeScreen', () => const AddRecipeScreen(), const []),
    (
      'ReviewSheet',
      () => const Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ReviewSheet(recipeId: 'rec-long-1'),
            ),
          ),
      const [],
    ),
    (
      'SaveToCookbookBottomSheet',
      () => const Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: SaveToCookbookBottomSheet(recipeId: 'rec-long-1'),
            ),
          ),
      const [],
    ),
    (
      'ReelsScreen (overlay & long text)',
      () => const ReelsScreen(autoCreateControllers: false),
      [activeTabIndexProvider.overrideWith((ref) => kReelsTabIndex)],
    ),
    (
      'AppBottomNav (5 tabs light)',
      () => Scaffold(
            body: const SizedBox.shrink(),
            bottomNavigationBar: AppBottomNav(
              currentIndex: 0,
              isDark: false,
              onTap: (_) {},
              items: const [
                AppNavItemData(
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home_rounded,
                    label: 'Home'),
                AppNavItemData(
                    icon: Icons.shopping_basket_outlined,
                    activeIcon: Icons.shopping_basket_rounded,
                    label: 'Grocery',
                    badgeCount: 12),
                AppNavItemData(
                    icon: Icons.smart_display_outlined,
                    activeIcon: Icons.smart_display_rounded,
                    label: 'Reels'),
                AppNavItemData(
                    icon: Icons.bookmark_outline_rounded,
                    activeIcon: Icons.bookmark_rounded,
                    label: 'Saved'),
                AppNavItemData(
                    icon: Icons.person_outline_rounded,
                    activeIcon: Icons.person_rounded,
                    label: 'Profile'),
              ],
            ),
          ),
      const [],
    ),
    (
      'AppBottomNav (5 tabs dark / Reels active)',
      () => Scaffold(
            backgroundColor: Colors.black,
            body: const SizedBox.shrink(),
            bottomNavigationBar: AppBottomNav(
              currentIndex: kReelsTabIndex,
              isDark: true,
              onTap: (_) {},
              items: const [
                AppNavItemData(
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home_rounded,
                    label: 'Home'),
                AppNavItemData(
                    icon: Icons.shopping_basket_outlined,
                    activeIcon: Icons.shopping_basket_rounded,
                    label: 'Grocery',
                    badgeCount: 3),
                AppNavItemData(
                    icon: Icons.smart_display_outlined,
                    activeIcon: Icons.smart_display_rounded,
                    label: 'Reels'),
                AppNavItemData(
                    icon: Icons.bookmark_outline_rounded,
                    activeIcon: Icons.bookmark_rounded,
                    label: 'Saved'),
                AppNavItemData(
                    icon: Icons.person_outline_rounded,
                    activeIcon: Icons.person_rounded,
                    label: 'Profile'),
              ],
            ),
          ),
      const [],
    ),
  ];

  for (final (name, builder, extraOverrides) in screens) {
    testWidgets('$name renders cleanly across all sizes & scales',
        (tester) async {
      for (final (sizeLabel, size) in _testSizes) {
        for (final scale in _testScales) {
          await _pumpAndAssertNoOverflow(
            tester,
            child: builder(),
            prefs: prefs,
            size: size,
            textScale: scale,
            extraOverrides: extraOverrides,
          );
          if (name.startsWith('ReelsScreen')) {
            expect(find.text('Show Recipe'), findsWidgets,
                reason:
                    'ReelsScreen overlay should render at $sizeLabel (scale $scale)');
          }
          // Drain any errors label clarity if something fails inside helper
          expect(tester.takeException(), isNull,
              reason: '$name threw exception at $sizeLabel (scale $scale)');
        }
      }
    });
  }
}
