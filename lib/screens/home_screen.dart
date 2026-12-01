import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../app_scope.dart';
import '../models/feed_post.dart';
import '../services/picnic_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_nav_items.dart';
import '../widgets/app_toast.dart';
import '../widgets/island_nav_bar.dart';
import '../widgets/post_tile.dart';
import 'account_screen.dart';
import 'create_post_screen.dart';
import 'pantry_screen.dart';
import 'fridge_snap_screen.dart';
import 'recipe_detail_screen.dart';
import 'recipe_library_screen.dart';

/// The community feed. Posts come from GET /api/v1/feed; likes and reports are
/// written back to the API rather than kept as local mock state.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<FeedPost> _posts = <FeedPost>[];
  PicnicApi? _api;
  bool _started = false;
  bool _loading = true;
  String? _error;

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
      final List<FeedPost> posts = await api.fetchFeed();
      if (!mounted) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(posts);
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
        _error = 'Could not load the feed. Check your connection.';
      });
    }
  }

  void _openFridgeSnap() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const FridgeSnapScreen()));
  }

  void _openFridge() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const PantryScreen()));
  }

  void _openAccount() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const AccountScreen()));
  }

  void _openRecipeLibrary() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const RecipeLibraryScreen()),
    );
  }

  void _openRecipe(FeedPost post) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeDetailScreen.fromId(recipeId: post.recipe.id),
      ),
    );
  }

  Future<void> _openComposer() async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const CreatePostScreen()),
    );
    if (changed == true) await _load(silent: true);
  }

  Future<void> _toggleLike(int index) async {
    final PicnicApi? api = _api;
    if (api == null || index < 0 || index >= _posts.length) return;
    final FeedPost original = _posts[index];
    final bool nextLiked = !original.likedByMe;
    setState(() {
      _posts[index] = original.copyWith(
        likedByMe: nextLiked,
        likeCount: original.likeCount + (nextLiked ? 1 : -1),
      );
    });
    try {
      final LikeState state = await api.setLike(original.id, liked: nextLiked);
      if (!mounted) return;
      final int current = _posts.indexWhere(
        (FeedPost p) => p.id == original.id,
      );
      if (current == -1) return;
      setState(() {
        _posts[current] = _posts[current].copyWith(
          likedByMe: state.liked,
          likeCount: state.likeCount,
        );
      });
    } catch (error) {
      if (!mounted) return;
      final int current = _posts.indexWhere(
        (FeedPost p) => p.id == original.id,
      );
      if (current != -1) setState(() => _posts[current] = original);
      _snack(
        error is ApiException ? error.message : 'Could not update that like.',
      );
    }
  }

  Future<void> _report(FeedPost post) async {
    final String? reason = await showModalBottomSheet<String>(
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 6),
                child: Text(
                  'Report post',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: kInk,
                  ),
                ),
              ),
              for (final String reason in <String>[
                'Spam',
                'Harassment',
                'Misleading food or recipe',
                'Something else',
              ])
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  title: Text(reason),
                  trailing: const Icon(LucideIcons.chevron_right, size: 18),
                  onTap: () => Navigator.of(context).pop(reason),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    final PicnicApi? api = _api;
    if (reason == null || api == null || !mounted) return;
    try {
      await api.reportPost(post.id, reason);
      if (mounted) _snack('Thanks. A moderator will take a look.');
    } catch (error) {
      if (mounted) {
        _snack(
          error is ApiException ? error.message : 'Could not send that report.',
        );
      }
    }
  }

  Future<void> _delete(FeedPost post) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Delete post?'),
        content: const Text(
          'This removes the post and its photos for everyone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete', style: TextStyle(color: kAlert)),
          ),
        ],
      ),
    );
    final PicnicApi? api = _api;
    if (confirmed != true || api == null || !mounted) return;
    try {
      await api.deletePost(post.id);
      if (!mounted) return;
      setState(() => _posts.removeWhere((FeedPost p) => p.id == post.id));
    } catch (error) {
      if (mounted) {
        _snack(
          error is ApiException ? error.message : 'Could not delete that post.',
        );
      }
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
        body: Stack(
          children: <Widget>[
            Positioned.fill(
              child: SafeArea(
                child: Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 8, 4),
                      child: _FeedHeader(
                        onCameraTap: _openFridgeSnap,
                        onCompose: _openComposer,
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
                currentIndex: 0,
                onSelected: (int index) {
                  if (index == 1) {
                    _openFridge();
                    return;
                  }
                  if (index == 2) {
                    _openRecipeLibrary();
                    return;
                  }
                  if (index == 3) _openAccount();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading && _posts.isEmpty) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.4),
        ),
      );
    }
    if (_error != null && _posts.isEmpty) {
      return _ErrorState(message: _error!, onRetry: _load);
    }
    if (_posts.isEmpty) {
      return _EmptyState(onCompose: _openComposer);
    }
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      color: kAccent,
      backgroundColor: kBg,
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: bottomContentInset),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _posts.length,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, thickness: 1, color: kLine),
        itemBuilder: (BuildContext context, int index) {
          final FeedPost post = _posts[index];
          return PostTile(
            post: post,
            onLike: () => _toggleLike(index),
            onRecipeTap: () => _openRecipe(post),
            onReport: () => _report(post),
            onDelete: () => _delete(post),
          );
        },
      ),
    );
  }
}

class _FeedHeader extends StatelessWidget {
  const _FeedHeader({required this.onCameraTap, required this.onCompose});

  final VoidCallback onCameraTap;
  final VoidCallback onCompose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const AppLogo(size: 32, wordmarkSize: 22),
        const Spacer(),
        IconButton(
          onPressed: onCompose,
          tooltip: 'Create a post',
          icon: const Icon(LucideIcons.plus, size: 23),
          color: kInk,
          visualDensity: VisualDensity.compact,
        ),
        IconButton(
          onPressed: onCameraTap,
          tooltip: 'Snap your fridge',
          icon: const Icon(LucideIcons.camera, size: 22),
          color: kInk,
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final Future<void> Function({bool silent}) onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(LucideIcons.wifi_off, size: 34, color: kMuted),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.45, color: kMuted),
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: () => onRetry(silent: false),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onCompose});
  final Future<void> Function() onCompose;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(LucideIcons.utensils, size: 36, color: kAccentSky),
            const SizedBox(height: 12),
            const Text(
              'No posts yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: kInk,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Share the first thing you cooked from your fridge.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, height: 1.45, color: kMuted),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onCompose,
              icon: const Icon(LucideIcons.plus, size: 18),
              label: const Text('Create a post'),
            ),
          ],
        ),
      ),
    );
  }
}
