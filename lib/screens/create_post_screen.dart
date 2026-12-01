import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:image_picker/image_picker.dart';

import '../app_scope.dart';
import '../models/feed_post.dart';
import '../models/recipe.dart';
import '../services/picnic_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_toast.dart';
import '../widgets/dashed_rounded_border_painter.dart';
import '../widgets/error_dialog.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/image_reveal.dart';
import '../widgets/primary_button.dart';
import '../widgets/remote_image.dart';
import '../widgets/screen_title.dart';

const double _kPhotoMaxSide = 1024;
const int _kPhotoQuality = 80;
const int _kMaxPhotos = 6;

class _DraftPhoto {
  const _DraftPhoto(this.bytes, this.name);
  final Uint8List bytes;
  final String name;
}

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _caption = TextEditingController();
  final List<_DraftPhoto> _photos = <_DraftPhoto>[];

  PicnicApi? _api;
  bool _started = false;
  bool _loadingRecipes = true;
  bool _publishing = false;
  String? _recipesError;
  String? _publishError;
  String? _progress;
  List<Recipe> _recipes = <Recipe>[];
  Recipe? _selected;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _api = AppScope.of(context).api;
    _loadRecipes();
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _loadRecipes() async {
    final PicnicApi? api = _api;
    if (api == null) return;
    setState(() {
      _loadingRecipes = true;
      _recipesError = null;
    });
    try {
      final List<Recipe> recipes = await api.fetchRecipes();
      if (!mounted) return;
      setState(() {
        _recipes = recipes;
        _loadingRecipes = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _recipesError = error.message;
        _loadingRecipes = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _recipesError = 'Could not load the recipe library.';
        _loadingRecipes = false;
      });
    }
  }

  Future<void> _addFromGallery() async {
    if (_photos.length >= _kMaxPhotos) return;
    try {
      final List<XFile> files = await _picker.pickMultiImage(
        maxWidth: _kPhotoMaxSide,
        maxHeight: _kPhotoMaxSide,
        imageQuality: _kPhotoQuality,
      );
      if (files.isEmpty || !mounted) return;
      final int room = _kMaxPhotos - _photos.length;
      final List<XFile> selected = files.take(room).toList(growable: false);
      final List<_DraftPhoto> drafts = <_DraftPhoto>[
        for (final XFile file in selected)
          _DraftPhoto(await file.readAsBytes(), file.name),
      ];
      if (!mounted) return;
      setState(() => _photos.addAll(drafts));
    } catch (error) {
      if (mounted) {
        await showErrorDialog(context, 'Could not open the gallery.\n$error');
      }
    }
  }

  Future<void> _addFromCamera() async {
    if (_photos.length >= _kMaxPhotos) return;
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: _kPhotoMaxSide,
        maxHeight: _kPhotoMaxSide,
        imageQuality: _kPhotoQuality,
      );
      if (file == null || !mounted) return;
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => _photos.add(_DraftPhoto(bytes, file.name)));
    } catch (error) {
      if (mounted) {
        await showErrorDialog(context, 'Could not open the camera.\n$error');
      }
    }
  }

  Future<void> _pickRecipe() async {
    if (_loadingRecipes) return;
    if (_recipesError != null) {
      await _loadRecipes();
      return;
    }
    final Recipe? picked = await showModalBottomSheet<Recipe>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kBg,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.72,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.fromLTRB(24, 0, 24, 6),
                  child: Text(
                    'Choose a recipe',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: kInk,
                    ),
                  ),
                ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _recipes.length,
                    itemBuilder: (BuildContext context, int index) {
                      final Recipe recipe = _recipes[index];
                      final bool selected = recipe.id == _selected?.id;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                        ),
                        leading: SizedBox(
                          width: 52,
                          height: 52,
                          child: RemoteImage(url: recipe.imageUrl, radius: 10),
                        ),
                        title: Text(
                          recipe.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: kInk,
                          ),
                        ),
                        subtitle: Text(
                          '${recipe.cookTimeMinutes} min · ${recipe.calories} kcal',
                          style: const TextStyle(fontSize: 11.5, color: kMuted),
                        ),
                        trailing: selected
                            ? const Icon(
                                LucideIcons.check,
                                color: kAccent,
                                size: 20,
                              )
                            : null,
                        onTap: () => Navigator.of(context).pop(recipe),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
    if (picked != null && mounted) setState(() => _selected = picked);
  }

  Future<void> _publish() async {
    final PicnicApi? api = _api;
    if (api == null || _publishing) return;
    if (_selected == null) {
      _snack('Choose a recipe first.');
      return;
    }
    setState(() {
      _publishing = true;
      _publishError = null;
      _progress = _photos.isEmpty ? null : 'Uploading 0 of ${_photos.length}…';
    });
    try {
      final List<String> keys = <String>[];
      for (int i = 0; i < _photos.length; i++) {
        if (mounted) {
          setState(() {
            _progress = 'Uploading ${i + 1} of ${_photos.length}…';
          });
        }
        final UploadedImage image = await api.uploadImage(
          _photos[i].bytes,
          filename: _photos[i].name,
        );
        keys.add(image.key);
      }
      if (mounted) setState(() => _progress = 'Publishing…');
      await api.createPost(
        recipeId: _selected!.id,
        caption: _caption.text,
        imageKeys: keys,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _publishing = false;
        _progress = null;
        _publishError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _publishing = false;
        _progress = null;
        _publishError = 'Could not publish your post. Try again.';
      });
    }
  }

  void _snack(String message) {
    showAppToast(context, message);
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: flatAppBar(),
        body: SafeArea(
          child: Column(
            children: <Widget>[
              const ScreenTitle(
                title: 'Share a dish',
                sub: 'Pick something you cooked from the recipe library and show it off.',
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _label('Recipe'),
                      const SizedBox(height: 8),
                      _recipePicker(),
                      const SizedBox(height: 20),
                      _label('Caption'),
                      const SizedBox(height: 8),
                      TextField(
                        key: const Key('post-caption'),
                        controller: _caption,
                        minLines: 3,
                        maxLines: 6,
                        maxLength: 2200,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          hintText: 'What did you make? Any tips?',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _label('Photos'),
                      const SizedBox(height: 8),
                      _photosGrid(),
                      if (_publishError != null) ...<Widget>[
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: kAlertBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: kBlush),
                          ),
                          child: Text(
                            _publishError!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.35,
                              color: kAlert,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: PrimaryButton(
                    label: _progress ?? 'Publish post',
                    onTap: _publishing ? null : _publish,
                    trailingIcon: _publishing ? null : LucideIcons.arrow_right,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
        color: kMuted,
      ),
    );
  }

  Widget _recipePicker() {
    if (_loadingRecipes) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
        ),
      );
    }
    if (_recipesError != null) {
      return _surface(
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _recipesError!,
                style: const TextStyle(fontSize: 12.5, color: kAlert),
              ),
            ),
            TextButton(onPressed: _loadRecipes, child: const Text('Retry')),
          ],
        ),
      );
    }
    final Recipe? recipe = _selected;
    return Material(
      color: kBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadius),
        side: BorderSide(color: recipe == null ? kLine : kAccentLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _pickRecipe,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: <Widget>[
              if (recipe != null) ...<Widget>[
                SizedBox(
                  width: 54,
                  height: 54,
                  child: RemoteImage(url: recipe.imageUrl, radius: 10),
                ),
                const SizedBox(width: 12),
              ] else ...<Widget>[
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: kAccentWash,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    LucideIcons.book_open,
                    color: kAccent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      recipe?.title ?? 'Choose from your recipes',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: kInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      recipe == null
                          ? '${_recipes.length} recipes available'
                          : '${recipe.cookTimeMinutes} min · ${recipe.calories} kcal',
                      style: const TextStyle(fontSize: 11.5, color: kMuted),
                    ),
                  ],
                ),
              ),
              const Icon(LucideIcons.chevron_down, size: 18, color: kMuted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _surface({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kBg,
        borderRadius: BorderRadius.circular(kRadius),
        border: Border.all(color: kLine),
      ),
      child: child,
    );
  }

  Widget _photosGrid() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: <Widget>[
        for (int i = 0; i < _photos.length; i++) _photoTile(i),
        if (_photos.length < _kMaxPhotos) _addPhotoTile(),
      ],
    );
  }

  Widget _photoTile(int index) {
    return SizedBox(
      width: 92,
      height: 92,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                _photos[index].bytes,
                fit: BoxFit.cover,
                frameBuilder: imageRevealFrameBuilder,
              ),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: Material(
              color: kBg,
              shape: const CircleBorder(side: BorderSide(color: kLine)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _publishing
                    ? null
                    : () => setState(() => _photos.removeAt(index)),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    LucideIcons.x,
                    size: 14,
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

  Widget _addPhotoTile() {
    return SizedBox(
      width: 92,
      height: 92,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _publishing ? null : _showPhotoSource,
          child: CustomPaint(
            painter: DashedRoundedBorderPainter(radius: 12),
            child: const Center(
              child: Icon(LucideIcons.plus, size: 24, color: kAccent),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showPhotoSource() async {
    final String? source = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kBg,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                leading: const Icon(LucideIcons.image, color: kAccent),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.of(context).pop('gallery'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.camera, color: kAccent),
                title: const Text('Take a photo'),
                onTap: () => Navigator.of(context).pop('camera'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (!mounted || source == null) return;
    if (source == 'camera') {
      await _addFromCamera();
    } else {
      await _addFromGallery();
    }
  }
}
