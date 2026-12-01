import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../app_scope.dart';
import '../models/recipe.dart';
import '../services/picnic_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/remote_image.dart';

class RecipeDetailScreen extends StatefulWidget {
  const RecipeDetailScreen({super.key, required Recipe this.recipe})
    : recipeId = null;

  /// Opens the detail page for a recipe that still has to be fetched, such as
  /// the one attached to a feed post.
  const RecipeDetailScreen.fromId({super.key, required String this.recipeId})
    : recipe = null;

  final Recipe? recipe;
  final String? recipeId;

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  PicnicApi? _api;
  Recipe? _recipe;
  String? _error;
  bool _loading = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _recipe = widget.recipe;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _api = AppScope.maybeOf(context)?.api;
    if (_recipe == null) _load();
  }

  Future<void> _load() async {
    final PicnicApi? api = _api;
    final String? id = widget.recipeId;
    if (api == null || id == null) {
      setState(() => _error = 'Could not load that recipe.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final Recipe recipe = await api.fetchRecipe(id);
      if (!mounted) return;
      setState(() {
        _recipe = recipe;
        _loading = false;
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
        _error = 'Could not load that recipe. Check your connection.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Recipe? recipe = _recipe;
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: flatAppBar(),
        body: SafeArea(
          child: recipe == null
              ? Center(child: _status())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                  children: _details(recipe),
                ),
        ),
      ),
    );
  }

  Widget _status() {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(LucideIcons.utensils, size: 34, color: kMuted),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.45, color: kMuted),
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: _load,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    return _loading
        ? const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          )
        : const SizedBox.shrink();
  }

  List<Widget> _details(Recipe recipe) {
    return <Widget>[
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
      RemoteImage(url: recipe.imageUrl, height: 180, radius: 16),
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
        style: const TextStyle(fontSize: 15, height: 1.45, color: kMuted),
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
      ...recipe.ingredientsMissing.map((n) => _ingredient(n, have: false)),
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
    ];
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

  Widget _step(BuildContext context, int i, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: kBg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadius),
        side: const BorderSide(color: kLine),
      ),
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
    ),
  );
}
