import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../models/recipe.dart';
import '../theme/app_theme.dart';
import 'remote_image.dart';

class RecipeCard extends StatelessWidget {
  const RecipeCard({super.key, required this.recipe, required this.onTap});

  /// Card width. The artwork is a square that spans the padded width, and the
  /// card grows as tall as its content needs so long titles can wrap freely.
  static const double width = 272;
  static const double _padding = 12;

  final Recipe recipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Material(
        color: kBg,
        elevation: 6,
        shadowColor: kAccent.withValues(alpha: 0.24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRadiusLg),
          side: const BorderSide(color: kLine),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(_padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Always square: images with another aspect ratio are zoomed
                // and cropped to fill instead of leaving letterbox gaps.
                AspectRatio(
                  aspectRatio: 1,
                  child: RemoteImage(url: recipe.imageUrl, radius: 14),
                ),
                const SizedBox(height: 12),
                Text(
                  recipe.title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: kInk,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    _NutritionChip(
                      value: '${recipe.calories}',
                      unit: 'kcal',
                      foreground: kAlert,
                      background: kBlushWash,
                    ),
                    const SizedBox(width: 6),
                    _NutritionChip(
                      value: '${recipe.proteinG}g',
                      unit: 'protein',
                      foreground: kAccentDeep,
                      background: kProteinBg,
                    ),
                    const SizedBox(width: 6),
                    _NutritionChip(
                      value: '${recipe.fatG}g',
                      unit: 'fat',
                      foreground: kFatFg,
                      background: kFatBg,
                    ),
                  ],
                ),
                if (recipe.ingredientsMissing.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.shopping_basket,
                        size: 13,
                        color: kAlert,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Missing: ${recipe.ingredientsMissing.join(', ')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: kAlert,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  recipe.shortDescription,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: kMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NutritionChip extends StatelessWidget {
  const _NutritionChip({
    required this.value,
    required this.unit,
    required this.foreground,
    required this.background,
  });
  final String value;
  final String unit;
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
              text: value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: ' $unit'),
          ],
        ),
        style: TextStyle(fontSize: 10.5, height: 1, color: foreground),
      ),
    );
  }
}
