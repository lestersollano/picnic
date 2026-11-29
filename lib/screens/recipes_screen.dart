import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/recipe_card.dart';
import '../widgets/screen_title.dart';
import 'recipe_detail_screen.dart';

/// The results page. Recipe generation and its loading page live in
/// `loading/recipes_loading_screen.dart`; this page only renders the result.
class RecipesScreen extends StatelessWidget {
  const RecipesScreen({super.key, required this.result});

  final RecipeResult result;

  static const TextStyle _titleStyle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: kInk,
  );

  void _open(BuildContext context, Recipe recipe) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeDetailScreen(recipe: recipe),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: flatAppBar(),
        body: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const ScreenTitle(title: 'Your recipes'),
                // The header stays put while the freshly loaded sections fade
                // in.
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
                        result.canMakeNow,
                        accent: kAccent,
                        tint: kAccentWash,
                      ),
                      _section(
                        context,
                        'Missing a few ingredients',
                        result.needToBuy,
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
    );
  }

  Widget _section(
    BuildContext context,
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
              itemBuilder: (_, int i) => RecipeCard(
                recipe: recipes[i],
                onTap: () => _open(context, recipes[i]),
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
