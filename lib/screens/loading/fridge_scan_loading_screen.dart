import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../app_scope.dart';
import '../../services/picnic_api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/flat_app_bar.dart';
import '../review_items_screen.dart';

/// Why a scan ended without opening [ReviewItemsScreen].
///
/// `null` (no failure) is reported when the scan succeeded and the loading
/// page replaced itself with the review page. The loading page pops with one
/// of these only when the caller needs to explain what happened.
class FridgeScanFailure {
  const FridgeScanFailure.noItems() : error = null;
  const FridgeScanFailure.error(this.error);

  /// The caught error for an unexpected failure, or `null` when the scan
  /// simply found no food.
  final Object? error;
}

/// The waiting page for fridge detection.
///
/// This page owns the whole scan: it calls [detectFridgeItems], then replaces
/// itself with [ReviewItemsScreen] on success. Keeping the wait on its own
/// route means its visuals can change without touching the photo picker.
class FridgeScanLoadingScreen extends StatefulWidget {
  const FridgeScanLoadingScreen({super.key, required this.photos});

  /// The encoded photos, exactly as they were picked.
  final List<Uint8List> photos;

  @override
  State<FridgeScanLoadingScreen> createState() =>
      _FridgeScanLoadingScreenState();
}

class _FridgeScanLoadingScreenState extends State<FridgeScanLoadingScreen> {
  static const String _animationAsset =
      'assets/animations/mascot_snap_photo.mp4';
  static const Key _videoKey = Key('fridge-loading-video');
  static const double _fallbackAspectRatio = 16 / 9;

  late final VideoPlayerController _video;
  PicnicApi? _api;
  bool _started = false;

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
    _detect(_api!);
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
      // stays in place until the scan hands off to the next page.
    }
  }

  @override
  void dispose() {
    _video.dispose();
    super.dispose();
  }

  Future<void> _detect(PicnicApi api) async {
    try {
      final items = await api.scanFridge(widget.photos);
      if (!mounted) return;
      if (items.isEmpty) {
        Navigator.of(context).pop(const FridgeScanFailure.noItems());
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ReviewItemsScreen(items: items),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      Navigator.of(context).pop(FridgeScanFailure.error(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Loading pages use the shared soft-white canvas so nothing competes with
    // the waiting state (and so each one can be styled on its own).
    return Scaffold(
      backgroundColor: kLoadingBg,
      appBar: flatAppBar(),
      // The horizontal safe area is skipped so the video can run edge to edge
      // on the device; the copy below keeps its own 32px side padding.
      body: SafeArea(
        top: false,
        left: false,
        right: false,
        child: Center(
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
                        'Looking at your fridge\u2026',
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
                          'Finding the food in your photos so you can fix '
                          'anything we get wrong.',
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
        ),
      ),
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
