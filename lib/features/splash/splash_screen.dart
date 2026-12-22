import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_service.dart';

/// Animated Splash Screen built from layered assets in assets/splash/.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  // Design resolution from JSON
  static const double designWidth = 942.0;
  static const double designHeight = 1670.0;
  static const Color creamBg = Color(0xFFFEF6E4);

  // Logo config from JSON
  static const double logoX = 225.0;
  static const double logoY = 214.0;
  static const double logoW = 486.0;
  static const double logoH = 448.0;
  static const double logoScaleFrom = 0.88;
  static const double logoScaleTo = 1.0;
  static const int logoFadeMs = 700;
  static const double logoBreathAmount = 0.015;
  static const int logoBreathPeriodMs = 2600;

  // Title config from JSON
  static const double titleX = 229.0;
  static const double titleY = 681.0;
  static const double titleW = 519.0;
  static const double titleH = 262.0;
  static const double titleScale = 1.0;
  static const double titleDy = 0.0;
  static const int titleFadeInMs = 500;
  static const int titleDelayMs = 350;

  // Bar config from JSON
  static const double barX = 281.0;
  static const double barY = 1014.0;
  static const double barW = 380.0;
  static const double barH = 31.0;
  static const Color barTrackColor = Color(0xFFD9E39A);
  static const Color barFillColorStart = Color(0xFF5F9A0A);
  static const Color barFillColorEnd = Color(0xFF4C8200);
  static const Color barLeafIconColor = Color(0xFF5A9102);

  static const int minDurationMs = 2200;

  // Leaves config from JSON
  static const List<_LeafData> _leaves = [
    _LeafData('leaf_a.png', 0, 12, 193, 183, 0, 10, 3, 4300, 0.0, 150),
    _LeafData('leaf_b.png', 754, 29, 53, 41, 6, 8, 8, 3400, 0.35, 240),
    _LeafData('leaf_c.png', 814, 0, 128, 151, 0, 10, 2.5, 4600, 0.6, 330),
    _LeafData('leaf_d.png', 587, 73, 64, 71, 10, 14, 8, 3300, 0.2, 420),
    _LeafData('leaf_e.png', 628, 246, 38, 64, 8, 12, 7, 3600, 0.5, 510),
    _LeafData('leaf_f.png', 73, 327, 100, 91, 10, 12, 6, 3900, 0.8, 600),
    _LeafData('leaf_g.png', 805, 351, 68, 79, 10, 14, 8, 3500, 0.1, 690),
    _LeafData('leaf_h.png', 80, 543, 79, 55, 8, 10, 6, 4000, 0.4, 780),
    _LeafData('leaf_i.png', 19, 806, 146, 146, 10, 14, 4, 5000, 0.7, 870),
    _LeafData('leaf_j.png', 807, 935, 79, 106, 10, 14, 7, 3700, 0.9, 960),
  ];

  // Animation controllers
  late final AnimationController _logoEntranceCtrl;
  late final AnimationController _logoBreathCtrl;
  late final AnimationController _titleEntranceCtrl;
  late final AnimationController _floatCtrl;
  late final AnimationController _barCtrl;

  // Readiness flags
  bool _minTimePassed = false;
  bool _authResolved = false;
  bool _hasNavigated = false;
  Timer? _minTimer;
  Timer? _fallbackAuthTimer;

  @override
  void initState() {
    super.initState();

    // Enable edge-to-edge system UI
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );

    // 1. Logo entrance controller (0 -> 1 in logoFadeMs)
    _logoEntranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: logoFadeMs),
    );

    // 2. Logo breathing controller (repeating reverse in logoBreathPeriodMs / 2)
    _logoBreathCtrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (logoBreathPeriodMs / 2).round()),
    );

    _logoEntranceCtrl.forward().then((_) {
      if (mounted) {
        _logoBreathCtrl.repeat(reverse: true);
      }
    });

    // 3. Title entrance controller (0 -> 1 over titleDelayMs + titleFadeInMs)
    _titleEntranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: titleDelayMs + titleFadeInMs),
    )..forward();

    // 4. Continuous floating ticker for all leaves
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    )..repeat();

    // 5. Bar progress controller (0 -> 0.85 in 1600ms)
    _barCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _barCtrl.animateTo(0.85, curve: Curves.easeOut);

    // 6. Timers for minimum duration and max auth fallback
    _minTimer = Timer(const Duration(milliseconds: minDurationMs), () {
      if (mounted) {
        setState(() => _minTimePassed = true);
        _checkAndNavigate();
      }
    });

    _fallbackAuthTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && !_authResolved) {
        setState(() => _authResolved = true);
        _checkAndNavigate();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Precache splash assets so there is no image flicker
    try {
      precacheImage(const AssetImage('assets/splash/splash_bg.jpg'), context);
      precacheImage(const AssetImage('assets/splash/splash_logo.png'), context);
      precacheImage(const AssetImage('assets/splash/splash_title.png'), context);
      for (final leaf in _leaves) {
        precacheImage(AssetImage('assets/splash/${leaf.file}'), context);
      }
    } catch (_) {}

    // Check if animations disabled
    if (MediaQuery.of(context).disableAnimations) {
      Timer(const Duration(milliseconds: 800), () {
        if (mounted && !_hasNavigated) {
          _hasNavigated = true;
          context.go('/');
        }
      });
    }
  }

  @override
  void dispose() {
    _minTimer?.cancel();
    _fallbackAuthTimer?.cancel();
    _logoEntranceCtrl.dispose();
    _logoBreathCtrl.dispose();
    _titleEntranceCtrl.dispose();
    _floatCtrl.dispose();
    _barCtrl.dispose();

    // Restore normal edge-to-edge behavior for rest of the app
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );

    super.dispose();
  }

  void _checkAndNavigate() {
    if (_hasNavigated || !_minTimePassed || !_authResolved) return;
    _hasNavigated = true;

    // Finish loading bar to 1.0 in 250ms then navigate to Home
    _barCtrl.animateTo(1.0, duration: const Duration(milliseconds: 250), curve: Curves.linear).then((_) {
      if (mounted) {
        context.go('/');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Watch auth state resolution
    final authState = ref.watch(authStateProvider);
    if (authState.hasValue || authState.hasError) {
      if (!_authResolved) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_authResolved) {
            setState(() => _authResolved = true);
            _checkAndNavigate();
          }
        });
      }
    }

    return Scaffold(
      backgroundColor: creamBg,
      resizeToAvoidBottomInset: false,
      extendBody: true,
      extendBodyBehindAppBar: true,
      body: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          alignment: Alignment.center,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: designWidth,
            height: designHeight,
            child: Stack(
              children: [
                // ── 1. Background Image ──────────────────────────────────
                Positioned.fill(
                  child: Image.asset(
                    'assets/splash/splash_bg.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(color: creamBg),
                  ),
                ),

                // ── 2. Floating Leaves ───────────────────────────────────
                AnimatedBuilder(
                  animation: _floatCtrl,
                  builder: (context, _) {
                    final totalMs = _floatCtrl.value * 60000.0;

                    return Stack(
                      children: _leaves.map((leaf) {
                        final fadeProgress = ((totalMs - leaf.fadeDelayMs) / 500.0).clamp(0.0, 1.0);
                        final theta = (2 * pi * (totalMs / leaf.periodMs)) + (leaf.phase * 2 * pi);
                        final dx = leaf.ampX * sin(theta);
                        final dy = leaf.ampY * cos(theta);
                        final rot = (leaf.rotDeg * pi / 180.0) * sin(theta);

                        return Positioned(
                          left: leaf.x,
                          top: leaf.y,
                          width: leaf.w,
                          height: leaf.h,
                          child: RepaintBoundary(
                            child: Opacity(
                              opacity: fadeProgress,
                              child: Transform.translate(
                                offset: Offset(dx, dy),
                                child: Transform.rotate(
                                  angle: rot,
                                  child: Image.asset(
                                    'assets/splash/${leaf.file}',
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),

                // ── 3. Title Image (splash_title.png) ─────────────────────
                Positioned(
                  left: titleX,
                  top: titleY,
                  width: titleW,
                  height: titleH,
                  child: AnimatedBuilder(
                    animation: _titleEntranceCtrl,
                    builder: (context, _) {
                      final elapsedMs = _titleEntranceCtrl.value * (titleDelayMs + titleFadeInMs);
                      final titleOpacity = titleFadeInMs == 0
                          ? 1.0
                          : ((elapsedMs - titleDelayMs) / titleFadeInMs).clamp(0.0, 1.0);

                      return Opacity(
                        opacity: titleOpacity,
                        child: Transform.translate(
                          offset: const Offset(0, titleDy),
                          child: Transform.scale(
                            scale: titleScale,
                            alignment: Alignment.center,
                            child: Image.asset(
                              'assets/splash/splash_title.png',
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // ── 4. Logo Animation (splash_logo.png) ───────────────────
                Positioned(
                  left: logoX,
                  top: logoY,
                  width: logoW,
                  height: logoH,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_logoEntranceCtrl, _logoBreathCtrl]),
                    builder: (context, _) {
                      final entranceVal = _logoEntranceCtrl.value;
                      final opacity = entranceVal.clamp(0.0, 1.0);

                      final backCurveVal = Curves.easeOutBack.transform(entranceVal);
                      double scale = logoScaleFrom + (logoScaleTo - logoScaleFrom) * backCurveVal;
                      if (scale > 1.05) scale = 1.05;

                      if (entranceVal >= 1.0) {
                        final breathVal = _logoBreathCtrl.value;
                        final breathOffset = (breathVal * 2.0 - 1.0) * logoBreathAmount;
                        scale += breathOffset;
                      }

                      return Opacity(
                        opacity: opacity,
                        child: Transform.scale(
                          scale: scale,
                          child: Image.asset(
                            'assets/splash/splash_logo.png',
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // ── 5. Loading Bar & Leaf Icon ───────────────────────────
                Positioned(
                  left: barX,
                  top: barY,
                  width: barW,
                  height: barH,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Small leaf icon centered 26 design px above the bar
                      const Positioned(
                        top: -26,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Icon(
                            Icons.eco,
                            color: barLeafIconColor,
                            size: 26,
                          ),
                        ),
                      ),

                      // Bar Track
                      Container(
                        width: barW,
                        height: barH,
                        decoration: BoxDecoration(
                          color: barTrackColor,
                          borderRadius: BorderRadius.circular(barH / 2),
                        ),
                        child: AnimatedBuilder(
                          animation: _barCtrl,
                          builder: (context, _) {
                            final progress = _barCtrl.value.clamp(0.0, 1.0);
                            final fillWidth = barW * progress;

                            if (fillWidth <= 0) return const SizedBox.shrink();

                            return Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                width: fillWidth,
                                height: barH,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(barH / 2),
                                  gradient: const LinearGradient(
                                    colors: [
                                      barFillColorStart,
                                      barFillColorEnd,
                                    ],
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                  ),
                                ),
                              ),
                            );
                          },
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
    );
  }
}

class _LeafData {
  final String file;
  final double x;
  final double y;
  final double w;
  final double h;
  final double ampX;
  final double ampY;
  final double rotDeg;
  final double periodMs;
  final double phase;
  final double fadeDelayMs;

  const _LeafData(
    this.file,
    this.x,
    this.y,
    this.w,
    this.h,
    this.ampX,
    this.ampY,
    this.rotDeg,
    this.periodMs,
    this.phase,
    this.fadeDelayMs,
  );
}
