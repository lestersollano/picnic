import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../app_scope.dart';
import '../models/app_user.dart';
import '../services/picnic_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_toast.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/screen_title.dart';
import '../widgets/user_avatar.dart';

/// Admin-only account manager backed by GET /api/v1/admin/users and
/// PATCH /api/v1/admin/users/:id/role. Admins are listed first, then every
/// normal user, and each row can promote or demote that account.
class RolesScreen extends StatefulWidget {
  const RolesScreen({super.key});

  @override
  State<RolesScreen> createState() => _RolesScreenState();
}

class _RolesScreenState extends State<RolesScreen> {
  PicnicApi? _api;
  String? _currentUserId;
  bool _started = false;
  bool _loading = true;
  String? _error;
  List<AppUser> _users = <AppUser>[];
  final Set<String> _busy = <String>{};
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final AppScope scope = AppScope.of(context);
    _api = scope.api;
    _currentUserId = scope.auth.user?.id;
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    final PicnicApi? api = _api;
    if (api == null) return;
    if (!silent) setState(() => _loading = true);
    try {
      final List<AppUser> users = await api.fetchAdminUsers();
      if (!mounted) return;
      setState(() {
        _users = _sorted(users);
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
        _error = 'Could not load the accounts.';
      });
    }
  }

  List<AppUser> _sorted(Iterable<AppUser> users) {
    final List<AppUser> sorted = List<AppUser>.of(users);
    sorted.sort((AppUser a, AppUser b) {
      final int aRank = a.role == 'admin' ? 0 : 1;
      final int bRank = b.role == 'admin' ? 0 : 1;
      if (aRank != bRank) return aRank.compareTo(bRank);
      final String aName = (a.displayName.isEmpty ? a.username : a.displayName)
          .toLowerCase();
      final String bName = (b.displayName.isEmpty ? b.username : b.displayName)
          .toLowerCase();
      final int byName = aName.compareTo(bName);
      return byName != 0 ? byName : a.username.compareTo(b.username);
    });
    return sorted;
  }

  String get _query => _search.text.trim().toLowerCase();

  bool _matchesSearch(AppUser user) {
    final String query = _query;
    if (query.isEmpty) return true;
    return user.displayName.toLowerCase().contains(query) ||
        user.username.toLowerCase().contains(query) ||
        user.email.toLowerCase().contains(query);
  }

  List<AppUser> get _visibleUsers =>
      _users.where(_matchesSearch).toList(growable: false);

  List<AppUser> get _admins =>
      _visibleUsers.where((AppUser user) => user.role == 'admin').toList();

  List<AppUser> get _members =>
      _visibleUsers.where((AppUser user) => user.role != 'admin').toList();

  void _clearSearch() {
    _search.clear();
    setState(() {});
  }

  String _name(AppUser user) =>
      user.displayName.isEmpty ? '@${user.username}' : user.displayName;

  void _snack(String message) {
    showAppToast(context, message);
  }

  Future<void> _changeRole(AppUser user) async {
    final PicnicApi? api = _api;
    if (api == null || _busy.contains(user.id) || user.id == _currentUserId) {
      return;
    }
    final bool promote = user.role != 'admin';
    final String name = _name(user);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            promote ? 'Make $name an admin?' : 'Remove $name as admin?',
          ),
          content: Text(
            promote
                ? 'Admins can review reports and remove posts from the community feed.'
                : 'They will lose access to Reports and Roles and become a normal user again.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(promote ? 'Make admin' : 'Make user'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy.add(user.id));
    try {
      final AppUser updated = await api.updateUserRole(
        user.id,
        promote ? 'admin' : 'user',
      );
      if (!mounted) return;
      setState(() {
        _users = _sorted(<AppUser>[
          for (final AppUser item in _users)
            item.id == updated.id ? updated : item,
        ]);
        _busy.remove(user.id);
      });
      _snack(
        promote ? '$name is now an admin.' : '$name is no longer an admin.',
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _busy.remove(user.id));
      _snack(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy.remove(user.id));
      _snack('Could not update that account.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: flatAppBar(),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const ScreenTitle(
                title: 'Roles',
                sub: 'Admins look after the community. Everyone else cooks.',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search by name, username or email',
                    prefixIcon: const Icon(LucideIcons.search, size: 18),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(LucideIcons.x, size: 17),
                            onPressed: _clearSearch,
                          ),
                  ),
                ),
              ),
              Expanded(child: _body()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading && _users.isEmpty) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.4),
        ),
      );
    }
    if (_error != null && _users.isEmpty) {
      return _message(_error!, icon: LucideIcons.wifi_off, retry: true);
    }
    if (_users.isEmpty) {
      return _message('No accounts to show yet.', icon: LucideIcons.users);
    }

    final List<AppUser> admins = _admins;
    final List<AppUser> members = _members;
    if (admins.isEmpty && members.isEmpty) {
      return _message(
        'No accounts match "${_search.text.trim()}".',
        icon: LucideIcons.search,
        retry: true,
        retryLabel: 'Clear search',
        onRetry: _clearSearch,
      );
    }
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      color: kAccent,
      backgroundColor: kBg,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        children: <Widget>[
          _sectionHeader(
            title: 'Admins',
            subtitle: 'Can review reports and remove posts',
            icon: LucideIcons.shield_check,
            count: admins.length,
          ),
          if (admins.isEmpty)
            _emptySection(
              _query.isEmpty
                  ? 'No admins left. That should not happen.'
                  : 'No admins match that search.',
            )
          else
            for (int i = 0; i < admins.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 10),
              _userCard(admins[i]),
            ],
          const SizedBox(height: 24),
          _sectionHeader(
            title: 'Normal users',
            subtitle: 'Can share dishes, scan fridges and save recipes',
            icon: LucideIcons.users,
            count: members.length,
          ),
          if (members.isEmpty)
            _emptySection(
              _query.isEmpty
                  ? 'No normal users yet.'
                  : 'No normal users match that search.',
            )
          else
            for (int i = 0; i < members.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 10),
              _userCard(members[i]),
            ],
        ],
      ),
    );
  }

  Widget _sectionHeader({
    required String title,
    required String subtitle,
    required IconData icon,
    required int count,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: kAccentWash,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: kAccentDeep),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: kInk,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: kMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: kCream,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: kCreamLine),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: kAccentDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptySection(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        color: kCream,
        borderRadius: BorderRadius.circular(kRadius),
        border: Border.all(color: kCreamLine),
      ),
      child: Text(
        message,
        style: const TextStyle(fontSize: 12.5, color: kMuted),
      ),
    );
  }

  Widget _userCard(AppUser user) {
    final bool isAdmin = user.role == 'admin';
    final bool isMe = user.id == _currentUserId;
    final bool busy = _busy.contains(user.id);

    return Material(
      color: kBg,
      elevation: 1,
      shadowColor: kAccent.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusLg),
        side: const BorderSide(color: kLine),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
        child: Row(
          children: <Widget>[
            UserAvatar(
              initials: user.initials,
              avatarUrl: user.avatarUrl,
              size: 44,
              tint: isAdmin ? kAccentWash : kBlushWash,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          _name(user),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: kInk,
                          ),
                        ),
                      ),
                      if (isMe) ...<Widget>[
                        const SizedBox(width: 6),
                        _pill(
                          'You',
                          color: kAccentWash,
                          textColor: kAccentDeep,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.handle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: kMuted,
                    ),
                  ),
                  if (user.email.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 1),
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: kMuted),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (isMe)
              _pill('Admin', color: kAccentWash, textColor: kAccentDeep)
            else if (busy)
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              )
            else
              _roleButton(user, promote: !isAdmin),
          ],
        ),
      ),
    );
  }

  Widget _pill(String label, {required Color color, required Color textColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: textColor,
        ),
      ),
    );
  }

  Widget _roleButton(AppUser user, {required bool promote}) {
    return OutlinedButton.icon(
      onPressed: () => _changeRole(user),
      icon: Icon(
        promote ? LucideIcons.arrow_up : LucideIcons.arrow_down,
        size: 14,
      ),
      label: Text(promote ? 'Make admin' : 'Make user'),
      style: OutlinedButton.styleFrom(
        foregroundColor: promote ? kAccentDeep : kAlert,
        backgroundColor: promote ? kAccentWash : kAlertBg,
        side: BorderSide.none,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
          fontFamily: 'Nunito',
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _message(
    String message, {
    required IconData icon,
    bool retry = false,
    String retryLabel = 'Try again',
    VoidCallback? onRetry,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 34, color: kAccentSky),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.4, color: kMuted),
            ),
            if (retry) ...<Widget>[
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: onRetry ?? _load,
                child: Text(retryLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
