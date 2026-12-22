import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/add_recipe_screen.dart';
import '../../features/admin/manage_categories_screen.dart';
import '../../features/auth/email_sign_in_screen.dart';
import '../../features/auth/email_sign_up_screen.dart';
import '../../features/categories/categories_screen.dart';
import '../../features/grocery/grocery_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/my_notes/my_notes_screen.dart';
import '../../features/perfect_match/perfect_match_results_screen.dart';
import '../../features/perfect_match/perfect_match_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/recipe_detail/recipe_detail_screen.dart';
import '../../features/recipe_detail/recipe_reviews_screen.dart';
import '../../features/recipes/recipes_screen.dart';
import '../../features/reels/reels_screen.dart';
import '../../features/saved/cookbook_detail_screen.dart';
import '../../features/saved/saved_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/videos/videos_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'main_shell_scaffold.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'root');

/// GoRouter configuration for Snap Recipe.
final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
  errorBuilder: (context, state) {
    if (kDebugMode) {
      debugPrint('GoRouter Exception: ${state.error}');
    }

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: const Text('Page Not Found'),
        backgroundColor: AppColors.creamBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.explore_off_rounded,
                  size: 64,
                  color: AppColors.sagePrimary,
                ),
                const SizedBox(height: 16),
                Text(
                  'Page not found',
                  style: AppTypography.displayLarge.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 8),
                Text(
                  "The page you're looking for doesn't exist or has moved.",
                  style: AppTypography.bodyMedium
                      .copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => context.go('/'),
                  icon: const Icon(Icons.home_rounded, size: 18),
                  label: const Text('Go to Home'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.sagePrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  },
  routes: [
    GoRoute(
      path: '/splash',
      name: 'splash',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const SplashScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return MainShellScaffold(navigationShell: navigationShell);
      },
      branches: [
        // Tab 1: Home
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              name: 'home',
              pageBuilder: (context, state) => const NoTransitionPage(
                child: HomeScreen(),
              ),
            ),
          ],
        ),

        // Tab 2: Grocery
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/grocery',
              name: 'grocery',
              pageBuilder: (context, state) => const NoTransitionPage(
                child: GroceryScreen(),
              ),
            ),
          ],
        ),

        // Tab 3: Reels (center)
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/reels',
              name: 'reels',
              pageBuilder: (context, state) => const NoTransitionPage(
                child: ReelsScreen(),
              ),
            ),
          ],
        ),

        // Tab 4: Saved
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/saved',
              name: 'saved',
              pageBuilder: (context, state) => const NoTransitionPage(
                child: SavedScreen(),
              ),
            ),
          ],
        ),

        // Tab 5: Profile
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              name: 'profile',
              pageBuilder: (context, state) => const NoTransitionPage(
                child: ProfileScreen(),
              ),
            ),
          ],
        ),
      ],
    ),

    // Sub-screens & Push routes outside bottom nav bar
    GoRoute(
      path: '/videos',
      name: 'videos',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const VideosScreen(),
    ),
    GoRoute(
      path: '/categories',
      name: 'categories',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const CategoriesScreen(),
    ),
    GoRoute(
      path: '/recipes',
      name: 'recipes',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final category = state.uri.queryParameters['category'];
        final hasVideo = state.uri.queryParameters['hasVideo'] == 'true';
        return RecipesScreen(
            initialCategory: category, initialHasVideo: hasVideo);
      },
    ),
    GoRoute(
      path: '/recipe/:id',
      name: 'recipe_detail',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final id = state.pathParameters['id'];
        return RecipeDetailScreen(recipeId: id);
      },
    ),
    GoRoute(
      path: '/recipe/:id/reviews',
      name: 'recipe_reviews',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        return RecipeReviewsScreen(recipeId: id);
      },
    ),
    GoRoute(
      path: '/cookbook/:id',
      name: 'cookbook_detail',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        return CookbookDetailScreen(cookbookId: id);
      },
    ),

    // My Notes
    GoRoute(
      path: '/my-notes',
      name: 'my_notes',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const MyNotesScreen(),
    ),

    // Admin routes
    GoRoute(
      path: '/admin/add-recipe',
      name: 'admin_add_recipe',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const AddRecipeScreen(),
    ),
    GoRoute(
      path: '/admin/edit-recipe/:id',
      name: 'admin_edit_recipe',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final id = state.pathParameters['id'];
        return AddRecipeScreen(recipeId: id);
      },
    ),
    GoRoute(
      path: '/admin/categories',
      name: 'admin_categories',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const ManageCategoriesScreen(),
    ),

    // Perfect Match routes
    GoRoute(
      path: '/perfect-match',
      name: 'perfect_match',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const PerfectMatchScreen(),
    ),
    GoRoute(
      path: '/perfect-match/results',
      name: 'perfect_match_results',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final extra = state.extra;
        final selectedKeys = extra is List<String> ? extra : <String>[];
        return PerfectMatchResultsScreen(selectedKeys: selectedKeys);
      },
    ),

    // Auth routes
    GoRoute(
      path: '/auth/email-sign-in',
      name: 'email_sign_in',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const EmailSignInScreen(),
    ),
    GoRoute(
      path: '/auth/email-sign-up',
      name: 'email_sign_up',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const EmailSignUpScreen(),
    ),
  ],
);
