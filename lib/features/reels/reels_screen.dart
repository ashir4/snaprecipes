import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/constants/bunny_config.dart';
import '../../core/navigation/main_shell_scaffold.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/app_network_image.dart';
import '../../data/category_repository.dart';
import '../../data/network_provider.dart';
import '../../data/recipes_provider.dart';
import '../../models/recipe.dart';
import '../recipe_detail/widgets/save_to_cookbook_bottom_sheet.dart';
import 'reels_feed_provider.dart';

/// Full-screen vertical Bunny Stream video feed (Instagram Reels style).
///
/// Order & performance guarantees:
/// - Shuffles ONCE per app session on first open (unwatched first, then watched)
///   and stores the order in [reelsFeedProvider] — never shuffles inside `build()`.
/// - Switching tabs, opening Show Recipe, saving a recipe, or marking a reel watched
///   never reshuffles or jumps to another reel.
/// - Marks a reel as watched after 3 seconds of actual playback (stored locally
///   under a separate key from the NEW badge seen list).
/// - Endless feed appends a new shuffled round without repeating the last reel first.
/// - Re-tapping the Reels tab icon creates a fresh shuffle and jumps to index 0.
/// - Lazy: creates NO [VideoPlayerController] until this tab is opened the first time.
/// - Pool of at most 3 controllers: previous, current, next (next preloaded & paused).
/// - Pauses immediately on tab switch, opening a recipe, or app backgrounding.
/// - Keeps the screen awake via [WakelockPlus] only while a reel is actively playing.
class ReelsScreen extends ConsumerStatefulWidget {
  /// Allows widget tests to verify layout & overlays without spawning native video decoders.
  final bool autoCreateControllers;

  const ReelsScreen({
    super.key,
    this.autoCreateControllers = true,
  });

  @override
  ConsumerState<ReelsScreen> createState() => _ReelsScreenState();
}

class _ReelsScreenState extends ConsumerState<ReelsScreen>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();

  /// Active controller pool — holds at most {_currentIndex - 1, _currentIndex, _currentIndex + 1}.
  final Map<int, VideoPlayerController> _controllers = {};
  /// Tracks which recipe ID each pooled controller belongs to so deletions never mismatch video/overlay.
  final Map<int, String> _controllerRecipeIds = {};
  final Set<int> _initializingIndices = {};
  final Map<int, String> _errorMessages = {};

  List<Recipe> _reels = const [];
  List<Recipe> _latestAllRecipes = const [];
  int _currentIndex = 0;
  bool _hasActivated = false;
  bool _isTabActive = false;
  bool _isRouteCovered = false;
  bool _isAppInForeground = true;
  bool _isUserPaused = false;
  bool _isMuted = false;
  bool _wakelockEnabled = false;

  // Fading center play/pause indicator
  bool _showTapIcon = false;
  IconData _tapIcon = Icons.pause_rounded;
  Timer? _tapIconTimer;

  // 3-second active playback watch tracker (separate from NEW badge seen list)
  Timer? _watchTimer;
  int _playedMsForCurrent = 0;
  String? _watchTrackedRecipeId;
  bool _markedCurrentWatched = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final initialTab = ref.read(activeTabIndexProvider);
    _isTabActive = initialTab == kReelsTabIndex;
    if (_isTabActive) {
      _hasActivated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final recipes = ref.read(recipesProvider).valueOrNull;
        if (recipes != null && recipes.isNotEmpty) {
          _initializeFeedIfNeeded(recipes);
          _syncLocalReelsList(recipes);
          _ensurePoolForCurrentIndex();
          _syncPlaybackState();
          setState(() {});
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tapIconTimer?.cancel();
    _stopWatchTimer();
    _pageController.dispose();
    _disposeAllControllers();
    _setWakelock(false);
    super.dispose();
  }

  // ── App lifecycle ──────────────────────────────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final inForeground = state == AppLifecycleState.resumed;
    if (_isAppInForeground == inForeground) return;
    _isAppInForeground = inForeground;
    if (!inForeground) {
      _pauseAll();
    } else {
      _syncPlaybackState();
    }
  }

  // ── Wakelock helper ────────────────────────────────────────────────────────

  Future<void> _setWakelock(bool enable) async {
    if (_wakelockEnabled == enable) return;
    _wakelockEnabled = enable;
    try {
      if (enable) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // Safe no-op on unsupported platforms / headless tests.
    }
  }

  // ── Feed helpers (never shuffle inside build) ──────────────────────────────

  void _initializeFeedIfNeeded(List<Recipe> allRecipes) {
    _latestAllRecipes = allRecipes;
    final notifier = ref.read(reelsFeedProvider.notifier);
    if (!notifier.isInitialized) {
      final watchedIds = ref.read(watchedReelIdsProvider);
      notifier.initializeIfNeeded(allRecipes, watchedIds);
    }
  }

  List<Recipe> _resolveOrderedReels(
    List<String> feedIds,
    List<Recipe> allRecipes,
  ) {
    final byId = <String, Recipe>{
      for (final r in allRecipes)
        if (r.bunnyVideoId != null && r.bunnyVideoId!.trim().isNotEmpty) r.id: r,
    };
    return feedIds.map((id) => byId[id]).whereType<Recipe>().toList();
  }

  void _syncLocalReelsList(List<Recipe> allRecipes) {
    _latestAllRecipes = allRecipes;
    final feedIds = ref.read(reelsFeedProvider);
    _reels = _resolveOrderedReels(feedIds, allRecipes);
  }

  void _maybeAppendEndlessRound() {
    if (!_hasActivated || _reels.isEmpty || _latestAllRecipes.isEmpty) return;
    // Append a new shuffled round once the user reaches within 2 reels of the end
    // so the next video can preload seamlessly without stopping.
    if (_currentIndex >= _reels.length - 2) {
      ref.read(reelsFeedProvider.notifier).appendNewRound(_latestAllRecipes);
      _syncLocalReelsList(_latestAllRecipes);
    }
  }

  void _handleRecipesUpdated(List<Recipe> allRecipes) {
    _latestAllRecipes = allRecipes;
    if (!_hasActivated) return;

    final notifier = ref.read(reelsFeedProvider.notifier);
    if (!notifier.isInitialized) {
      _initializeFeedIfNeeded(allRecipes);
      _syncLocalReelsList(allRecipes);
      _ensurePoolForCurrentIndex();
      _syncPlaybackState();
      if (mounted) setState(() {});
      return;
    }

    final adjustedIndex = notifier.syncWithRecipes(
      allRecipes,
      currentIndex: _currentIndex,
    );
    _syncLocalReelsList(allRecipes);

    final indexChanged = adjustedIndex != _currentIndex;
    _currentIndex = adjustedIndex;

    // Dispose any controller whose index now points to a different recipe ID.
    final mismatched = _controllerRecipeIds.entries
        .where((e) =>
            e.key < 0 || e.key >= _reels.length || _reels[e.key].id != e.value)
        .map((e) => e.key)
        .toList();
    for (final idx in mismatched) {
      _disposeControllerAt(idx);
      _errorMessages.remove(idx);
    }

    if (indexChanged && _pageController.hasClients && _reels.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pageController.hasClients && _currentIndex < _reels.length) {
          _pageController.jumpToPage(_currentIndex);
        }
      });
    }

    _maybeAppendEndlessRound();
    _ensurePoolForCurrentIndex();
    _syncPlaybackState();
    if (mounted) setState(() {});
  }

  void _handleRefreshShuffle() {
    if (_latestAllRecipes.isEmpty) {
      _latestAllRecipes = ref.read(recipesProvider).valueOrNull ?? const [];
    }
    _hasActivated = true;
    _stopWatchTimer();
    _resetWatchProgressForCurrent();
    _isUserPaused = false;
    _showTapIcon = false;
    _tapIconTimer?.cancel();

    _disposeAllControllers();
    _errorMessages.clear();

    final watchedIds = ref.read(watchedReelIdsProvider);
    ref
        .read(reelsFeedProvider.notifier)
        .refreshShuffle(_latestAllRecipes, watchedIds);
    _syncLocalReelsList(_latestAllRecipes);
    _currentIndex = 0;

    if (_pageController.hasClients && _reels.isNotEmpty) {
      _pageController.jumpToPage(0);
    }

    _ensurePoolForCurrentIndex();
    _syncPlaybackState();
    if (mounted) setState(() {});
  }

  // ── 3-second active watch tracker ──────────────────────────────────────────

  void _resetWatchProgressForCurrent() {
    _playedMsForCurrent = 0;
    _markedCurrentWatched = false;
    _watchTrackedRecipeId =
        (_currentIndex >= 0 && _currentIndex < _reels.length)
            ? _reels[_currentIndex].id
            : null;
  }

  void _startWatchTimerIfNeeded() {
    if (!_shouldPlayCurrent || _reels.isEmpty) {
      _stopWatchTimer();
      return;
    }

    final currentRecipeId = _reels[_currentIndex].id;
    if (_watchTrackedRecipeId != currentRecipeId) {
      _resetWatchProgressForCurrent();
    }

    if (_markedCurrentWatched ||
        ref.read(watchedReelIdsProvider).contains(currentRecipeId)) {
      _markedCurrentWatched = true;
      _stopWatchTimer();
      return;
    }

    if (_watchTimer != null) return;

    _watchTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted || !_shouldPlayCurrent) {
        _stopWatchTimer();
        return;
      }
      final ctrl = _controllers[_currentIndex];
      if (ctrl == null || !ctrl.value.isInitialized || !ctrl.value.isPlaying) {
        return;
      }
      _playedMsForCurrent += 250;
      if (_playedMsForCurrent >= 3000) {
        _markedCurrentWatched = true;
        _stopWatchTimer();
        ref.read(watchedReelIdsProvider.notifier).markWatched(currentRecipeId);
      }
    });
  }

  void _stopWatchTimer() {
    _watchTimer?.cancel();
    _watchTimer = null;
  }

  // ── Controller pool management (max 3 alive) ───────────────────────────────

  bool get _shouldPlayCurrent =>
      _hasActivated &&
      _isTabActive &&
      !_isRouteCovered &&
      _isAppInForeground &&
      !_isUserPaused &&
      _reels.isNotEmpty;

  void _ensurePoolForCurrentIndex({bool forceReloadCurrent = false}) {
    if (!widget.autoCreateControllers || !_hasActivated || _reels.isEmpty) return;

    final keep = <int>{
      if (_currentIndex - 1 >= 0) _currentIndex - 1,
      _currentIndex,
      if (_currentIndex + 1 < _reels.length) _currentIndex + 1,
    };

    // Dispose any controller outside {prev, current, next} immediately.
    final toRemove = _controllers.keys.where((i) => !keep.contains(i)).toList();
    for (final idx in toRemove) {
      _disposeControllerAt(idx);
    }
    _errorMessages.removeWhere((i, _) => !keep.contains(i));

    if (forceReloadCurrent) {
      _disposeControllerAt(_currentIndex);
      _errorMessages.remove(_currentIndex);
    }

    // Initialize current first so it starts playing ASAP, then preload next and prev.
    _initControllerIfNeeded(_currentIndex);
    if (_currentIndex + 1 < _reels.length) {
      _initControllerIfNeeded(_currentIndex + 1);
    }
    if (_currentIndex - 1 >= 0) {
      _initControllerIfNeeded(_currentIndex - 1);
    }
  }

  Future<void> _initControllerIfNeeded(int index) async {
    if (!widget.autoCreateControllers) return;
    if (index < 0 || index >= _reels.length) return;

    final recipe = _reels[index];
    if (_controllers.containsKey(index)) {
      if (_controllerRecipeIds[index] == recipe.id) return;
      _disposeControllerAt(index);
    }
    if (_initializingIndices.contains(index)) return;

    final bunnyId = recipe.bunnyVideoId?.trim();
    if (bunnyId == null || bunnyId.isEmpty) return;

    final isOnline = isDeviceOnline(ref);
    if (!isOnline) {
      if (mounted) {
        setState(() {
          _errorMessages[index] = 'Connect to the internet to watch reels';
        });
      }
      return;
    }

    _initializingIndices.add(index);
    _errorMessages.remove(index);

    final url = bunnyHlsUrl(bunnyId);
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(url),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false),
    );
    _controllers[index] = controller;
    _controllerRecipeIds[index] = recipe.id;

    try {
      await controller.initialize();
      if (!mounted || _controllers[index] != controller) {
        await controller.dispose();
        return;
      }

      await controller.setLooping(true);
      await controller.setVolume(_isMuted ? 0.0 : 1.0);

      controller.addListener(() {
        if (!mounted || _controllers[index] != controller) return;
        if (controller.value.hasError && !_errorMessages.containsKey(index)) {
          setState(() {
            _errorMessages[index] = 'Video unavailable';
          });
          if (index == _currentIndex) {
            _setWakelock(false);
            _stopWatchTimer();
          }
        }
      });

      if (mounted) setState(() {});
      _syncPlaybackState();
    } catch (_) {
      if (_controllers[index] == controller) {
        _controllers.remove(index);
        _controllerRecipeIds.remove(index);
      }
      try {
        await controller.dispose();
      } catch (_) {}
      if (mounted) {
        final offline = !isDeviceOnline(ref);
        setState(() {
          _errorMessages[index] = offline
              ? 'Connect to the internet to watch reels'
              : 'Video unavailable';
        });
      }
      if (index == _currentIndex) {
        _setWakelock(false);
        _stopWatchTimer();
      }
    } finally {
      _initializingIndices.remove(index);
    }
  }

  void _disposeControllerAt(int index) {
    _controllerRecipeIds.remove(index);
    final ctrl = _controllers.remove(index);
    if (ctrl != null) {
      try {
        ctrl.pause();
        ctrl.dispose();
      } catch (_) {}
    }
  }

  void _disposeAllControllers() {
    final keys = _controllers.keys.toList();
    for (final k in keys) {
      _disposeControllerAt(k);
    }
    _controllerRecipeIds.clear();
    _initializingIndices.clear();
  }

  void _pauseAll() {
    _stopWatchTimer();
    for (final ctrl in _controllers.values) {
      try {
        if (ctrl.value.isInitialized && ctrl.value.isPlaying) {
          ctrl.pause();
        }
      } catch (_) {}
    }
    _setWakelock(false);
  }

  void _syncPlaybackState() {
    if (!_hasActivated || _reels.isEmpty) {
      _stopWatchTimer();
      _setWakelock(false);
      return;
    }

    bool anyPlaying = false;
    _controllers.forEach((index, ctrl) {
      try {
        if (!ctrl.value.isInitialized) return;
        final shouldPlayThis = _shouldPlayCurrent &&
            index == _currentIndex &&
            !_errorMessages.containsKey(index);
        if (shouldPlayThis) {
          if (!ctrl.value.isPlaying) ctrl.play();
          anyPlaying = true;
        } else {
          if (ctrl.value.isPlaying) ctrl.pause();
        }
      } catch (_) {}
    });

    _setWakelock(anyPlaying);
    if (anyPlaying) {
      _startWatchTimerIfNeeded();
    } else {
      _stopWatchTimer();
    }
  }

  // ── User actions ───────────────────────────────────────────────────────────

  void _onTabActiveChanged(bool isNowActive) {
    if (_isTabActive == isNowActive) return;
    _isTabActive = isNowActive;

    if (isNowActive) {
      if (!_hasActivated) {
        _hasActivated = true;
        final recipes = ref.read(recipesProvider).valueOrNull;
        if (recipes != null && recipes.isNotEmpty) {
          _initializeFeedIfNeeded(recipes);
          _syncLocalReelsList(recipes);
        }
      }
      _maybeAppendEndlessRound();
      _ensurePoolForCurrentIndex();
      _syncPlaybackState();
    } else {
      // Immediately silence audio & release wakelock when leaving Reels.
      _pauseAll();
    }
    if (mounted) setState(() {});
  }

  void _onPageChanged(int index) {
    HapticFeedback.lightImpact();
    _currentIndex = index;
    _isUserPaused = false;
    _showTapIcon = false;
    _tapIconTimer?.cancel();
    _stopWatchTimer();
    _resetWatchProgressForCurrent();
    _maybeAppendEndlessRound();
    _ensurePoolForCurrentIndex();
    _syncPlaybackState();
    if (mounted) setState(() {});
  }

  void _togglePlayPause() {
    final ctrl = _controllers[_currentIndex];
    if (ctrl == null || !ctrl.value.isInitialized) return;

    setState(() {
      _isUserPaused = !_isUserPaused;
      _tapIcon = _isUserPaused ? Icons.pause_rounded : Icons.play_arrow_rounded;
      _showTapIcon = true;
    });
    _syncPlaybackState();

    _tapIconTimer?.cancel();
    _tapIconTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _showTapIcon = false);
    });
  }

  void _toggleMute() {
    setState(() => _isMuted = !_isMuted);
    final vol = _isMuted ? 0.0 : 1.0;
    for (final ctrl in _controllers.values) {
      try {
        if (ctrl.value.isInitialized) ctrl.setVolume(vol);
      } catch (_) {}
    }
  }

  Future<void> _openRecipe(Recipe recipe) async {
    _isRouteCovered = true;
    _pauseAll();
    await context.push('/recipe/${recipe.id}');
    _isRouteCovered = false;
    if (mounted) {
      _syncPlaybackState();
    }
  }

  void _shareRecipe(Recipe recipe, String categoryLabel) {
    final buffer = StringBuffer()
      ..writeln('${recipe.name} ($categoryLabel)')
      ..writeln('Prep: ${recipe.prepTimeFormatted} • ${recipe.difficulty.label}')
      ..writeln()
      ..writeln('Watch on Snap Recipe 🍃');
    SharePlus.instance.share(
      ShareParams(text: buffer.toString(), subject: recipe.name),
    );
  }

  void _retryCurrent(int index) {
    _errorMessages.remove(index);
    _isUserPaused = false;
    _ensurePoolForCurrentIndex(forceReloadCurrent: true);
    if (mounted) setState(() {});
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Listen to active tab index so pause/resume happens IMMEDIATELY inside IndexedStack.
    ref.listen<int>(activeTabIndexProvider, (previous, next) {
      _onTabActiveChanged(next == kReelsTabIndex);
    });

    // Listen for re-tap on the Reels icon while already on Reels → fresh shuffle from page 0.
    ref.listen<int>(reelsRefreshTriggerProvider, (previous, next) {
      if (previous != next && _isTabActive) {
        _handleRefreshShuffle();
      }
    });

    // Listen for live Firestore additions/deletions without reshuffling.
    ref.listen<AsyncValue<List<Recipe>>>(recipesProvider, (previous, next) {
      next.whenData(_handleRecipesUpdated);
    });

    final activeTab = ref.watch(activeTabIndexProvider);
    final isCurrentlyReels = activeTab == kReelsTabIndex;
    final recipesAsync = ref.watch(recipesProvider);
    final feedIds = ref.watch(reelsFeedProvider);
    final isOnline = ref.watch(isOnlineProvider).valueOrNull ?? true;

    // MainShellScaffold uses extendBody: true, so MediaQuery.padding.bottom inside
    // tab children already equals the exact floating bottom nav bar height.
    final mediaPaddingBottom = MediaQuery.of(context).padding.bottom;
    final bottomBarInset = mediaPaddingBottom >= kFloatingBottomBarHeight
        ? mediaPaddingBottom
        : kFloatingBottomBarHeight + kFloatingBottomBarMargin + mediaPaddingBottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isCurrentlyReels
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: recipesAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.sagePrimary),
          ),
          error: (_, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded,
                      size: 48, color: Colors.white70),
                  const SizedBox(height: 12),
                  Text(
                    'Could not load reels',
                    style: AppTypography.titleMedium.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => ref.invalidate(recipesProvider),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.sagePrimary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (allRecipes) {
            _latestAllRecipes = allRecipes;
            final bunnyRecipes = ReelsFeedNotifier.filterBunnyReels(allRecipes);

            if (bunnyRecipes.isEmpty) {
              _reels = const [];
              _setWakelock(false);
              return Center(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(32, 32, 32, bottomBarInset + 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.video_library_outlined,
                          size: 56, color: Colors.white54),
                      const SizedBox(height: 14),
                      Text(
                        'No reels yet',
                        style: AppTypography.titleLarge
                            .copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              );
            }

            // If Reels has been opened (or rendered directly in a test) before the
            // provider was initialized, initialize once post-frame — never shuffle inside build().
            if (!_hasActivated) {
              return const ColoredBox(color: Colors.black);
            }

            if (feedIds.isEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _initializeFeedIfNeeded(allRecipes);
                  _syncLocalReelsList(allRecipes);
                  _ensurePoolForCurrentIndex();
                  _syncPlaybackState();
                  setState(() {});
                }
              });
              return const Center(
                child: CircularProgressIndicator(color: AppColors.sagePrimary),
              );
            }

            final reels = _resolveOrderedReels(feedIds, allRecipes);
            _reels = reels;

            if (reels.isEmpty) {
              _setWakelock(false);
              return const ColoredBox(color: Colors.black);
            }

            return Stack(
              children: [
                // ── Vertical Full-Screen PageView ────────────────────────────
                PageView.builder(
                  controller: _pageController,
                  scrollDirection: Axis.vertical,
                  physics: const ClampingScrollPhysics(),
                  itemCount: reels.length,
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, index) {
                    final recipe = reels[index];
                    final controller = _controllers[index];
                    final errorMsg = _errorMessages[index];
                    final showOfflineOverlay = !isOnline &&
                        (controller == null || !controller.value.isInitialized);

                    return _ReelPage(
                      recipe: recipe,
                      controller: controller,
                      errorMessage: showOfflineOverlay
                          ? 'Connect to the internet to watch reels'
                          : errorMsg,
                      isMuted: _isMuted,
                      showTapIcon: index == _currentIndex && _showTapIcon,
                      tapIcon: _tapIcon,
                      bottomBarInset: bottomBarInset,
                      onTapVideo: _togglePlayPause,
                      onToggleMute: _toggleMute,
                      onRetry: () => _retryCurrent(index),
                      onShowRecipe: () => _openRecipe(recipe),
                      onShare: (catLabel) => _shareRecipe(recipe, catLabel),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ===========================================================================
// Single Reel Page
// ===========================================================================

class _ReelPage extends ConsumerWidget {
  final Recipe recipe;
  final VideoPlayerController? controller;
  final String? errorMessage;
  final bool isMuted;
  final bool showTapIcon;
  final IconData tapIcon;
  final double bottomBarInset;
  final VoidCallback onTapVideo;
  final VoidCallback onToggleMute;
  final VoidCallback onRetry;
  final VoidCallback onShowRecipe;
  final ValueChanged<String> onShare;

  const _ReelPage({
    required this.recipe,
    required this.controller,
    required this.errorMessage,
    required this.isMuted,
    required this.showTapIcon,
    required this.tapIcon,
    required this.bottomBarInset,
    required this.onTapVideo,
    required this.onToggleMute,
    required this.onRetry,
    required this.onShowRecipe,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSaved = ref.watch(isRecipeSavedProvider(recipe.id));
    final categoryModel = ref.watch(categoryByIdProvider(recipe.category));
    final categoryLabel = '${categoryModel.emoji} ${categoryModel.name}';

    final isReady = controller != null &&
        controller!.value.isInitialized &&
        controller!.value.size.width > 0 &&
        controller!.value.size.height > 0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTapVideo,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Video area above the dark bottom bar ─────────────────────────
          Positioned.fill(
            bottom: bottomBarInset,
            child: ClipRect(
              child: Container(
                color: Colors.black,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Poster shown until the first video frame is ready
                    RecipeImage(recipe: recipe, fit: BoxFit.cover),

                    // Video layer
                    if (isReady && errorMessage == null)
                      _buildFittedVideo(controller!),

                    // Subtle top scrim for notch / mute button readability
                    const Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 110,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black54,
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Dark gradient scrim at the bottom for overlay readability
                    const Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 260,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                Colors.black87,
                                Colors.black45,
                                Colors.transparent,
                              ],
                              stops: [0.0, 0.5, 1.0],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Error / offline overlay
                    if (errorMessage != null)
                      Container(
                        color: Colors.black54,
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                errorMessage!.contains('internet')
                                    ? Icons.wifi_off_rounded
                                    : Icons.videocam_off_outlined,
                                color: Colors.white,
                                size: 44,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                errorMessage!,
                                textAlign: TextAlign.center,
                                style: AppTypography.titleSmall.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 14),
                              ElevatedButton(
                                onPressed: onRetry,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.sagePrimary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                ),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Center fading play/pause icon on tap
                    IgnorePointer(
                      child: Center(
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 220),
                          opacity: showTapIcon ? 1.0 : 0.0,
                          child: Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: Colors.black.withAlpha(140),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              tapIcon,
                              color: Colors.white,
                              size: 38,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Top-right mute button (respecting notch)
                    SafeArea(
                      bottom: false,
                      child: Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 10, right: 14),
                          child: GestureDetector(
                            onTap: onToggleMute,
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.black.withAlpha(130),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withAlpha(45),
                                ),
                              ),
                              child: Icon(
                                isMuted
                                    ? Icons.volume_off_rounded
                                    : Icons.volume_up_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Bottom overlay: info + "Show Recipe" on left, actions on right
                    Positioned(
                      left: 16,
                      right: 12,
                      bottom: 18,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Left recipe info + Show Recipe button
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  recipe.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.titleLarge.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                    height: 1.25,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        categoryLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.bodySmall.copyWith(
                                          color: Colors.white.withAlpha(220),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '•',
                                      style: TextStyle(
                                        color: Colors.white.withAlpha(160),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.access_time_rounded,
                                          size: 13,
                                          color: Colors.white.withAlpha(210),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          recipe.prepTimeFormatted,
                                          maxLines: 1,
                                          softWrap: false,
                                          style: AppTypography.bodySmall.copyWith(
                                            color: Colors.white.withAlpha(220),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  onPressed: onShowRecipe,
                                  icon: const Icon(Icons.menu_book_rounded,
                                      size: 17, color: Colors.white),
                                  label: const Text(
                                    'Show Recipe',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.sagePrimary,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(width: 12),

                          // Right action column: Heart, Save to Cookbook, Share
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _ActionCircleButton(
                                icon: isSaved
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                iconColor: isSaved
                                    ? AppColors.favoriteRed
                                    : Colors.white,
                                tooltip: isSaved
                                    ? 'Saved to Favorites'
                                    : 'Save to Favorites',
                                onTap: () =>
                                    handleHeartTap(context, ref, recipe.id),
                              ),
                              const SizedBox(height: 14),
                              _ActionCircleButton(
                                icon: Icons.bookmark_add_outlined,
                                iconColor: Colors.white,
                                tooltip: 'Save to cookbook',
                                onTap: () {
                                  showModalBottomSheet(
                                    context: context,
                                    isScrollControlled: true,
                                    backgroundColor: Colors.transparent,
                                    builder: (_) => SaveToCookbookBottomSheet(
                                      recipeId: recipe.id,
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 14),
                              _ActionCircleButton(
                                icon: Icons.share_rounded,
                                iconColor: Colors.white,
                                tooltip: 'Share recipe',
                                onTap: () => onShare(categoryLabel),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Thin progress bar at the bottom edge of the video
                    if (isReady && errorMessage == null)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: _ReelProgressBar(controller: controller!),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFittedVideo(VideoPlayerController ctrl) {
    final size = ctrl.value.size;
    final isVertical = size.height >= size.width;
    return FittedBox(
      fit: isVertical ? BoxFit.cover : BoxFit.contain,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: VideoPlayer(ctrl),
      ),
    );
  }
}

class _ActionCircleButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String tooltip;
  final VoidCallback onTap;

  const _ActionCircleButton({
    required this.icon,
    required this.iconColor,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.black.withAlpha(115),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withAlpha(35)),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
      ),
    );
  }
}

class _ReelProgressBar extends StatelessWidget {
  final VideoPlayerController controller;

  const _ReelProgressBar({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final durationMs = value.duration.inMilliseconds;
        final posMs = value.position.inMilliseconds;
        final progress =
            durationMs > 0 ? (posMs / durationMs).clamp(0.0, 1.0) : 0.0;
        return Container(
          height: 2.5,
          color: Colors.white.withAlpha(45),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: progress,
            heightFactor: 1.0,
            child: const ColoredBox(color: AppColors.sagePrimary),
          ),
        );
      },
    );
  }
}
