import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_nav_items.dart';
import '../widgets/island_nav_bar.dart';
import 'account_screen.dart';
import 'fridge_snap_screen.dart';

/// The app's home page: a Threads-style community feed of fridge-to-table
/// dishes.
///
/// Posts sit flat on the background, separated by hairline dividers instead of
/// cards. Each one has an avatar rail, inline author/time metadata, a text
/// body, an optional photo and a row of actions. The island nav bar is the
/// last child of the [Stack] so it always paints above the feed on the z axis;
/// the feed keeps [bottomContentInset] of bottom padding so the last post can
/// scroll clear of it.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Mock feed content. Photos are Unsplash placeholders; real posts would
  /// come from a backend later.
  final List<_Post> _posts = <_Post>[
    _Post(
      username: 'maya_cooks',
      avatarTint: kBlushWash,
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1590502593747-42a996133562'
            '?auto=format&fit=crop&w=900&h=675&q=80',
        'https://images.unsplash.com/photo-1542838132-92c53300491e'
            '?auto=format&fit=crop&w=900&h=675&q=80',
      ],
      photoAspect: 4 / 3,
      likes: 128,
      recipeTitle: 'Lemon Garlic Chicken',
      caption:
          'Sunday market haul: peaches, basil, and fist-sized lemons. The '
          'fridge is officially full.',
      hoursAgo: '2h',
      liked: true,
    ),
    _Post(
      username: 'theo.eats',
      avatarTint: kAccentWash,
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1567620905732-2d1ec7ab7445'
            '?auto=format&fit=crop&w=900&h=900&q=80',
      ],
      photoAspect: 1,
      likes: 84,
      recipeTitle: 'Lemon Ricotta Pancakes',
      caption:
          'Lemon ricotta pancakes from the app. The secret is a pinch of '
          'salt in the batter.',
      hoursAgo: '5h',
    ),
    _Post(
      username: 'nina.picnic',
      avatarTint: kSunSoft,
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1512058564366-18510be2db19'
            '?auto=format&fit=crop&w=900&h=1125&q=80',
        'https://images.unsplash.com/photo-1547592180-85f173990554'
            '?auto=format&fit=crop&w=900&h=1125&q=80',
        'https://images.unsplash.com/photo-1525351484163-7529414344d8'
            '?auto=format&fit=crop&w=900&h=1125&q=80',
      ],
      photoAspect: 4 / 5,
      likes: 312,
      recipeTitle: 'Egg Fried Rice',
      caption:
          "Fridge clean-out fried rice: cabbage, three eggs, and yesterday's "
          'rice. Zero waste, all flavor.',
      hoursAgo: '9h',
      following: true,
    ),
    _Post(
      username: 'sam_j',
      avatarTint: kAccentWash,
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1603894584373-5ac82b2ae398'
            '?auto=format&fit=crop&w=900&h=675&q=80',
      ],
      photoAspect: 4 / 3,
      likes: 57,
      recipeTitle: 'Sweet Potato Curry',
      caption: 'First try at the sweet potato curry. Better than expected.',
      hoursAgo: '14h',
    ),
    _Post(
      username: 'kitchen.club',
      avatarTint: kCreamLine,
      photoUrls: <String>[
        'https://images.unsplash.com/photo-1512621776951-a57141f2eefd'
            '?auto=format&fit=crop&w=900&h=900&q=80',
      ],
      photoAspect: 1,
      likes: 214,
      recipeTitle: 'Chili Crisp Grain Bowl',
      caption:
          "The one ingredient we always keep stocked: chili crisp. What's "
          'yours?',
      hoursAgo: '1d',
    ),
  ];

  int _currentIndex = 0;

  void _openFridgeSnap() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const FridgeSnapScreen()));
  }

  void _openAccount() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const AccountScreen()));
  }

  void _toggleLike(int index) {
    setState(() {
      final _Post post = _posts[index];
      post.liked = !post.liked;
      post.likes += post.liked ? 1 : -1;
    });
  }

  void _toggleFollow(int index) {
    setState(() => _posts[index].following = !_posts[index].following);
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
                    // Fixed Threads-style top bar; only the feed scrolls.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 12, 4),
                      child: _FeedHeader(onCameraTap: _openFridgeSnap),
                    ),
                    Expanded(
                      child: ListView.separated(
                        // Leave room for the island nav bar so the last post
                        // can scroll clear of it.
                        padding: const EdgeInsets.only(
                          bottom: bottomContentInset,
                        ),
                        itemCount: _posts.length,
                        separatorBuilder: (_, _) => const Divider(
                          height: 1,
                          thickness: 1,
                          color: kLine,
                        ),
                        itemBuilder: (BuildContext context, int index) {
                          return _PostTile(
                            post: _posts[index],
                            onLike: () => _toggleLike(index),
                            onFollow: () => _toggleFollow(index),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Floats above the content, last in the stack.
            Positioned(
              left: 24,
              right: 24,
              bottom: 0,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 16),
                child: IslandNavBar(
                  items: kAppNavItems,
                  currentIndex: _currentIndex,
                  onSelected: (int index) {
                    // Profile is the only destination with its own page so
                    // far; the rest just move the selected pill.
                    if (index == 3) {
                      _openAccount();
                      return;
                    }
                    setState(() => _currentIndex = index);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Minimal top bar: wordmark on the left, scan shortcut on the right.
class _FeedHeader extends StatelessWidget {
  const _FeedHeader({required this.onCameraTap});

  final VoidCallback onCameraTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const Icon(LucideIcons.leaf, size: 24, color: kAccent),
        const SizedBox(width: 6),
        const Text(
          'Picnic',
          style: TextStyle(
            fontSize: 22,
            height: 1.1,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: kInk,
          ),
        ),
        const Spacer(),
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

/// One flat feed post: avatar rail, author row, body, media, actions.
class _PostTile extends StatelessWidget {
  const _PostTile({
    required this.post,
    required this.onLike,
    required this.onFollow,
  });

  final _Post post;
  final VoidCallback onLike;
  final VoidCallback onFollow;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _Avatar(post: post),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              post.username,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.1,
                                color: kInk,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            post.hoursAgo,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: kMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    _FollowLink(post: post, onTap: onFollow),
                    _MoreMenu(post: post),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  post.caption,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.4,
                    color: kInk,
                  ),
                ),
                const SizedBox(height: 10),
                _PostPhotos(post: post),
                const SizedBox(height: 8),
                _ActionBar(post: post, onLike: onLike),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tinted initial in place of a profile photo.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.post});

  final _Post post;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: post.avatarTint,
        border: Border.all(color: kLine),
      ),
      child: Text(
        post.username.substring(0, 1).toUpperCase(),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: kAccentDeep,
        ),
      ),
    );
  }
}

/// Blue text link, Threads-style, that toggles the follow state.
class _FollowLink extends StatelessWidget {
  const _FollowLink({required this.post, required this.onTap});

  final _Post post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: post.following
          ? 'Unfollow ${post.username}'
          : 'Follow ${post.username}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            child: Text(
              post.following ? 'Following' : 'Follow',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: post.following ? kMuted : kAccent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact trailing menu, matching the quiet "..." on a Threads post.
class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.post});

  final _Post post;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: <Widget>[
        MenuItemButton(onPressed: () {}, child: Text('Mute ${post.username}')),
        MenuItemButton(onPressed: () {}, child: const Text('Hide post')),
        MenuItemButton(onPressed: () {}, child: const Text('Report')),
      ],
      builder:
          (BuildContext context, MenuController controller, Widget? child) {
            return SizedBox(
              width: 28,
              height: 28,
              child: IconButton(
                tooltip: 'Post options',
                onPressed: () {
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    controller.open();
                  }
                },
                padding: EdgeInsets.zero,
                iconSize: 19,
                constraints: const BoxConstraints.tightFor(
                  width: 28,
                  height: 28,
                ),
                style: IconButton.styleFrom(foregroundColor: kMuted),
                icon: const Icon(LucideIcons.ellipsis),
              ),
            );
          },
    );
  }
}

/// The photo slot on a post, backed by placeholder images from Unsplash.
///
/// A tinted gradient stands in while a photo downloads and stays put if the
/// request fails, so the feed still reads nicely offline. Posts with more than
/// one photo become a horizontal carousel with a page counter and dots.
class _PostPhotos extends StatefulWidget {
  const _PostPhotos({required this.post});

  final _Post post;

  @override
  State<_PostPhotos> createState() => _PostPhotosState();
}

class _PostPhotosState extends State<_PostPhotos> {
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _Post post = widget.post;
    final List<String> urls = post.photoUrls;

    if (urls.length == 1) {
      return Semantics(
        image: true,
        label: 'Photo posted by ${post.username}',
        child: AspectRatio(
          aspectRatio: post.photoAspect,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: _PhotoImage(post: post, url: urls.single),
          ),
        ),
      );
    }

    return Column(
      children: <Widget>[
        Stack(
          children: <Widget>[
            AspectRatio(
              aspectRatio: post.photoAspect,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: PageView.builder(
                  controller: _controller,
                  itemCount: urls.length,
                  onPageChanged: (int page) {
                    setState(() => _page = page);
                  },
                  itemBuilder: (BuildContext context, int index) {
                    return Semantics(
                      image: true,
                      label:
                          'Photo ${index + 1} of ${urls.length} posted by '
                          '${post.username}',
                      child: _PhotoImage(post: post, url: urls[index]),
                    );
                  },
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: _PageCounter(page: _page, count: urls.length),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _PageDots(page: _page, count: urls.length),
      ],
    );
  }
}

/// One filling photo (or its loading fallback).
class _PhotoImage extends StatelessWidget {
  const _PhotoImage({required this.post, required this.url});

  final _Post post;
  final String url;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        _PhotoFallback(tint: post.avatarTint),
        Image.network(
          url,
          fit: BoxFit.cover,
          frameBuilder:
              (
                BuildContext context,
                Widget child,
                int? frame,
                bool wasSynchronouslyLoaded,
              ) {
                if (wasSynchronouslyLoaded) return child;
                return AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  child: child,
                );
              },
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// Small "1/3" chip over a carousel.
class _PageCounter extends StatelessWidget {
  const _PageCounter({required this.page, required this.count});

  final int page;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: kInk.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '${page + 1}/$count',
        style: const TextStyle(
          fontSize: 10.5,
          height: 1,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Carousel position dots under a post with multiple photos.
class _PageDots extends StatelessWidget {
  const _PageDots({required this.page, required this.count});

  final int page;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == page ? 14 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == page ? kAccent : kMuted.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
      ],
    );
  }
}

/// Tinted gradient shown while a post photo loads (or if it can't).
class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback({required this.tint});

  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[kCream, kAccentWash],
            ),
          ),
        ),
        Positioned(
          top: -30,
          right: -22,
          child: _Blob(size: 118, color: Colors.white.withValues(alpha: 0.36)),
        ),
        Positioned(
          bottom: -40,
          left: -28,
          child: _Blob(size: 136, color: tint.withValues(alpha: 0.4)),
        ),
        Center(
          child: Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.55),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.75),
                width: 1.5,
              ),
            ),
            child: const Icon(LucideIcons.image, size: 27, color: kAccentDeep),
          ),
        ),
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

/// The like toggle, like count and the recipe the post is about.
class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.post, required this.onLike});

  final _Post post;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        _Action(
          icon: LucideIcons.heart,
          count: post.likes,
          active: post.liked,
          semanticLabel: post.liked ? 'Unlike post' : 'Like post',
          onTap: onLike,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Row(
            children: <Widget>[
              const Icon(LucideIcons.chef_hat, size: 20, color: kAccentDeep),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  post.recipeTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1,
                    fontWeight: FontWeight.w600,
                    color: kInk,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.semanticLabel,
    this.count,
    this.active = false,
    this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final int? count;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = active ? kAlert : kMuted;
    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AnimatedScale(
            scale: active ? 1.08 : 1,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutBack,
            child: Icon(icon, size: 21, color: color),
          ),
          if (count != null) ...<Widget>[
            const SizedBox(width: 6),
            Text(
              '${count!}',
              style: TextStyle(
                fontSize: 12.5,
                height: 1,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ],
      ),
    );

    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      child: onTap == null
          ? content
          : Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(8),
                child: content,
              ),
            ),
    );
  }
}

/// Mock post data. A real feed would replace this with a model + repository.
class _Post {
  _Post({
    required this.username,
    required this.avatarTint,
    required this.photoUrls,
    required this.photoAspect,
    required this.likes,
    required this.recipeTitle,
    required this.caption,
    required this.hoursAgo,
    this.liked = false,
    this.following = false,
  });

  final String username;
  final Color avatarTint;
  final List<String> photoUrls;
  final double photoAspect;
  final String recipeTitle;
  final String caption;
  final String hoursAgo;
  int likes;
  bool liked;
  bool following;
}
