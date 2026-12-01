import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../models/feed_post.dart';
import '../theme/app_theme.dart';
import '../utils/time_ago.dart';
import 'remote_image.dart';
import 'user_avatar.dart';

/// A community post rendered like a home-feed item. The optional callbacks
/// turn the like, recipe link, and overflow controls into actions; without
/// them the tile is a read-only preview (used by the admin reports sheet).
class PostTile extends StatelessWidget {
  const PostTile({
    super.key,
    required this.post,
    this.onLike,
    this.onRecipeTap,
    this.onReport,
    this.onDelete,
    this.showMenu = true,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 12, 12),
  });

  final FeedPost post;
  final VoidCallback? onLike;
  final VoidCallback? onRecipeTap;
  final VoidCallback? onReport;
  final VoidCallback? onDelete;
  final bool showMenu;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          UserAvatar(
            initials: post.author.initials,
            avatarUrl: post.author.avatarUrl,
            size: 36,
            tint: _tintFor(post.author.username),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (post.isRemovedByAdmin) ...<Widget>[
                  const _RemovedNotice(),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              post.author.username,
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
                            timeAgo(post.createdAt),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: kMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (showMenu &&
                        ((post.isMine && onDelete != null) ||
                            (!post.isRemovedByAdmin &&
                                !post.isMine &&
                                onReport != null)))
                      _MoreMenu(
                        post: post,
                        onReport: post.isRemovedByAdmin ? null : onReport,
                        onDelete: onDelete,
                      ),
                  ],
                ),
                if (post.caption != null &&
                    post.caption!.trim().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    post.caption!,
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.4,
                      color: kInk,
                    ),
                  ),
                ],
                if (post.images.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  _PostPhotos(post: post),
                ],
                if (!post.isRemovedByAdmin) ...<Widget>[
                  const SizedBox(height: 8),
                  _ActionBar(
                    post: post,
                    onLike: onLike,
                    onRecipeTap: onRecipeTap,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Color _tintFor(String username) {
    const List<Color> tints = <Color>[
      kBlushWash,
      kAccentWash,
      kSunSoft,
      kCream,
    ];
    return tints[username.hashCode.abs() % tints.length];
  }
}

class _RemovedNotice extends StatelessWidget {
  const _RemovedNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: kAlertBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kBlush.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(LucideIcons.eye_off, size: 15, color: kAlert),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const <Widget>[
                Text(
                  'Removed by admin',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: kAlert,
                  ),
                ),
                SizedBox(height: 1),
                Text(
                  'This post is hidden from the public feed.',
                  style: TextStyle(fontSize: 11.5, height: 1.3, color: kMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({
    required this.post,
    required this.onReport,
    required this.onDelete,
  });

  final FeedPost post;
  final VoidCallback? onReport;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: <Widget>[
        if (post.isMine && onDelete != null)
          MenuItemButton(
            onPressed: onDelete,
            child: const Text('Delete post', style: TextStyle(color: kAlert)),
          )
        else if (!post.isMine && onReport != null)
          MenuItemButton(onPressed: onReport, child: const Text('Report post')),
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

class _PostPhotos extends StatefulWidget {
  const _PostPhotos({required this.post});

  final FeedPost post;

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
    final List<FeedImage> images = widget.post.images;
    if (images.length == 1) {
      return Semantics(
        image: true,
        label: 'Photo posted by ${widget.post.author.username}',
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: RemoteImage(url: images.single.url, radius: 10),
        ),
      );
    }

    return Column(
      children: <Widget>[
        Stack(
          children: <Widget>[
            AspectRatio(
              aspectRatio: 4 / 5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: PageView.builder(
                  controller: _controller,
                  itemCount: images.length,
                  onPageChanged: (int page) => setState(() => _page = page),
                  itemBuilder: (BuildContext context, int index) {
                    return RemoteImage(url: images[index].url, radius: 0);
                  },
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: _PageCounter(page: _page, count: images.length),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _PageDots(page: _page, count: images.length),
      ],
    );
  }
}

class _PageCounter extends StatelessWidget {
  const _PageCounter({required this.page, required this.count});
  final int page, count;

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

class _PageDots extends StatelessWidget {
  const _PageDots({required this.page, required this.count});
  final int page, count;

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

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.post,
    required this.onLike,
    required this.onRecipeTap,
  });

  final FeedPost post;
  final VoidCallback? onLike;
  final VoidCallback? onRecipeTap;

  @override
  Widget build(BuildContext context) {
    final Color color = post.likedByMe ? kAlert : kMuted;
    return Row(
      children: <Widget>[
        Semantics(
          button: true,
          label: post.likedByMe ? 'Unlike post' : 'Like post',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onLike,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    AnimatedScale(
                      scale: post.likedByMe ? 1.08 : 1,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutBack,
                      child: Icon(LucideIcons.heart, size: 21, color: color),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${post.likeCount}',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Semantics(
            button: onRecipeTap != null,
            label: onRecipeTap == null
                ? null
                : 'Open recipe ${post.recipe.title}',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onRecipeTap,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 4,
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.chef_hat,
                        size: 20,
                        color: kAccentDeep,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          post.recipe.title,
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
                      const SizedBox(width: 4),
                      const Icon(
                        LucideIcons.chevron_right,
                        size: 14,
                        color: kMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
