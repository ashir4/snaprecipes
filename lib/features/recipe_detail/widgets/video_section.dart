import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../models/recipe.dart';

/// Top video section — YouTube iframe with themed overlay controls,
/// thumbnail poster before first play, error state, floating nav buttons.
class VideoSection extends StatefulWidget {
  final Recipe recipe;
  final VoidCallback onBackTap;
  final bool isFavorite;
  final VoidCallback onFavoriteTap;
  final VoidCallback onSaveToCookbookTap;

  const VideoSection({
    super.key,
    required this.recipe,
    required this.onBackTap,
    required this.isFavorite,
    required this.onFavoriteTap,
    required this.onSaveToCookbookTap,
  });

  @override
  State<VideoSection> createState() => _VideoSectionState();
}

class _VideoSectionState extends State<VideoSection>
    with SingleTickerProviderStateMixin {
  YoutubePlayerController? _controller;

  /// True after the user taps play for the first time — switches poster → iframe.
  bool _isPlaying = false;

  /// Set to true when the iframe itself reports an error.
  bool _hasError = false;

  /// Mute state tracked locally (controller.isMuted is async; we update this
  /// whenever we call mute() / unMute()).
  bool _isMuted = false;

  /// Controls the brief fade-in/fade-out of the centered play/pause icon.
  late final AnimationController _iconFade;

  String? get _videoId => widget.recipe.youtubeVideoId;

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _iconFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
  }

  @override
  void dispose() {
    _iconFade.dispose();
    _controller?.close();
    super.dispose();
  }

  // ── Controller factory ────────────────────────────────────────────────────

  YoutubePlayerController _buildController(String id) {
    return YoutubePlayerController.fromVideoId(
      videoId: id,
      autoPlay: true,
      params: const YoutubePlayerParams(
        showControls: false,
        showFullscreenButton: false,
        mute: false,
        loop: true,
        playsInline: true,
        strictRelatedVideos: true,
        // Disable captions: enableCaption is the real param name in this package
        enableCaption: false,
        // Disable annotations via showVideoAnnotations (maps to iv_load_policy=3)
        showVideoAnnotations: false,
      ),
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  void _startVideo() {
    final id = _videoId;
    if (id == null || id.isEmpty) return;
    try {
      _controller ??= _buildController(id);
      if (mounted) {
        setState(() {
          _isPlaying = true;
          _hasError = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _hasError = true);
    }
  }

  /// Toggle play/pause based on the current [playerState] from [YoutubePlayerValue].
  void _togglePlayPause(PlayerState playerState) {
    final ctrl = _controller;
    if (ctrl == null) return;

    if (playerState == PlayerState.playing) {
      ctrl.pauseVideo();
    } else {
      ctrl.playVideo();
    }

    // Flash the icon, then fade it out after a short delay.
    _iconFade.forward(from: 0).then((_) {
      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted) _iconFade.reverse();
      });
    });
  }

  void _toggleMute() {
    final ctrl = _controller;
    if (ctrl == null) return;
    if (_isMuted) {
      ctrl.unMute();
      setState(() => _isMuted = false);
    } else {
      ctrl.mute();
      setState(() => _isMuted = true);
    }
  }

  Future<void> _openOnYouTube() async {
    final id = _videoId;
    if (id == null || id.isEmpty) return;
    final uri = Uri.parse('https://www.youtube.com/watch?v=$id');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final maxVideoHeight = screenHeight * 0.45;

    return SizedBox(
      height: maxVideoHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Layer 1: iframe player or poster ──────────────────────────────
          if (_isPlaying && _controller != null)
            _buildPlayerLayer()
          else
            _buildPosterLayer(),

          // ── Layer 2: Floating navigation buttons (unchanged) ─────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _FloatingActionButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    iconSize: 18,
                    onTap: widget.onBackTap,
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _FloatingActionButton(
                        icon: Icons.bookmark_add_outlined,
                        iconColor: AppColors.darkForestGreen,
                        iconSize: 20,
                        onTap: widget.onSaveToCookbookTap,
                      ),
                      const SizedBox(width: 8),
                      _FloatingActionButton(
                        icon: widget.isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        iconColor: widget.isFavorite
                            ? AppColors.favoriteRed
                            : AppColors.darkForestGreen,
                        iconSize: 22,
                        onTap: widget.onFavoriteTap,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Player layer (after first play) ──────────────────────────────────────

  Widget _buildPlayerLayer() {
    final ctrl = _controller!;

    return Stack(
      fit: StackFit.expand,
      children: [
        // ── The iframe ────────────────────────────────────────────────────
        Container(
          color: Colors.black,
          child: YoutubePlayer(
            controller: ctrl,
            aspectRatio: 16 / 9,
          ),
        ),

        // ── Overlay controls driven by YoutubeValueBuilder ────────────────
        // YoutubeValueBuilder listens to ctrl.stream (YoutubePlayerValue)
        // for playerState changes only.
        YoutubeValueBuilder(
          controller: ctrl,
          builder: (context, value) {
            final playerState = value.playerState;
            final isActuallyPlaying = playerState == PlayerState.playing;
            final isBuffering = playerState == PlayerState.buffering;

            return Stack(
              fit: StackFit.expand,
              children: [
                // ── Buffering spinner ───────────────────────────────────
                if (isBuffering)
                  const Center(
                    child: SizedBox(
                      width: 36,
                      height: 36,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white70,
                      ),
                    ),
                  ),

                // ── Tap-to-play/pause overlay ───────────────────────────
                Positioned.fill(
                  bottom: 44, // leave room for the bottom bar
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () => _togglePlayPause(playerState),
                    child: Center(
                      child: FadeTransition(
                        opacity: _iconFade,
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: AppColors.sagePrimary.withAlpha(220),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withAlpha(60),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                            border:
                                Border.all(color: Colors.white, width: 2),
                          ),
                          child: Icon(
                            isActuallyPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 36,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),

        // ── Bottom bar: progress (from videoStateStream) + mute ──────────
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _VideoBottomBar(
            controller: ctrl,
            isMuted: _isMuted,
            onToggleMute: _toggleMute,
          ),
        ),
      ],
    );
  }

  // ── Poster layer (before first play) ─────────────────────────────────────

  Widget _buildPosterLayer() {
    final hasVideoId = _videoId != null && _videoId!.isNotEmpty;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Thumbnail image
        AppNetworkImage(
          imageUrl: widget.recipe.imageUrl,
          youtubeVideoId: _videoId,
          fit: BoxFit.cover,
        ),

        // Gradient vignette
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withAlpha(90),
                Colors.transparent,
                Colors.black.withAlpha(120),
              ],
            ),
          ),
        ),

        // Play button — only when there's a YouTube video ID
        if (hasVideoId && !_hasError)
          Center(
            child: GestureDetector(
              onTap: _startVideo,
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: AppColors.sagePrimary.withAlpha(230),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(60),
                      blurRadius: 18,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 44,
                ),
              ),
            ),
          ),

        // Error overlay
        if (_hasError)
          Positioned(
            bottom: 16,
            left: 20,
            right: 20,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(180),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.info_outline_rounded,
                      color: Colors.white70, size: 16),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Video unavailable',
                      style: TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: _openOnYouTube,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Open on YouTube',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                        decorationColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ===========================================================================
// Bottom bar: progress from videoStateStream + mute button
// Uses a StreamBuilder on controller.videoStateStream (YoutubeVideoState)
// for real-time position, and controller.metadata.duration for total.
// ===========================================================================

class _VideoBottomBar extends StatelessWidget {
  final YoutubePlayerController controller;
  final bool isMuted;
  final VoidCallback onToggleMute;

  const _VideoBottomBar({
    required this.controller,
    required this.isMuted,
    required this.onToggleMute,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.black.withAlpha(140),
          ],
        ),
      ),
      padding: const EdgeInsets.only(left: 4, right: 8, bottom: 6, top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // ── Progress slider driven by videoStateStream ──────────────────
          Expanded(
            child: StreamBuilder<YoutubeVideoState>(
              stream: controller.videoStateStream,
              builder: (context, snapshot) {
                // Total duration from metadata (available once video loads)
                final totalSecs = controller.metadata.duration.inSeconds
                    .toDouble()
                    .clamp(1.0, double.infinity);

                final currentSecs = snapshot.hasData
                    ? snapshot.data!.position.inSeconds
                        .toDouble()
                        .clamp(0.0, totalSecs)
                    : 0.0;

                return SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 2.5,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 5),
                    overlayShape:
                        const RoundSliderOverlayShape(overlayRadius: 12),
                    activeTrackColor: AppColors.sagePrimary,
                    inactiveTrackColor: Colors.white.withAlpha(60),
                    thumbColor: AppColors.sagePrimary,
                    overlayColor: AppColors.sagePrimary.withAlpha(50),
                  ),
                  child: Slider(
                    value: currentSecs,
                    min: 0.0,
                    max: totalSecs,
                    onChanged: (secs) => controller.seekTo(
                      seconds: secs,
                      allowSeekAhead: true,
                    ),
                  ),
                );
              },
            ),
          ),

          // ── Mute / unmute button ────────────────────────────────────────
          GestureDetector(
            onTap: onToggleMute,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(30),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: Colors.white,
                size: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// Floating nav button (unchanged)
// ===========================================================================

class _FloatingActionButton extends StatelessWidget {
  final IconData icon;
  final double iconSize;
  final Color? iconColor;
  final VoidCallback onTap;

  const _FloatingActionButton({
    required this.icon,
    required this.onTap,
    this.iconSize = 20,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withAlpha(225),
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black.withAlpha(50),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(
            icon,
            size: iconSize,
            color: iconColor ?? AppColors.darkForestGreen,
          ),
        ),
      ),
    );
  }
}
