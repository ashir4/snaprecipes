import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/admin/add_recipe_screen.dart';
import '../../features/categories/categories_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/my_notes/my_notes_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/recipe_detail/recipe_detail_screen.dart';
import '../../features/recipes/recipes_screen.dart';
import '../../features/saved/cookbook_detail_screen.dart';
import '../../features/saved/saved_screen.dart';
import '../../features/videos/videos_screen.dart';
import 'main_shell_scaffold.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// GoRouter configuration for Snap Recipe.
final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/',
  routes: [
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

        // Tab 2: Videos
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/videos',
              name: 'videos',
              pageBuilder: (context, state) => const NoTransitionPage(
                child: VideosScreen(),
              ),
            ),
          ],
        ),

        // Tab 3: Saved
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

        // Tab 4: Profile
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
        return RecipesScreen(initialCategory: category);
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
  ],
);

