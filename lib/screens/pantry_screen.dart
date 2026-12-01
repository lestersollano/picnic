import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../app_scope.dart';
import '../models/food_item.dart';
import '../models/fridge_state.dart';
import '../services/picnic_api.dart';
import '../theme/app_theme.dart';
import '../utils/food_emoji.dart';
import '../widgets/app_background.dart';
import '../widgets/app_nav_items.dart';
import '../widgets/dashed_rounded_border_painter.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/island_nav_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/remote_image.dart';
import '../widgets/screen_title.dart';
import 'account_screen.dart';
import 'fridge_snap_screen.dart';
import 'recipe_library_screen.dart';

/// The pantry overview: the photos from recent scans, the ingredients saved in
/// the pantry, and a shortcut to refresh both with a new snap.
class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key});

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  static const int _fridgeTab = 1;

  PicnicApi? _api;
  bool _started = false;
  bool _loading = true;
  String? _error;
  FridgeState _fridge = const FridgeState.empty();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _api = AppScope.of(context).api;
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    final PicnicApi? api = _api;
    if (api == null) return;
    if (!silent) setState(() => _loading = true);
    try {
      final FridgeState fridge = await api.fetchFridge();
      if (!mounted) return;
      setState(() {
        _fridge = fridge;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load your fridge. Check your connection.';
      });
    }
  }

  Future<void> _updateFridge() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const FridgeSnapScreen()));
    if (mounted) await _load(silent: true);
  }

  void _onNavSelected(int index) {
    if (index == _fridgeTab) return;
    final NavigatorState navigator = Navigator.of(context);
    navigator.popUntil((Route<dynamic> route) => route.isFirst);
    if (index == 0) return;
    if (index == 2) {
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const RecipeLibraryScreen()),
      );
      return;
    }
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const AccountScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: flatAppBar(),
        body: Stack(
          children: <Widget>[
            Positioned.fill(
              child: SafeArea(
                top: false,
                child: Column(
                  children: <Widget>[
                    const ScreenTitle(
                      title: 'Your fridge \u{1F9CA}',
                      sub: 'These are the photos and ingredients Picnic uses to find recipes for you.',
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          20,
                          20,
                          20,
                          bottomContentInset,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (_error != null) _errorCard(),
                            _photosSection(),
                            const SizedBox(height: 28),
                            _itemsSection(),
                            const SizedBox(height: 28),
                            PrimaryButton(
                              label: 'Update fridge',
                              trailingIcon: LucideIcons.camera,
                              onTap: _updateFridge,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            OverlayIslandNavBar(
              bar: IslandNavBar(
                items: kAppNavItems,
                currentIndex: _fridgeTab,
                onSelected: _onNavSelected,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorCard() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Material(
        color: kAlertBg,
        borderRadius: BorderRadius.circular(kRadius),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: <Widget>[
              const Icon(LucideIcons.wifi_off, size: 20, color: kAlert),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: kAlert,
                  ),
                ),
              ),
              TextButton(onPressed: () => _load(), child: const Text('Retry')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeading({required String title, required String sub}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              color: kInk,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            sub,
            style: const TextStyle(fontSize: 13, height: 1.4, color: kMuted),
          ),
        ],
      ),
    );
  }

  Widget _photosSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _sectionHeading(
          title: 'Current photos',
          sub: 'The pictures used for your latest recipe run.',
        ),
        if (_loading && _fridge.photos.isEmpty)
          _loadingCard(height: 160)
        else if (_fridge.photos.isEmpty)
          _emptyPhotosCard()
        else
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _fridge.photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (BuildContext context, int index) {
                final FridgePhoto photo = _fridge.photos[index];
                return SizedBox(
                  width: 168,
                  child: RemoteImage(
                    url: photo.imageUrl,
                    height: 168,
                    radius: 18,
                    fit: BoxFit.cover,
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _emptyPhotosCard() {
    return Material(
      color: Colors.white.withValues(alpha: 0.24),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _updateFridge,
        child: CustomPaint(
          painter: DashedRoundedBorderPainter(radius: 20),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: Column(
              children: <Widget>[
                Icon(Icons.photo_library_rounded, size: 38, color: kAccentSky),
                SizedBox(height: 10),
                Text(
                  'No fridge photos yet',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: kInk,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Update your fridge to add a few photos.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, height: 1.4, color: kMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _itemsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _sectionHeading(
          title: 'Current items',
          sub: 'The ingredients saved for your latest recipe run.',
        ),
        if (_loading && _fridge.items.isEmpty)
          _loadingCard(height: 88)
        else if (_fridge.items.isEmpty)
          _emptyItemsCard()
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final FoodItem item in _fridge.items) _itemChip(item.name),
            ],
          ),
      ],
    );
  }

  Widget _itemChip(String name) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: kBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: kLine),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            foodEmojiFor(name),
            style: const TextStyle(fontSize: 16, height: 1),
          ),
          const SizedBox(width: 7),
          Text(
            name,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: kInk,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyItemsCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      decoration: BoxDecoration(
        color: kBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kLine),
      ),
      child: const Row(
        children: <Widget>[
          Icon(LucideIcons.shopping_basket, size: 24, color: kAccentSky),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'No items saved yet. Update your fridge to fill it up.',
              style: TextStyle(fontSize: 13, height: 1.4, color: kMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _loadingCard({required double height}) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: kBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kLine),
      ),
      child: const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.4),
        ),
      ),
    );
  }
}
