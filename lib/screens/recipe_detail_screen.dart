import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../models/recipe.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/food_placeholder.dart';

class RecipeDetailScreen extends StatelessWidget {
  const RecipeDetailScreen({super.key, required this.recipe});
  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: flatAppBar(),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: <Widget>[
              Text(
                recipe.title,
                style: const TextStyle(
                  fontSize: 28,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                  color: kInk,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${recipe.cookTimeMinutes} min  ·  ${recipe.difficulty}  ·  '
                '${recipe.servings} serving${recipe.servings == 1 ? '' : 's'}',
                style: const TextStyle(fontSize: 13, color: kMuted),
              ),
              const SizedBox(height: 16),
              const FoodPlaceholder(height: 150, radius: 16),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: kCream,
                  borderRadius: BorderRadius.circular(kRadius),
                  border: Border.all(color: kCreamLine),
                ),
                child: Row(
                  children: <Widget>[
                    _stat('${recipe.calories}', 'kcal', color: kAlert),
                    _stat('${recipe.proteinG}g', 'protein', color: kAccentDeep),
                    _stat('${recipe.fatG}g', 'fat', color: kInk),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                recipe.shortDescription,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: kMuted,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Ingredients',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: kInk,
                ),
              ),
              const SizedBox(height: 8),
              ...recipe.ingredientsUsed.map((n) => _ingredient(n, have: true)),
              ...recipe.ingredientsMissing.map(
                (n) => _ingredient(n, have: false),
              ),
              const SizedBox(height: 24),
              const Text(
                'Steps',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: kInk,
                ),
              ),
              const SizedBox(height: 10),
              for (int i = 0; i < recipe.steps.length; i++)
                _step(context, i, recipe.steps[i]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String value, String label, {required Color color}) => Expanded(
    child: Column(
      children: <Widget>[
        Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 13, color: kMuted)),
      ],
    ),
  );

  Widget _ingredient(String name, {required bool have}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: <Widget>[
        Icon(
          have ? LucideIcons.check : LucideIcons.shopping_basket,
          size: 18,
          color: have ? kAccent : kAlert,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            have ? name : '$name · need to buy',
            style: TextStyle(fontSize: 14, color: have ? kInk : kAlert),
          ),
        ),
      ],
    ),
  );

  Widget _step(BuildContext context, int i, String text) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(
      color: kBg,
      borderRadius: BorderRadius.circular(kRadius),
      border: Border.all(color: kLine),
    ),
    clipBehavior: Clip.antiAlias,
    child: Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: i == 0,
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        iconColor: kAccentDeep,
        collapsedIconColor: kMuted,
        title: Text(
          'Step ${i + 1}',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: kInk,
          ),
        ),
        children: <Widget>[
          Text(
            text,
            style: const TextStyle(fontSize: 14, height: 1.45, color: kInk),
          ),
        ],
      ),
    ),
  );
}
