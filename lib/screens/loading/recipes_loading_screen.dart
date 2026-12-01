import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:video_player/video_player.dart';

import '../../app_scope.dart';
import '../../models/food_item.dart';
import '../../models/recipe.dart';
import '../../services/picnic_api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/flat_app_bar.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/screen_title.dart';
import '../recipes_screen.dart';

/// The waiting page for recipe generation.
///
/// This page owns the request: it calls [generateRecipes] and replaces itself
/// with [RecipesScreen] once the results are ready. Failures stay here so the
/// retry action, the copy and the visuals can be designed as one page.
class RecipesLoadingScreen extends StatefulWidget {
  const RecipesLoadingScreen({super.key, required this.items});

  /// The reviewed fridge items the recipes are built from.
  final List<FoodItem> items;

  @override
  State<RecipesLoadingScreen> createState() => _RecipesLoadingScreenState();
}

class _RecipesLoadingScreenState extends State<RecipesLoadingScreen> {
  static const String _animationAsset = 'assets/animations/writing.mp4';
  static const Key _videoKey = Key('recipes-loading-video');
  static const double _fallbackAspectRatio = 16 / 9;

  static const TextStyle _titleStyle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: kInk,
  );
  static const TextStyle _bodyStyle = TextStyle(
    fontSize: 12,
    height: 1.4,
    color: kMuted,
  );

  late final VideoPlayerController _video;
  PicnicApi? _api;
  bool _started = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _video = VideoPlayerController.asset(_animationAsset);
    _startVideo();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _api = AppScope.of(context).api;
    _load(_api!);
  }

  Future<void> _startVideo() async {
    try {
      await _video.initialize();
      if (!mounted) return;
      await _video.setLooping(true);
      await _video.setVolume(0);
      await _video.play();
      if (mounted) setState(() {});
    } catch (_) {
      // If the platform cannot play the asset, the white placeholder simply
      // stays in place until the request hands off to the next page.
    }
  }

  @override
  void dispose() {
    _video.dispose();
    super.dispose();
  }

  Future<void> _load(PicnicApi api) async {
    if (_error != null) setState(() => _error = null);
    try {
      final RecipeResult result = await api.suggestRecipes(
        widget.items.map((FoodItem item) => item.name).toList(growable: false),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => RecipesScreen(
            result: result,
            pantry: widget.items
                .map((FoodItem item) => item.name)
                .toList(growable: false),
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = 'Could not build recipes. Check your connection.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Loading pages use the shared soft-white canvas so nothing competes with
    // the waiting state (and so each one can be styled on its own).
    return Scaffold(
      backgroundColor: kLoadingBg,
      appBar: flatAppBar(),
      body: _error == null
          // The horizontal safe area is skipped so the video can run edge to
          // edge on the device; the copy below keeps its own 32px side padding.
          ? SafeArea(
              top: false,
              left: false,
              right: false,
              child: _loadingState(),
            )
          : SafeArea(child: _errorState()),
    );
  }

  Widget _loadingState() {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _videoArea(),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 24, 32, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text(
                    'Building your recipes',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: kInk,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: const Text(
                      'Researching the web and creating fresh recipes around '
                      'what is already in your fridge.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: kMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorState() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const ScreenTitle(step: 'Step 3 of 3', title: 'Your recipes'),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: 272,
                child: _SurfaceCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: kAlertBg,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.circle_exclamation_point,
                          size: 22,
                          color: kAlert,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'We couldn\u2019t build recipes',
                        style: _titleStyle,
                      ),
                      const SizedBox(height: 8),
                      Text(_error!, style: _bodyStyle),
                      const SizedBox(height: 16),
                      PrimaryButton(label: 'Retry', onTap: () => _load(_api!)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Full-bleed video: the SizedBox takes the device width, and the aspect
  /// ratio gives it the matching height.
  Widget _videoArea() {
    final bool ready = _video.value.isInitialized;
    return SizedBox(
      key: _videoKey,
      width: double.infinity,
      child: AspectRatio(
        aspectRatio: ready ? _video.value.aspectRatio : _fallbackAspectRatio,
        child: ready
            ? ShaderMask(
                // Dissolves the clip's top and bottom edges into the page so
                // the video does not end on hard horizontal seams.
                shaderCallback: (Rect bounds) {
                  return const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Color(0x00FFFFFF),
                      Color(0xFFFFFFFF),
                      Color(0xFFFFFFFF),
                      Color(0x00FFFFFF),
                    ],
                    stops: <double>[0, 0.14, 0.86, 1],
                  ).createShader(bounds);
                },
                blendMode: BlendMode.dstIn,
                child: VideoPlayer(_video),
              )
            : const ColoredBox(color: kLoadingBg),
      ),
    );
  }
}

/// Same surface treatment as the recipe cards: white, hairline border,
/// soft blue shadow and rounded corners.
class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: kBg,
      elevation: 6,
      shadowColor: kAccent.withValues(alpha: 0.24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusLg),
        side: const BorderSide(color: kLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(12), child: child),
    );
  }
}
