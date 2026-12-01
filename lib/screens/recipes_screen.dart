import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../app_scope.dart';
import '../models/recipe.dart';
import '../services/picnic_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_nav_items.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/island_nav_bar.dart';
import '../widgets/recipe_card.dart';
import '../widgets/recipe_generating_card.dart';
import '../widgets/screen_title.dart';
import 'account_screen.dart';
import 'pantry_screen.dart';
import 'recipe_detail_screen.dart';

/// The results page. Picnic AI creates fresh recipes for the scanned
/// ingredients.
class RecipesScreen extends StatefulWidget {
  const RecipesScreen({
    super.key,
    required this.result,
    this.pantry = const <String>[],
  });

  final RecipeResult result;

  /// The reviewed fridge items, used when generating an extra recipe.
  final List<String> pantry;

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  static const int _recipesTab = 2;

  static const TextStyle _titleStyle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: kInk,
  );

  late final List<Recipe> _ready = List<Recipe>.of(widget.result.canMakeNow);
  late final List<Recipe> _missing = List<Recipe>.of(widget.result.needToBuy);

  bool _generating = false;
  bool _generatingMissing = false;

  /// The last extra-recipe failure, kept on screen as a retry card instead of
  /// disappearing into a transient snackbar.
  String? _loadError;
  bool _loadErrorMissing = false;

  List<String> get _pantry {
    if (widget.pantry.isNotEmpty) return widget.pantry;
    return <String>{
      for (final Recipe recipe in <Recipe>[..._ready, ..._missing])
        ...recipe.ingredientsUsed,
    }.toList(growable: false);
  }

  void _onNavSelected(BuildContext context, int index) {
    if (index == _recipesTab) return;
    final NavigatorState navigator = Navigator.of(context);
    navigator.popUntil((Route<dynamic> route) => route.isFirst);
    if (index == 0) return;
    if (index == 1) {
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const PantryScreen()),
      );
      return;
    }
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const AccountScreen()),
    );
  }

  void _open(BuildContext context, Recipe recipe) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeDetailScreen(recipe: recipe),
      ),
    );
  }

  Future<void> _loadAnother({required bool missing}) async {
    if (_generating) return;
    final PicnicApi? api = AppScope.maybeOf(context)?.api;
    final List<String> pantry = _pantry;
    if (api == null || pantry.isEmpty) {
      setState(() {
        _loadError = 'Add at least one fridge item first.';
        _loadErrorMissing = missing;
      });
      return;
    }

    setState(() {
      _generating = true;
      _generatingMissing = missing;
      _loadError = null;
    });
    try {
      final RecipeResult extra = await api.suggestMoreRecipes(
        pantry,
        missingIngredients: missing,
      );
      if (!mounted) return;
      final int addedToSection = missing
          ? extra.needToBuy.length
          : extra.canMakeNow.length;
      setState(() {
        _ready.addAll(extra.canMakeNow);
        _missing.addAll(extra.needToBuy);
        if (addedToSection == 0) {
          _loadError = 'Picnic AI did not return a new recipe.';
          _loadErrorMissing = missing;
        }
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error.message;
        _loadErrorMissing = missing;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Could not write another recipe. Check your connection.';
        _loadErrorMissing = missing;
      });
    } finally {
      if (mounted) {
        setState(() => _generating = false);
      }
    }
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
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: bottomContentInset),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const ScreenTitle(title: 'Your recipes'),
                      if (widget.result.aiGenerated ||
                          widget.result.warning != null)
                        _aiNote(),
                      // The header stays put while the freshly loaded sections
                      // fade in.
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        builder: (
                          BuildContext context,
                          double opacity,
                          Widget? child,
                        ) => Opacity(opacity: opacity, child: child),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            _section(
                              context,
                              'Ready to make',
                              _ready,
                              missing: false,
                              accent: kAccent,
                              tint: kAccentWash,
                            ),
                            _section(
                              context,
                              'Missing a few ingredients',
                              _missing,
                              missing: true,
                              accent: kAlert,
                              tint: kAlertBg,
                            ),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            OverlayIslandNavBar(
              bar: IslandNavBar(
                items: kAppNavItems,
                currentIndex: _recipesTab,
                onSelected: (int index) => _onNavSelected(context, index),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _aiNote() {
    final bool warning = widget.result.warning != null;
    final int sourceCount = widget.result.sources.length;
    final String message = warning
        ? widget.result.warning!
        : sourceCount > 0
        ? 'Fresh from Picnic AI · researched $sourceCount web sources'
        : 'Fresh from Picnic AI, built around your fridge';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: warning ? kAlertBg : kAccentWash,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: warning ? kBlush : kAccentLight),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(
              warning ? LucideIcons.circle_exclamation_point : LucideIcons.leaf,
              size: 17,
              color: warning ? kAlert : kAccentDeep,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: warning ? kAlert : kAccentDeep,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(
    BuildContext context,
    String title,
    List<Recipe> recipes, {
    required bool missing,
    required Color accent,
    required Color tint,
  }) {
    final bool loading = _generating && _generatingMissing == missing;
    final String? error =
        !_generating && _loadError != null && _loadErrorMissing == missing
        ? _loadError
        : null;
    final bool showCard = loading || error != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(title, style: _titleStyle),
                ],
              ),
              _CountChip(
                count: recipes.length,
                foreground: accent,
                background: tint,
              ),
            ],
          ),
        ),
        if (recipes.isEmpty && !showCard)
          _EmptySection(
            missing: missing,
            accent: accent,
            tint: tint,
            onWrite: () => _loadAnother(missing: missing),
          )
        else
          _RecipeStrip(
            key: Key(missing ? 'recipe-strip-missing' : 'recipe-strip-ready'),
            recipes: recipes,
            loading: loading,
            error: error,
            onLoadMore: () => _loadAnother(missing: missing),
            onRetry: () => _loadAnother(missing: missing),
            onTap: (Recipe recipe) => _open(context, recipe),
            // A card alone has no neighbour to borrow height from, so give the
            // empty-section card the same footprint as a recipe card.
            cardHeight: recipes.isEmpty ? 380 : null,
          ),
      ],
    );
  }
}

/// Tappable fallback for a section that came back empty. It starts the same
/// generation flow as an overscroll, so the user is never stuck with a dead
/// "nothing to show" message.
class _EmptySection extends StatelessWidget {
  const _EmptySection({
    required this.missing,
    required this.accent,
    required this.tint,
    required this.onWrite,
  });

  final bool missing;
  final Color accent;
  final Color tint;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        color: kPh,
        borderRadius: BorderRadius.circular(kRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onWrite,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: tint,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(LucideIcons.plus, size: 18, color: accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        missing
                            ? 'No missing-ingredient ideas yet'
                            : 'No ready recipes yet',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: kInk,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Tap to have Picnic AI write one.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: kMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.chevron_right, size: 18, color: kMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A horizontal recipe row that asks for one more AI recipe when the user
/// keeps dragging left past the end of the list.
class _RecipeStrip extends StatefulWidget {
  const _RecipeStrip({
    super.key,
    required this.recipes,
    required this.loading,
    required this.onLoadMore,
    required this.onRetry,
    required this.onTap,
    this.error,
    this.cardHeight,
  });

  final List<Recipe> recipes;
  final bool loading;
  final String? error;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;
  final ValueChanged<Recipe> onTap;

  /// Explicit height for the trailing card when there is no recipe card next
  /// to it to define the row height.
  final double? cardHeight;

  @override
  State<_RecipeStrip> createState() => _RecipeStripState();
}

class _RecipeStripState extends State<_RecipeStrip> {
  // Match the review card's swipe feel: the drag is capped, and releasing past
  // a fraction of the card width is what commits the action.
  static const double _pullTriggerFraction = 0.3;
  static const double _pullMaxFraction = 0.5;
  static const double _pullTrigger = RecipeCard.width * _pullTriggerFraction;
  static const double _pullMax = RecipeCard.width * _pullMaxFraction;

  final ScrollController _controller = ScrollController();
  double _pull = 0;
  double _pullPeak = 0;
  bool _pullReady = false;

  @override
  void didUpdateWidget(covariant _RecipeStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool changed =
        widget.recipes.length != oldWidget.recipes.length ||
        (widget.loading && !oldWidget.loading) ||
        (widget.error != null && oldWidget.error == null);
    if (changed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_controller.hasClients) return;
        _controller.animateTo(
          _controller.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      });
    }
    if (widget.loading) {
      _pull = 0;
      _pullPeak = 0;
      _pullReady = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _resetPull() {
    if (_pull == 0 && _pullPeak == 0 && !_pullReady) return;
    setState(() {
      _pull = 0;
      _pullPeak = 0;
      _pullReady = false;
    });
  }

  void _setPull(double value) {
    final double next = value.clamp(0.0, _pullMax);
    if ((next - _pull).abs() < 0.5) return;
    final bool becameReady = !_pullReady && next >= _pullTrigger;
    setState(() {
      _pull = next;
      if (next > _pullPeak) _pullPeak = next;
      if (becameReady) _pullReady = true;
    });
    if (becameReady) HapticFeedback.selectionClick();
  }

  void _releasePull() {
    if (_pull == 0 && _pullPeak == 0) return;
    final bool generate = _pullPeak >= _pullTrigger;
    if (generate) HapticFeedback.mediumImpact();
    setState(() {
      _pull = 0;
      _pullPeak = 0;
      _pullReady = false;
    });
    if (generate) widget.onLoadMore();
  }

  bool _onScroll(ScrollNotification notification) {
    if (widget.loading) return false;
    if (notification is ScrollStartNotification) {
      _resetPull();
    } else if (notification is ScrollUpdateNotification) {
      // Bouncing physics overscrolls the viewport, so the pull distance is
      // how far the position has travelled past the end.
      final ScrollMetrics metrics = notification.metrics;
      if (metrics.extentAfter <= 0 &&
          metrics.pixels > metrics.maxScrollExtent) {
        _setPull(metrics.pixels - metrics.maxScrollExtent);
      }
    } else if (notification is OverscrollNotification) {
      // Clamping physics keeps the position at the end and reports the
      // unconsumed drag instead.
      if (notification.overscroll > 0 &&
          notification.metrics.extentAfter == 0) {
        _setPull(_pull + notification.overscroll);
      }
    } else if (notification is ScrollEndNotification) {
      _releasePull();
    }
    return false;
  }

  /// The loading card and the retry card share one slot, so an error never
  /// pushes the strip back to its empty state.
  Widget _trailingCard() {
    final Widget card = RecipeGeneratingCard(
      errorMessage: widget.error,
      onRetry: widget.onRetry,
    );
    final double? height = widget.cardHeight;
    if (height == null) return card;
    return SizedBox(height: height, child: card);
  }

  @override
  Widget build(BuildContext context) {
    final double progress = (_pull / _pullTrigger).clamp(0.0, 1.0);
    final bool ready = _pull >= _pullTrigger;
    return Stack(
      children: <Widget>[
        // Release the pull as soon as the finger lifts; the scroll's own end
        // notification arrives after the bounce settles and would feel late.
        Listener(
          onPointerUp: (_) => _releasePull(),
          onPointerCancel: (_) => _releasePull(),
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: SingleChildScrollView(
              controller: _controller,
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (int i = 0; i < widget.recipes.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 12),
                      RecipeCard(
                        recipe: widget.recipes[i],
                        onTap: () => widget.onTap(widget.recipes[i]),
                      ),
                    ],
                    if (widget.loading || widget.error != null) ...<Widget>[
                      if (widget.recipes.isNotEmpty) const SizedBox(width: 12),
                      _trailingCard(),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (!widget.loading && widget.error == null && _pull > 0)
          Positioned(
            right: 18,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Center(
                child: Opacity(
                  opacity: 0.35 + (0.65 * progress),
                  child: _PullCue(progress: progress, ready: ready),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Progress badge shown while the user pulls a recipe strip past its end.
class _PullCue extends StatelessWidget {
  const _PullCue({required this.progress, required this.ready});

  final double progress;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: kBg.withValues(alpha: 0.96),
            shape: BoxShape.circle,
            border: Border.all(
              color: ready ? kAccent : kLine,
              width: ready ? 2 : 1,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: kAccent.withValues(alpha: 0.18),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              SizedBox(
                width: 42,
                height: 42,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 2.6,
                  color: ready ? kAccent : kAccentSky,
                  backgroundColor: kLine,
                ),
              ),
              Icon(
                ready ? LucideIcons.check : LucideIcons.arrow_left,
                size: 19,
                color: ready ? kAccent : kMuted,
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: kBg.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: ready ? kAccentLight : kLine),
          ),
          child: Text(
            ready ? 'Release to write' : 'Keep pulling',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: ready ? kAccentDeep : kMuted,
            ),
          ),
        ),
      ],
    );
  }
}

/// Mirrors the nutrition chips on [RecipeCard] so counters share their shape.
class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.count,
    required this.foreground,
    required this.background,
  });
  final int count;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(
              text: '$count',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: count == 1 ? ' recipe' : ' recipes'),
          ],
        ),
        style: TextStyle(fontSize: 10.5, height: 1, color: foreground),
      ),
    );
  }
}
