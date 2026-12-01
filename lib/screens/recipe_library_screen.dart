import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../app_scope.dart';
import '../models/recipe.dart';
import '../services/picnic_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_nav_items.dart';
import '../widgets/app_toast.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/island_nav_bar.dart';
import '../widgets/remote_image.dart';
import '../widgets/screen_title.dart';
import 'account_screen.dart';
import 'pantry_screen.dart';
import 'recipe_detail_screen.dart';

enum _RecipeFilter {
  mine('Your Recipes'),
  liked('Liked'),
  others("Others'");

  const _RecipeFilter(this.label);

  final String label;
}

class RecipeLibraryScreen extends StatefulWidget {
  const RecipeLibraryScreen({super.key});

  @override
  State<RecipeLibraryScreen> createState() => _RecipeLibraryScreenState();
}

class _RecipeLibraryScreenState extends State<RecipeLibraryScreen> {
  final TextEditingController _search = TextEditingController();
  PicnicApi? _api;
  bool _started = false;
  bool _loading = true;
  String? _error;
  List<Recipe> _recipes = <Recipe>[];
  Timer? _debounce;
  _RecipeFilter? _filter;

  /// Recipes with an in-flight delete request.
  final Set<String> _deleting = <String>{};

  /// Recipes that match the selected chip; no chip means the whole library.
  List<Recipe> get _visibleRecipes {
    switch (_filter) {
      case null:
        return _recipes;
      case _RecipeFilter.mine:
        return _recipes.where((Recipe r) => r.isMine).toList(growable: false);
      case _RecipeFilter.liked:
        return _recipes
            .where((Recipe r) => r.likedByMe)
            .toList(growable: false);
      case _RecipeFilter.others:
        return _recipes.where((Recipe r) => !r.isMine).toList(growable: false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _api = AppScope.of(context).api;
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    final PicnicApi? api = _api;
    if (api == null) return;
    if (!silent) setState(() => _loading = true);
    try {
      final List<Recipe> recipes = await api.fetchRecipes(query: _search.text);
      if (!mounted) return;
      setState(() {
        _recipes = recipes;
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
        _error = 'Could not load the recipe library.';
      });
    }
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => _load(silent: true),
    );
  }

  void _onNavSelected(int index) {
    if (index == 2) return;
    if (index == 0) {
      Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
      return;
    }
    if (index == 1) {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const PantryScreen()));
      return;
    }
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const AccountScreen()));
  }

  void _open(Recipe recipe) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeDetailScreen(recipe: recipe),
      ),
    );
  }

  Future<void> _delete(Recipe recipe) async {
    final PicnicApi? api = _api;
    if (api == null || _deleting.contains(recipe.id)) return;
    final bool confirmed = await _confirmDelete(recipe);
    if (!confirmed || !mounted) return;
    setState(() => _deleting.add(recipe.id));
    try {
      await api.deleteRecipe(recipe.id);
      if (!mounted) return;
      setState(() {
        _recipes = _recipes
            .where((Recipe r) => r.id != recipe.id)
            .toList(growable: false);
        _deleting.remove(recipe.id);
      });
      _snack('"${recipe.title}" deleted.');
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _deleting.remove(recipe.id));
      _snack(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _deleting.remove(recipe.id));
      _snack('Could not delete that recipe.');
    }
  }

  Future<bool> _confirmDelete(Recipe recipe) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: kBg,
        title: const Text('Delete recipe?'),
        content: Text(
          '"${recipe.title}" will be removed from your library for good. '
          'Any posts sharing it will disappear too.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: kAlert),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  void _snack(String message) {
    showAppToast(context, message);
  }

  /// Owners get an options menu so they can delete a recipe; recipes from
  /// other people only open the detail page.
  Widget _trailing(Recipe recipe) {
    if (!recipe.isMine || recipe.id.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 34),
        child: Icon(LucideIcons.chevron_right, size: 17, color: kMuted),
      );
    }
    if (_deleting.contains(recipe.id)) {
      return const Padding(
        padding: EdgeInsets.only(top: 34),
        child: SizedBox(
          width: 17,
          height: 17,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return PopupMenuButton<String>(
      tooltip: 'Recipe options',
      padding: const EdgeInsets.only(top: 26),
      icon: const Icon(LucideIcons.ellipsis_vertical, size: 18, color: kMuted),
      onSelected: (String value) {
        if (value == 'delete') _delete(recipe);
      },
      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          value: 'delete',
          child: Row(
            children: <Widget>[
              const Icon(LucideIcons.trash, size: 16, color: kAlert),
              const SizedBox(width: 8),
              const Text('Delete recipe', style: TextStyle(color: kAlert)),
            ],
          ),
        ),
      ],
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
                child: Column(
                  children: <Widget>[
                    const ScreenTitle(
                      title: 'Recipe library',
                      sub: 'Everything in the Picnic cookbook, ready when you are.',
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: TextField(
                        controller: _search,
                        onChanged: _onSearch,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search recipes',
                          prefixIcon: const Icon(LucideIcons.search, size: 18),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(LucideIcons.x, size: 17),
                                  onPressed: () {
                                    _search.clear();
                                    _load();
                                  },
                                ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                      child: Row(
                        children: <Widget>[
                          for (final _RecipeFilter filter
                              in _RecipeFilter.values) ...<Widget>[
                            if (filter != _RecipeFilter.values.first)
                              const SizedBox(width: 8),
                            _filterPill(filter),
                          ],
                        ],
                      ),
                    ),
                    Expanded(child: _body()),
                  ],
                ),
              ),
            ),
            OverlayIslandNavBar(
              bar: IslandNavBar(
                items: kAppNavItems,
                currentIndex: 2,
                onSelected: _onNavSelected,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterPill(_RecipeFilter filter) {
    final bool selected = _filter == filter;
    return Material(
      color: selected ? kAccentWash : Colors.transparent,
      shape: StadiumBorder(side: BorderSide(color: selected ? kAccent : kLine)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => setState(() => _filter = selected ? null : filter),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            filter.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
              color: selected ? kAccentDeep : kMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    final List<Recipe> recipes = _visibleRecipes;
    if (_loading && recipes.isEmpty) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.4),
        ),
      );
    }
    if (_error != null && recipes.isEmpty) {
      return _message(_error!, retry: true);
    }
    if (recipes.isEmpty) {
      if (_filter != null) {
        return _message(
          _search.text.trim().isEmpty
              ? 'Nothing under ${_filter!.label} yet.'
              : 'No ${_filter!.label.toLowerCase()} recipes match that search.',
        );
      }
      return _message(
        _search.text.trim().isEmpty
            ? 'No recipes yet.'
            : 'No recipes match that search.',
      );
    }
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      color: kAccent,
      backgroundColor: kBg,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, bottomContentInset),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: recipes.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (BuildContext context, int index) {
          final Recipe recipe = recipes[index];
          return Material(
            color: kBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(kRadius),
              side: const BorderSide(color: kLine),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _open(recipe),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 88,
                      height: 88,
                      child: RemoteImage(url: recipe.imageUrl, radius: 12),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              recipe.title,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                                color: kInk,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${recipe.cookTimeMinutes} min · ${recipe.calories} kcal · ${recipe.difficulty}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: kMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _trailing(recipe),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _message(String message, {bool retry = false}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 28, 28, bottomContentInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(LucideIcons.book_open, size: 34, color: kAccentSky),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.4, color: kMuted),
            ),
            if (retry) ...<Widget>[
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: _load,
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
