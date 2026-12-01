import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:image_picker/image_picker.dart';

import '../app_scope.dart';
import '../models/app_user.dart';
import '../models/feed_post.dart';
import '../models/post_report.dart';
import '../services/auth_controller.dart';
import '../services/picnic_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_nav_items.dart';
import '../widgets/app_toast.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/image_reveal.dart';
import '../widgets/island_nav_bar.dart';
import '../widgets/post_tile.dart';
import '../widgets/primary_button.dart';
import '../widgets/screen_title.dart';
import '../widgets/user_avatar.dart';
import 'pantry_screen.dart';
import 'fridge_snap_screen.dart';
import 'onboarding_screen.dart';
import 'recipe_detail_screen.dart';
import 'recipe_library_screen.dart';
import 'reports_screen.dart';
import 'roles_screen.dart';

/// Signed-in profile. Only fields backed by 001.sql are shown: display name,
/// username, email and avatar. Preferences, saved recipes and social counts
/// have no backend tables, so they are intentionally absent.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  static const int _profileTab = 3;

  bool _started = false;
  int? _pendingReports;
  String? _pendingReportsError;

  final List<FeedPost> _myPosts = <FeedPost>[];
  bool _postsLoading = true;
  String? _postsError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final AppScope scope = AppScope.of(context);
    final AppUser? user = scope.auth.user;
    if (user == null) return;
    _loadMyPosts(scope.api, user.username);
    if (user.role == 'admin') {
      _loadPendingReports(scope.api);
    }
  }

  Future<void> _loadPendingReports(PicnicApi api) async {
    try {
      final List<PostReport> reports = await api.fetchReports(
        status: 'pending',
      );
      if (!mounted) return;
      setState(() {
        _pendingReports = reports.length;
        _pendingReportsError = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _pendingReportsError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _pendingReportsError = 'Could not check pending reports.');
    }
  }

  Future<void> _loadMyPosts(
    PicnicApi api,
    String username, {
    bool silent = false,
  }) async {
    if (!silent) {
      setState(() {
        _postsLoading = true;
        _postsError = null;
      });
    }
    try {
      final List<FeedPost> posts = await api.fetchUserPosts(username);
      if (!mounted) return;
      setState(() {
        _myPosts
          ..clear()
          ..addAll(posts);
        _postsLoading = false;
        _postsError = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _postsLoading = false;
        _postsError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _postsLoading = false;
        _postsError = 'Could not load your posts. Check your connection.';
      });
    }
  }

  Future<void> _refresh(PicnicApi api, AppUser user) async {
    await Future.wait(<Future<void>>[
      _loadMyPosts(api, user.username, silent: true),
      if (user.role == 'admin') _loadPendingReports(api),
    ]);
  }

  Future<void> _toggleLike(FeedPost post) async {
    final PicnicApi api = AppScope.of(context).api;
    final int index = _myPosts.indexWhere((FeedPost p) => p.id == post.id);
    if (index < 0) return;
    final FeedPost original = _myPosts[index];
    final bool nextLiked = !original.likedByMe;
    setState(() {
      _myPosts[index] = original.copyWith(
        likedByMe: nextLiked,
        likeCount: original.likeCount + (nextLiked ? 1 : -1),
      );
    });
    try {
      final LikeState state = await api.setLike(original.id, liked: nextLiked);
      if (!mounted) return;
      final int current = _myPosts.indexWhere(
        (FeedPost p) => p.id == original.id,
      );
      if (current == -1) return;
      setState(() {
        _myPosts[current] = _myPosts[current].copyWith(
          likedByMe: state.liked,
          likeCount: state.likeCount,
        );
      });
    } catch (error) {
      if (!mounted) return;
      final int current = _myPosts.indexWhere(
        (FeedPost p) => p.id == original.id,
      );
      if (current != -1) setState(() => _myPosts[current] = original);
      _snack(
        error is ApiException ? error.message : 'Could not update that like.',
      );
    }
  }

  Future<void> _deletePost(FeedPost post) async {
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
    if (confirmed != true || !mounted) return;
    final PicnicApi api = AppScope.of(context).api;
    try {
      await api.deletePost(post.id);
      if (!mounted) return;
      setState(() => _myPosts.removeWhere((FeedPost p) => p.id == post.id));
    } catch (error) {
      if (mounted) {
        _snack(
          error is ApiException ? error.message : 'Could not delete that post.',
        );
      }
    }
  }

  void _openRecipe(FeedPost post) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeDetailScreen.fromId(recipeId: post.recipe.id),
      ),
    );
  }

  Future<void> _openReports(PicnicApi api) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ReportsScreen()));
    if (!mounted) return;
    _loadPendingReports(api);
  }

  Future<void> _openRoles() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const RolesScreen()));
  }

  String get _pendingReportsCaption {
    final int? count = _pendingReports;
    if (count == null) {
      return _pendingReportsError == null
          ? 'Checking pending reports…'
          : 'Pending report count unavailable';
    }
    if (count == 0) return '0 pending reports awaiting review';
    if (count == 1) return '1 pending report awaiting review';
    return '$count pending reports awaiting review';
  }

  Future<void> _editProfile(AuthController auth, AppUser user) async {
    final PicnicApi api = AppScope.of(context).api;
    final _ProfileDraft? draft = await showModalBottomSheet<_ProfileDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kBg,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EditProfileSheet(
        api: api,
        name: user.displayName,
        username: user.username,
        avatarUrl: user.avatarUrl,
      ),
    );
    if (draft == null || !mounted) return;
    try {
      await auth.updateProfile(
        displayName: draft.name,
        username: draft.username,
        avatarUrl: draft.avatarKey,
        clearAvatar: draft.removeAvatar,
      );
      if (!mounted) return;
      setState(() {});
      final AppUser? updated = auth.user;
      if (updated != null) {
        _loadMyPosts(api, updated.username, silent: true);
      }
    } on ApiException catch (error) {
      if (mounted) _snack(error.message);
    } catch (_) {
      if (mounted) _snack('Could not update your profile.');
    }
  }

  Future<void> _confirmSignOut(AuthController auth) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Sign out?'),
          content: const Text(
            'You will need to sign in again to scan or post.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Sign out', style: TextStyle(color: kAlert)),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await auth.logout();
    if (!mounted) return;
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
  }

  void _onNavSelected(int index) {
    if (index == _profileTab) return;
    if (index == 0) {
      Navigator.of(context).maybePop();
      return;
    }
    if (index == 1) {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const PantryScreen()));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const RecipeLibraryScreen()),
    );
  }

  void _snack(String message) {
    showAppToast(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final AppScope scope = AppScope.of(context);
    final AuthController auth = scope.auth;
    final PicnicApi api = scope.api;
    final AppUser? user = auth.user;
    if (user == null) {
      return const SizedBox.shrink();
    }
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: flatAppBar(),
        body: Stack(
          children: <Widget>[
            Positioned.fill(
              child: SafeArea(
                child: RefreshIndicator(
                  onRefresh: () => _refresh(api, user),
                  color: kAccent,
                  backgroundColor: kBg,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(
                      bottom: bottomContentInset + 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const ScreenTitle(
                          title: 'Account',
                          sub: 'Your kitchen, your rules.',
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                          child: _profileCard(auth, user),
                        ),
                        if (user.role == 'admin')
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                            child: _reportsButton(api),
                          ),
                        if (user.role == 'admin')
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                            child: _rolesButton(),
                          ),
                        _sectionHeader('Your Picnic'),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _linksCard(),
                        ),
                        _myPostsSection(api, user),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            OverlayIslandNavBar(
              bar: IslandNavBar(
                items: kAppNavItems,
                currentIndex: _profileTab,
                onSelected: _onNavSelected,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _myPostsSection(PicnicApi api, AppUser user) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[_sectionHeader('Your posts'), _postsBody(api, user)],
    );
  }

  Widget _postsBody(PicnicApi api, AppUser user) {
    if (_postsLoading && _myPosts.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
        ),
      );
    }
    if (_postsError != null && _myPosts.isEmpty) {
      return _postsErrorState(api, user);
    }
    if (_myPosts.isEmpty) {
      return _emptyPostsState();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < _myPosts.length; i++) ...<Widget>[
          if (i > 0) const Divider(height: 1, thickness: 1, color: kLine),
          PostTile(
            post: _myPosts[i],
            onLike: () => _toggleLike(_myPosts[i]),
            onRecipeTap: () => _openRecipe(_myPosts[i]),
            onDelete: () => _deletePost(_myPosts[i]),
          ),
        ],
      ],
    );
  }

  Widget _postsErrorState(PicnicApi api, AppUser user) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Column(
        children: <Widget>[
          const Icon(LucideIcons.wifi_off, size: 30, color: kMuted),
          const SizedBox(height: 10),
          Text(
            _postsError!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5, height: 1.45, color: kMuted),
          ),
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: () => _loadMyPosts(api, user.username),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }

  Widget _emptyPostsState() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Column(
        children: <Widget>[
          Icon(LucideIcons.utensils, size: 34, color: kAccentSky),
          SizedBox(height: 10),
          Text(
            'No posts yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: kInk,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Share something you cooked and it will show up here.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.45, color: kMuted),
          ),
        ],
      ),
    );
  }

  Widget _reportsButton(PicnicApi api) {
    final bool hasPending = (_pendingReports ?? 0) > 0;
    return _adminActionButton(
      icon: LucideIcons.flag,
      title: 'Reports',
      subtitle: _pendingReportsCaption,
      iconBackground: hasPending ? kSunSoft : kAccentWash,
      iconColor: hasPending ? kInk : kAccentDeep,
      subtitleColor: hasPending ? kAlert : kMuted,
      subtitleWeight: hasPending ? FontWeight.w600 : FontWeight.w400,
      onTap: () => _openReports(api),
    );
  }

  Widget _rolesButton() {
    return _adminActionButton(
      icon: LucideIcons.users,
      title: 'Roles',
      subtitle: 'Promote people or remove admin access',
      onTap: _openRoles,
    );
  }

  Widget _adminActionButton({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color iconBackground = kAccentWash,
    Color iconColor = kAccentDeep,
    Color subtitleColor = kMuted,
    FontWeight subtitleWeight = FontWeight.w400,
  }) {
    return Material(
      color: kBg,
      elevation: 2,
      shadowColor: kAccent.withValues(alpha: 0.16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusLg),
        side: const BorderSide(color: kLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: kInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: subtitleWeight,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(LucideIcons.chevron_right, size: 18, color: kMuted),
            ],
          ),
        ),
      ),
    );
  }

  /// Compact filled action used inside the profile card. The label is allowed
  /// to shrink rather than overflow when two actions share the card width.
  Widget _profileActionButton({
    required IconData icon,
    required String label,
    required Color foreground,
    required Color background,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: foreground,
        backgroundColor: background,
        side: BorderSide.none,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontFamily: 'Nunito',
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 17),
            const SizedBox(width: 7),
            Text(label, maxLines: 1),
          ],
        ),
      ),
    );
  }

  Widget _profileCard(AuthController auth, AppUser user) {
    return Material(
      color: kBg,
      elevation: 3,
      shadowColor: kAccent.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusLg),
        side: const BorderSide(color: kLine),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                UserAvatar(
                  initials: user.initials,
                  avatarUrl: user.avatarUrl,
                  size: 74,
                  tint: kBlushWash,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        user.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 21,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: kInk,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        user.handle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: kMuted,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: <Widget>[
                          const Icon(LucideIcons.mail, size: 13, color: kMuted),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              user.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: kMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (user.role == 'admin')
                  Container(
                    margin: const EdgeInsets.only(left: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: kAccentWash,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Admin',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: kAccentDeep,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: _profileActionButton(
                    icon: LucideIcons.pencil,
                    label: 'Edit profile',
                    foreground: kAccentDeep,
                    background: kAccentWash,
                    onPressed: () => _editProfile(auth, user),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _profileActionButton(
                    icon: LucideIcons.log_out,
                    label: 'Sign out',
                    foreground: kAlert,
                    background: kAlertBg,
                    onPressed: () => _confirmSignOut(auth),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _linksCard() {
    return Material(
      color: kBg,
      elevation: 1,
      shadowColor: kAccent.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusLg),
        side: const BorderSide(color: kLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          _SettingRow(
            icon: LucideIcons.book_open,
            label: 'Recipe library',
            subtitle: 'Browse everything you can cook',
            trailing: const Icon(
              LucideIcons.chevron_right,
              size: 18,
              color: kMuted,
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const RecipeLibraryScreen(),
              ),
            ),
          ),
          const Divider(height: 1, thickness: 1, indent: 66, color: kLine),
          _SettingRow(
            icon: LucideIcons.refrigerator,
            label: 'Scan your fridge',
            subtitle: 'Turn photos into ingredient ideas',
            trailing: const Icon(
              LucideIcons.chevron_right,
              size: 18,
              color: kMuted,
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const FridgeSnapScreen()),
            ),
          ),
          const Divider(height: 1, thickness: 1, indent: 66, color: kLine),
          _SettingRow(
            icon: LucideIcons.sparkles,
            label: 'How Picnic works',
            subtitle: 'A little welcome tour, any time',
            trailing: const Icon(
              LucideIcons.chevron_right,
              size: 18,
              color: kMuted,
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const OnboardingScreen()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: kAccent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: kInk,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.label,
    required this.trailing,
    this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget content = Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: kAccentWash,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: kAccentDeep),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: kInk,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: kMuted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

class _PickedPhoto {
  const _PickedPhoto(this.bytes, this.name);

  final Uint8List bytes;
  final String name;
}

class _ProfileDraft {
  const _ProfileDraft({
    required this.name,
    required this.username,
    this.avatarKey,
    this.removeAvatar = false,
  });

  final String name;
  final String username;
  final String? avatarKey;
  final bool removeAvatar;
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.api,
    required this.name,
    required this.username,
    this.avatarUrl,
  });

  final PicnicApi api;
  final String name;
  final String username;
  final String? avatarUrl;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();
  late final TextEditingController _name = TextEditingController(
    text: widget.name,
  );
  late final TextEditingController _username = TextEditingController(
    text: widget.username,
  );
  _PickedPhoto? _photo;
  bool _removeAvatar = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    super.dispose();
  }

  bool get _hasPhoto =>
      _photo != null ||
      (!_removeAvatar && (widget.avatarUrl?.trim().isNotEmpty ?? false));

  String get _initials {
    final List<String> parts = _name.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    return parts
        .take(2)
        .map((String part) => part.substring(0, 1).toUpperCase())
        .join();
  }

  Future<void> _pickPhoto() async {
    if (_saving) return;
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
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
                padding: EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Text(
                  'Profile photo',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: kInk,
                  ),
                ),
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: const Icon(LucideIcons.camera, color: kAccent),
                title: const Text('Take a photo'),
                onTap: () => Navigator.of(context).pop(ImageSource.camera),
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: const Icon(LucideIcons.image, color: kAccent),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.of(context).pop(ImageSource.gallery),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (source == null || !mounted) return;
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photo = _PickedPhoto(bytes, file.name);
        _removeAvatar = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      final String target = source == ImageSource.camera
          ? 'camera'
          : 'photo library';
      setState(() => _error = 'Could not open the $target.');
    }
  }

  void _removeCurrentPhoto() {
    if (_saving) return;
    setState(() {
      _photo = null;
      _removeAvatar = true;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    String? avatarKey;
    final _PickedPhoto? photo = _photo;
    if (photo != null) {
      try {
        final image = await widget.api.uploadImage(
          photo.bytes,
          filename: photo.name,
        );
        avatarKey = image.key;
      } on ApiException catch (error) {
        if (!mounted) return;
        setState(() {
          _saving = false;
          _error = error.message;
        });
        return;
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _saving = false;
          _error = 'Could not upload your photo. Try again.';
        });
        return;
      }
    }

    if (!mounted) return;
    String username = _username.text.trim().replaceFirst('@', '');
    Navigator.of(context).pop(
      _ProfileDraft(
        name: _name.text.trim(),
        username: username,
        avatarKey: avatarKey,
        removeAvatar: _removeAvatar,
      ),
    );
  }

  Widget _avatarPreview() {
    const double size = 88;
    return Center(
      child: GestureDetector(
        onTap: _saving ? null : _pickPhoto,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              width: size,
              height: size,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: kLine, width: 2),
              ),
              child: _avatarContent(size),
            ),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: kAccent,
                  shape: BoxShape.circle,
                  border: Border.all(color: kBg, width: 2),
                ),
                child: const Icon(
                  LucideIcons.camera,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _avatarContent(double size) {
    final _PickedPhoto? photo = _photo;
    if (photo != null) {
      return Image.memory(
        photo.bytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        frameBuilder: imageRevealFrameBuilder,
      );
    }
    final String? source = widget.avatarUrl?.trim();
    if (!_removeAvatar && source != null && source.isNotEmpty) {
      return Image.network(
        source,
        width: size,
        height: size,
        fit: BoxFit.cover,
        frameBuilder: imageRevealFrameBuilder,
        errorBuilder: (_, _, _) => _monogram(size),
      );
    }
    return _monogram(size);
  }

  Widget _monogram(double size) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: kAccentWash,
      child: Text(
        _initials,
        style: TextStyle(
          fontSize: size * 0.32,
          fontWeight: FontWeight.w800,
          color: kAccentDeep,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'Edit profile',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: kInk,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Update how your name and username appear across Picnic.',
                  style: TextStyle(fontSize: 13.5, height: 1.4, color: kMuted),
                ),
                const SizedBox(height: 16),
                _avatarPreview(),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    TextButton.icon(
                      onPressed: _saving ? null : _pickPhoto,
                      icon: const Icon(LucideIcons.camera, size: 17),
                      label: Text(_hasPhoto ? 'Change photo' : 'Add photo'),
                    ),
                    if (_hasPhoto)
                      TextButton.icon(
                        onPressed: _saving ? null : _removeCurrentPhoto,
                        style: TextButton.styleFrom(foregroundColor: kAlert),
                        icon: const Icon(LucideIcons.trash, size: 16),
                        label: const Text('Remove'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Name'),
                  onChanged: (_) => setState(() {}),
                  validator: (String? value) =>
                      value == null || value.trim().isEmpty
                      ? 'Add your name'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _username,
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    helperText: 'Letters, numbers, dots and underscores',
                  ),
                  onFieldSubmitted: (_) => _save(),
                  validator: (String? value) {
                    final String username = (value ?? '').trim().replaceFirst(
                      '@',
                      '',
                    );
                    if (!RegExp(r'^[a-zA-Z0-9_.]{3,30}$').hasMatch(username)) {
                      return 'Use 3-30 letters, numbers, dots or underscores';
                    }
                    return null;
                  },
                ),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: kAlertBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: kAlert,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                PrimaryButton(
                  label: _saving ? 'Saving…' : 'Save changes',
                  onTap: _saving ? null : _save,
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
