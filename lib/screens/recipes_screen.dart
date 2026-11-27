import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../models/food_item.dart';
import '../models/recipe.dart';
import '../services/fridge_service.dart';
import '../theme/app_theme.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/food_placeholder.dart';
import '../widgets/primary_button.dart';
import '../widgets/recipe_card.dart';
import '../widgets/screen_title.dart';
import 'recipe_detail_screen.dart';

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key, required this.items});
  final List<FoodItem> items;
  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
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

  bool _loading = true;
  String? _error;
  List<Recipe> _canMakeNow = <Recipe>[];
  List<Recipe> _needToBuy = <Recipe>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await generateRecipes(widget.items);
      if (!mounted) return;
      setState(() {
        _canMakeNow = r.canMakeNow;
        _needToBuy = r.needToBuy;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unexpected error: $e';
        _loading = false;
      });
    }
  }

  void _open(Recipe r) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => RecipeDetailScreen(recipe: r)),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: flatAppBar(),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return _loadingState();
    if (_error != null) return _errorState();
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const ScreenTitle(step: 'Step 3 of 3', title: 'Your recipes'),
          _section(
            'Ready to make',
            _canMakeNow,
            accent: kAccent,
            tint: kAccentWash,
          ),
          _section(
            'Missing a few ingredients',
            _needToBuy,
            accent: kAlert,
            tint: kAlertBg,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _loadingState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SizedBox(
          width: 272,
          child: _SurfaceCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const FoodPlaceholder(height: 156, radius: 14),
                const SizedBox(height: 12),
                const Text('Building your recipes', style: _titleStyle),
                const SizedBox(height: 8),
                const Text(
                  'Matching what is in your fridge against our recipe book.',
                  style: _bodyStyle,
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: kAccent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Generating recipes...',
                      style: _bodyStyle.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _errorState() {
    return Center(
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
                PrimaryButton(label: 'Retry', onTap: _load),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(
    String title,
    List<Recipe> recipes, {
    required Color accent,
    required Color tint,
  }) {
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
        if (recipes.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              decoration: BoxDecoration(
                color: kPh,
                borderRadius: BorderRadius.circular(kRadius),
              ),
              child: const Text(
                'Nothing to show here.',
                style: TextStyle(fontSize: 12, height: 1.4, color: kMuted),
              ),
            ),
          )
        else
          SizedBox(
            height: 312,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: recipes.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => RecipeCard(
                recipe: recipes[i],
                onTap: () => _open(recipes[i]),
              ),
            ),
          ),
      ],
    );
  }
}

/// Same surface treatment as [RecipeCard]: white, hairline border,
/// soft blue shadow and 20px rounded corners.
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
