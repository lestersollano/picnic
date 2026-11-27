import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:image_picker/image_picker.dart';

import '../services/fridge_service.dart';
import '../theme/app_theme.dart';
import '../widgets/dashed_rounded_border_painter.dart';
import '../widgets/error_dialog.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/screen_title.dart';
import '../widgets/square_button.dart';
import 'review_items_screen.dart';

const double kImageMaxSide = 1024;
const int kImageQuality = 80;

class FridgeSnapScreen extends StatefulWidget {
  const FridgeSnapScreen({super.key});
  @override
  State<FridgeSnapScreen> createState() => _FridgeSnapScreenState();
}

class _FridgeSnapScreenState extends State<FridgeSnapScreen> {
  final ImagePicker _picker = ImagePicker();
  final List<Uint8List> _photos = <Uint8List>[];
  bool _busy = false;

  Future<void> _addFromGallery() async {
    if (_busy) return;
    try {
      final files = await _picker.pickMultiImage(
        maxWidth: kImageMaxSide,
        maxHeight: kImageMaxSide,
        imageQuality: kImageQuality,
      );
      if (files.isEmpty) return;
      final list = <Uint8List>[for (final f in files) await f.readAsBytes()];
      if (!mounted) return;
      setState(() => _photos.addAll(list));
    } catch (e) {
      if (!mounted) return;
      await showErrorDialog(context, 'Could not open the gallery.\n$e');
    }
  }

  Future<void> _addFromCamera() async {
    if (_busy) return;
    try {
      final file = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: kImageMaxSide,
        maxHeight: kImageMaxSide,
        imageQuality: kImageQuality,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => _photos.add(bytes));
    } catch (e) {
      if (!mounted) return;
      await showErrorDialog(context, 'Could not open the camera.\n$e');
    }
  }

  Future<void> _next() async {
    if (_photos.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final items = await detectFridgeItems(_photos);
      if (!mounted) return;
      setState(() => _busy = false);
      if (items.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No food detected. Try another photo.')),
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReviewItemsScreen(items: items),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showErrorDialog(context, 'Unexpected error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = _photos.length;
    return Scaffold(
      backgroundColor: kBg,
      appBar: flatAppBar(),
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            Column(
              children: <Widget>[
                const SizedBox(height: 24),
                const ScreenTitle(
                  step: 'Step 1 of 3',
                  title: 'Take a snap of your fridge',
                  sub: 'Add a few photos: shelves, drawers and the door.',
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: n + 1,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                    itemBuilder: (_, i) => i < n ? _photoTile(i) : _addTile(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Row(
                    children: <Widget>[
                      SquareButton(
                        icon: LucideIcons.camera,
                        tooltip: 'Open camera',
                        onTap: _busy ? null : _addFromCamera,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PrimaryButton(
                          label: n == 0
                              ? 'Next'
                              : 'Next · $n photo${n == 1 ? '' : 's'}',
                          onTap: (n == 0 || _busy) ? null : _next,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_busy)
              const Positioned.fill(
                child: ColoredBox(
                  color: Color(0xF2FFFFFF),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        CircularProgressIndicator(color: kAccent),
                        SizedBox(height: 16),
                        Text(
                          'Looking at your fridge...',
                          style: TextStyle(fontSize: 16, color: kInk),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _photoTile(int i) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(kRadius),
          child: Image.memory(
            _photos[i],
            fit: BoxFit.cover,
            gaplessPlayback: true,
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
                padding: EdgeInsets.all(6),
                child: Icon(
                  LucideIcons.x,
                  size: 18,
                  color: kAccentDeep,
                  semanticLabel: 'Remove photo',
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _addTile() {
    return InkWell(
      borderRadius: BorderRadius.circular(kRadius),
      onTap: _busy ? null : _addFromGallery,
      child: CustomPaint(
        painter: DashedRoundedBorderPainter(),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(LucideIcons.plus, size: 30, color: kAccent),
              SizedBox(height: 6),
              Text(
                'Add from gallery',
                style: TextStyle(fontSize: 13, color: kMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
