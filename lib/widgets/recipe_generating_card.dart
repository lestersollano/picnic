import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:video_player/video_player.dart';

import '../theme/app_theme.dart';
import 'recipe_card.dart';

/// The placeholder card shown at the end of a recipe strip while Picnic AI
/// writes another recipe. The writing clip is cropped to fill the same card
/// footprint as [RecipeCard].
///
/// When the request fails the card morphs into a retry card in place, so the
/// user can try the same swipe action again without leaving the results page.
class RecipeGeneratingCard extends StatefulWidget {
  const RecipeGeneratingCard({super.key, this.errorMessage, this.onRetry});

  /// When non-null, the card shows this error and a retry action instead of the
  /// writing spinner.
  final String? errorMessage;
  final VoidCallback? onRetry;

  @override
  State<RecipeGeneratingCard> createState() => _RecipeGeneratingCardState();
}

class _RecipeGeneratingCardState extends State<RecipeGeneratingCard> {
  static const String _asset = 'assets/animations/writing.mp4';

  late final VideoPlayerController _video = VideoPlayerController.asset(_asset);

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      await _video.initialize();
      if (!mounted) return;
      await _video.setLooping(true);
      await _video.setVolume(0);
      await _video.play();
      if (mounted) setState(() {});
    } catch (_) {
      // The placeholder stays visible if the platform cannot play the asset.
    }
  }

  @override
  void dispose() {
    _video.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool ready = _video.value.isInitialized;
    final String? error = widget.errorMessage;
    return SizedBox(
      key: const Key('recipe-generating-card'),
      width: RecipeCard.width,
      child: Material(
        color: kBg,
        elevation: 6,
        shadowColor: kAccent.withValues(alpha: 0.24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRadiusLg),
          side: const BorderSide(color: kLine),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Every child is positioned so the video never contributes an
            // intrinsic height to the row. The card takes its height from the
            // neighbouring recipe cards, and the clip is cropped to fit.
            Positioned.fill(
              child: ready
                  ? FittedBox(
                      fit: BoxFit.cover,
                      clipBehavior: Clip.hardEdge,
                      child: SizedBox(
                        width: _video.value.size.width,
                        height: _video.value.size.height,
                        child: VideoPlayer(_video),
                      ),
                    )
                  : const ColoredBox(color: kPh),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Color(0x33000000), Color(0xB8000000)],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: error == null ? _writingContent() : _errorContent(error),
            ),
          ],
        ),
      ),
    );
  }

  Widget _writingContent() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.6, color: kBg),
            ),
            SizedBox(height: 14),
            Text(
              'Writing a new recipe',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: kBg,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Picnic AI is adding one more idea.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Color(0xD9FFFFFF),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorContent(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: Color(0x33FFFFFF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.circle_exclamation_point,
                size: 22,
                color: kBg,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Couldn\u2019t write that one',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: kBg,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Color(0xD9FFFFFF),
              ),
            ),
            const SizedBox(height: 16),
            Material(
              color: kBg,
              borderRadius: BorderRadius.circular(999),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('recipe-generating-card-retry'),
                onTap: widget.onRetry,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                  child: Text(
                    'Try again',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: kInk,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
