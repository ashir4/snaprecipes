import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../../core/constants/bunny_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../models/recipe.dart';

/// Top video section supporting Bunny Stream (HLS), YouTube iframe, or poster image.
class VideoSection extends StatefulWidget {
  final Recipe recipe;
  final VoidCallback onBackTap;
  final bool isFavorite;
  final VoidCallback? onFavoriteTap;
  final VoidCallback? onSaveToCookbookTap;
  final VoidCallback? onEditTap;
  final VoidCallback? onDeleteTap;
  final bool isFeaturedToday;
  final VoidCallback? onFeaturedTap;

  const VideoSection({
    super.key,
    required this.recipe,
    required this.onBackTap,
    this.isFavorite = false,
    this.onFavoriteTap,
    this.onSaveToCookbookTap,
    this.onEditTap,
    this.onDeleteTap,
    this.isFeaturedToday = false,
    this.onFeaturedTap,
  });

  @override
  State<VideoSection> createState() => _VideoSectionState();
}

class _VideoSectionState extends State<VideoSection>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // YouTube player
  YoutubePlayerController? _ytController;

  // Bunny Stream player
  VideoPlayerController? _bunnyVideoCtrl;
  ChewieController? _chewieCtrl;

  bool _isPlaying = false;
  bool _isBunnyInitializing = false;
  bool _hasError = false;
  bool _isMuted = false;

  late final AnimationController _iconFade;

  bool get _hasBunny =>
      widget.recipe.bunnyVideoId != null &&
      widget.recipe.bunnyVideoId!.trim().isNotEmpty;

  bool get _hasYouTube =>
      widget.recipe.youtubeVideoId != null &&
      widget.recipe.youtubeVideoId!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _iconFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _bunnyVideoCtrl?.pause();
      _ytController?.pauseVideo();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _iconFade.dispose();
    _ytController?.close();
    _chewieCtrl?.dispose();
    _bunnyVideoCtrl?.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  void _startVideo() {
    if (_hasBunny) {
      _startBunny(widget.recipe.bunnyVideoId!.trim());
    } else if (_hasYouTube) {
      _startYouTube(widget.recipe.youtubeVideoId!.trim());
    }
  }

  Future<void> _startBunny(String bunnyId) async {
    setState(() {
      _isPlaying = true;
      _isBunnyInitializing = true;
      _hasError = false;
    });

    try {
      final hlsUrl = bunnyHlsUrl(bunnyId);
      _bunnyVideoCtrl?.dispose();
      _chewieCtrl?.dispose();

      final controller = VideoPlayerController.networkUrl(Uri.parse(hlsUrl));
      _bunnyVideoCtrl = controller;
      await controller.initialize();

      double aspectRatio = 16 / 9;
      if (controller.value.aspectRatio > 0) {
        aspectRatio = controller.value.aspectRatio;
      }

      _chewieCtrl = ChewieController(
        videoPlayerController: controller,
        autoPlay: true,
        looping: true,
        aspectRatio: aspectRatio,
        allowFullScreen: false,
        allowMuting: true,
        showControls: true,
        materialProgressColors: ChewieProgressColors(
          playedColor: AppColors.sagePrimary,
          handleColor: AppColors.sagePrimary,
          backgroundColor: Colors.white24,
          bufferedColor: Colors.white38,
        ),
      );

      if (mounted) {
        setState(() {
          _isBunnyInitializing = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isBunnyInitializing = false;
          _hasError = true;
        });
      }
    }
  }

  void _startYouTube(String ytId) {
    try {
      _ytController ??= YoutubePlayerController.fromVideoId(
        videoId: ytId,
        autoPlay: true,
        params: const YoutubePlayerParams(
          showControls: false,
          showFullscreenButton: false,
          mute: false,
          loop: true,
          playsInline: true,
          strictRelatedVideos: true,
          enableCaption: false,
          showVideoAnnotations: false,
        ),
      );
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

  void _toggleYtPlayPause(PlayerState playerState) {
    final ctrl = _ytController;
    if (ctrl == null) return;

    if (playerState == PlayerState.playing) {
      ctrl.pauseVideo();
    } else {
      ctrl.playVideo();
    }

    _iconFade.forward(from: 0).then((_) {
      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted) _iconFade.reverse();
      });
    });
  }

  void _toggleYtMute() {
    final ctrl = _ytController;
    if (ctrl == null) return;
    if (_isMuted) {
      ctrl.unMute();
      setState(() => _isMuted = false);
    } else {
      ctrl.mute();
      setState(() => _isMuted = true);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final maxVideoHeight = screenHeight * 0.60;

    return SizedBox(
      height: maxVideoHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Layer 1: Player or Poster ────────────────────────────────────
          if (_isPlaying) ...[
            if (_hasBunny) _buildBunnyPlayerLayer() else if (_hasYouTube) _buildYtPlayerLayer(),
          ] else
            _buildPosterLayer(),

          // ── Layer 2: Floating Navigation Controls ─────────────────────────
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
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
                    if (widget.onFeaturedTap != null ||
                        widget.onEditTap != null ||
                        widget.onDeleteTap != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.onFeaturedTap != null) ...[
                            _FloatingActionButton(
                              icon: widget.isFeaturedToday
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              iconColor: widget.isFeaturedToday
                                  ? Colors.amber.shade700
                                  : AppColors.sagePrimary,
                              iconSize: 20,
                              onTap: widget.onFeaturedTap!,
                            ),
                            const SizedBox(width: 8),
                          ],
                          if (widget.onEditTap != null) ...[
                            _FloatingActionButton(
                              icon: Icons.edit_outlined,
                              iconColor: AppColors.sagePrimary,
                              iconSize: 20,
                              onTap: widget.onEditTap!,
                            ),
                            const SizedBox(width: 8),
                          ],
                          if (widget.onDeleteTap != null) ...[
                            _FloatingActionButton(
                              icon: Icons.delete_outline_rounded,
                              iconColor: Colors.red,
                              iconSize: 20,
                              onTap: widget.onDeleteTap!,
                            ),
                          ],
                        ],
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

  // ── Bunny Player Layer ───────────────────────────────────────────────────

  Widget _buildBunnyPlayerLayer() {
    if (_isBunnyInitializing) {
      return Container(
        color: Colors.black,
        child: const Center(
          child: CircularProgressIndicator(color: AppColors.sagePrimary),
        ),
      );
    }

    if (_hasError || _chewieCtrl == null) {
      return _buildErrorOverlay();
    }

    return Container(
      color: Colors.black,
      child: Chewie(controller: _chewieCtrl!),
    );
  }

  // ── YouTube Player Layer ──────────────────────────────────────────────────

  Widget _buildYtPlayerLayer() {
    final ctrl = _ytController!;

    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          color: Colors.black,
          child: YoutubePlayer(
            controller: ctrl,
            aspectRatio: 16 / 9,
          ),
        ),
        YoutubeValueBuilder(
          controller: ctrl,
          builder: (context, value) {
            final playerState = value.playerState;
            final isActuallyPlaying = playerState == PlayerState.playing;
            final isBuffering = playerState == PlayerState.buffering;

            return Stack(
              fit: StackFit.expand,
              children: [
                if (isBuffering)
                  const Center(
                    child: CircularProgressIndicator(color: AppColors.sagePrimary),
                  ),
                Positioned.fill(
                  bottom: 44,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () => _toggleYtPlayPause(playerState),
                    child: Center(
                      child: FadeTransition(
                        opacity: _iconFade,
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: AppColors.sagePrimary.withAlpha(220),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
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
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _VideoBottomBar(
            controller: ctrl,
            isMuted: _isMuted,
            onToggleMute: _toggleYtMute,
          ),
        ),
      ],
    );
  }

  // ── Poster Layer ─────────────────────────────────────────────────────────

  Widget _buildPosterLayer() {
    final hasVideo = _hasBunny || _hasYouTube;

    return Stack(
      fit: StackFit.expand,
      children: [
        AppNetworkImage(
          imageUrl: widget.recipe.displayImage,
          fit: BoxFit.cover,
        ),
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
        if (hasVideo && !_hasError)
          Center(
            child: GestureDetector(
              onTap: _startVideo,
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: AppColors.sagePrimary.withAlpha(230),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(60),
                      blurRadius: 18,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 44,
                ),
              ),
            ),
          ),
        if (_hasError) _buildErrorOverlay(),
      ],
    );
  }

  Widget _buildErrorOverlay() {
    return Container(
      color: Colors.black87,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded,
                  color: Colors.white70, size: 36),
              const SizedBox(height: 10),
              const Text(
                'Video needs internet',
                style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _startVideo,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.sagePrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
          Expanded(
            child: StreamBuilder<YoutubeVideoState>(
              stream: controller.videoStateStream,
              builder: (context, snapshot) {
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
