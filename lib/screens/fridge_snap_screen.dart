import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/circle_icon_button.dart';
import '../widgets/dashed_rounded_border_painter.dart';
import '../widgets/error_dialog.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/screen_title.dart';
import 'loading/fridge_scan_loading_screen.dart';

const double kImageMaxSide = 1024;
const int kImageQuality = 80;

/// The “Add more photos” card's shape and side padding. Selected photos are
/// sized to match the card's height.
const double _galleryAspectRatio = 1.72;
const double _galleryInset = 32;

const double _photoTileRadius = 18;

/// A picked photo plus the aspect ratio of the bytes as originally encoded, so
/// the thumbnail can keep the photo's own shape instead of being cropped.
class _SnapPhoto {
  const _SnapPhoto(this.bytes, this.aspectRatio);

  final Uint8List bytes;
  final double aspectRatio;
}

class FridgeSnapScreen extends StatefulWidget {
  const FridgeSnapScreen({super.key});
  @override
  State<FridgeSnapScreen> createState() => _FridgeSnapScreenState();
}

class _FridgeSnapScreenState extends State<FridgeSnapScreen> {
  final ImagePicker _picker = ImagePicker();
  final List<_SnapPhoto> _photos = <_SnapPhoto>[];

  Future<_SnapPhoto> _readPhoto(XFile file) async {
    final Uint8List bytes = await file.readAsBytes();
    final ui.Image image = await decodeImageFromList(bytes);
    final double aspectRatio = image.width / image.height;
    image.dispose();
    return _SnapPhoto(bytes, aspectRatio);
  }

  Future<void> _addFromGallery() async {
    try {
      final files = await _picker.pickMultiImage(
        maxWidth: kImageMaxSide,
        maxHeight: kImageMaxSide,
        imageQuality: kImageQuality,
      );
      if (files.isEmpty) return;
      final list = <_SnapPhoto>[for (final f in files) await _readPhoto(f)];
      if (!mounted) return;
      setState(() => _photos.addAll(list));
    } catch (e) {
      if (!mounted) return;
      await showErrorDialog(context, 'Could not open the gallery.\n$e');
    }
  }

  Future<void> _addFromCamera() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: kImageMaxSide,
        maxHeight: kImageMaxSide,
        imageQuality: kImageQuality,
      );
      if (file == null) return;
      final photo = await _readPhoto(file);
      if (!mounted) return;
      setState(() => _photos.add(photo));
    } catch (e) {
      if (!mounted) return;
      await showErrorDialog(context, 'Could not open the camera.\n$e');
    }
  }

  Future<void> _next() async {
    if (_photos.isEmpty) return;

    // The loading route performs the detection and replaces itself with the
    // review page. It only pops back here when it has nothing to show.
    final FridgeScanFailure? failure = await Navigator.of(context)
        .push<FridgeScanFailure>(
          MaterialPageRoute<FridgeScanFailure>(
            builder: (_) => FridgeScanLoadingScreen(
              photos: <Uint8List>[for (final photo in _photos) photo.bytes],
            ),
          ),
        );
    if (!mounted || failure == null) return;

    if (failure.error != null) {
      await showErrorDialog(context, 'Unexpected error: ${failure.error}');
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No food detected. Try another photo.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int n = _photos.length;
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: flatAppBar(),
        body: Column(
          children: <Widget>[
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    // The gallery card spans the content width minus its side
                    // insets, so this is the height the photo strip should use.
                    final double cardHeight =
                        (constraints.maxWidth - 2 * _galleryInset) /
                        _galleryAspectRatio;
                    return SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const ScreenTitle(
                            title: 'Take a snap of\nyour fridge \u{1F4F7}',
                            sub: 'Add a few photos: shelves, drawers and the door.',
                            padding: EdgeInsets.fromLTRB(32, 6, 32, 0),
                            titleSize: 30,
                            subSize: 18,
                            subWeight: FontWeight.w500,
                          ),
                          const SizedBox(height: 22),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: _galleryInset,
                            ),
                            child: _galleryBox(n),
                          ),
                          if (n > 0) ...<Widget>[
                            const SizedBox(height: 20),
                            _photoStrip(n, cardHeight),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            _footer(n),
          ],
        ),
      ),
    );
  }

  Widget _galleryBox(int n) {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        AspectRatio(
          aspectRatio: _galleryAspectRatio,
          child: Material(
            color: Colors.white.withValues(alpha: 0.24),
            borderRadius: BorderRadius.circular(26),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _addFromGallery,
              child: CustomPaint(
                painter: DashedRoundedBorderPainter(
                  radius: 26,
                  strokeWidth: 2,
                  dashLength: 10,
                  gapLength: 6,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.photo_camera_rounded,
                        size: 58,
                        color: kAccentSky,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        n == 0 ? 'Add from gallery' : 'Add more photos',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                          color: kAccent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        // Hand-drawn sun strokes tucked against the top-right corner, like the
        // little yellow marks in the reference design.
        Positioned(
          top: -12,
          right: 26,
          child: _sparkle(width: 9, height: 30, angle: 0.22, color: kSun),
        ),
        Positioned(
          top: 14,
          right: 4,
          child: _sparkle(width: 7, height: 21, angle: 0.95, color: kSunSoft),
        ),
      ],
    );
  }

  Widget _sparkle({
    required double width,
    required double height,
    required double angle,
    required Color color,
  }) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(width),
        ),
      ),
    );
  }

  /// The horizontal strip of selected photos, each as tall as the gallery
  /// card above it and as wide as its own image.
  Widget _photoStrip(int n, double tileHeight) {
    return SizedBox(
      height: tileHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: _galleryInset),
        itemCount: n,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => _photoTile(i, tileHeight),
      ),
    );
  }

  Widget _photoTile(int i, double height) {
    final _SnapPhoto photo = _photos[i];
    return SizedBox(
      width: height * photo.aspectRatio,
      height: height,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_photoTileRadius),
              child: Image.memory(
                photo.bytes,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              ),
            ),
          ),
          Positioned(
            top: 6,
            right: 6,
            child: Material(
              color: kBg,
              shape: const CircleBorder(side: BorderSide(color: kLine)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => setState(() => _photos.removeAt(i)),
                child: const Padding(
                  padding: EdgeInsets.all(5),
                  child: Icon(
                    LucideIcons.x,
                    size: 16,
                    color: kAccentDeep,
                    semanticLabel: 'Remove photo',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer(int n) {
    final bool hasPhotos = n > 0;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(34),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: kAccent.withValues(alpha: 0.10),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              CircleIconButton(
                icon: hasPhotos ? LucideIcons.trash : LucideIcons.camera,
                tooltip: hasPhotos ? 'Remove all photos' : 'Take a photo',
                size: 72,
                iconSize: 28,
                onTap: hasPhotos
                    ? () => setState(() => _photos.clear())
                    : _addFromCamera,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: PrimaryButton(
                  label: 'Next',
                  trailingIcon: LucideIcons.arrow_right,
                  height: 64,
                  borderRadius: 999,
                  textStyle: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    color: Colors.white,
                  ),
                  onTap: n == 0 ? null : _next,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
