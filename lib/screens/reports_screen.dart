import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../app_scope.dart';
import '../models/feed_post.dart';
import '../models/post_report.dart';
import '../services/picnic_api.dart';
import '../theme/app_theme.dart';
import '../utils/time_ago.dart';
import '../widgets/app_background.dart';
import '../widgets/app_toast.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/post_tile.dart';
import '../widgets/remote_image.dart';
import '../widgets/screen_title.dart';
import '../widgets/user_avatar.dart';

enum _ReportFilter {
  pending('Pending'),
  resolved('Resolved'),
  all('All');

  const _ReportFilter(this.label);

  final String label;
}

/// All report cases that point at the same post.
class _ReportedPost {
  const _ReportedPost({required this.postId, required this.reports, this.post});

  final String postId;
  final List<PostReport> reports;
  final FeedPost? post;

  PostReport get latest => reports.first;

  int get pendingCount =>
      reports.where((PostReport report) => report.isPending).length;

  bool get needsReview => pendingCount > 0;
}

/// Admin-only moderation queue backed by GET/PATCH /api/v1/admin/reports.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  PicnicApi? _api;
  bool _started = false;
  bool _loading = true;
  String? _error;
  _ReportFilter _filter = _ReportFilter.pending;

  /// Every report case. Cards are grouped by post, so one post appears once.
  List<PostReport> _reports = <PostReport>[];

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
      final List<PostReport> reports = await api.fetchReports();
      if (!mounted) return;
      setState(() {
        _reports = reports;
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
        _error = 'Could not load the reports.';
      });
    }
  }

  void _selectFilter(_ReportFilter filter) {
    if (_filter == filter) return;
    setState(() => _filter = filter);
  }

  Future<bool> _setStatus(PostReport report, String status) async {
    final PicnicApi? api = _api;
    if (api == null) return false;
    try {
      final PostReport updated = await api.updateReportStatus(
        report.id,
        status,
      );
      if (!mounted) return false;
      setState(() {
        _reports = <PostReport>[
          for (final PostReport item in _reports)
            item.id == report.id ? item.copyWith(status: updated.status) : item,
        ];
      });
      _snack(
        status == 'resolved'
            ? 'Report marked as resolved.'
            : 'Report reopened.',
      );
      return true;
    } on ApiException catch (error) {
      if (mounted) _snack(error.message);
      return false;
    } catch (_) {
      if (mounted) _snack('Could not update that report.');
      return false;
    }
  }

  /// One card per post. The message on each card is the newest report case.
  List<_ReportedPost> get _reportedPosts {
    final List<PostReport> sorted = List<PostReport>.of(_reports)
      ..sort((PostReport a, PostReport b) {
        final int byDate = b.createdAt.compareTo(a.createdAt);
        return byDate != 0 ? byDate : b.id.compareTo(a.id);
      });

    final Map<String, List<PostReport>> grouped = <String, List<PostReport>>{};
    for (final PostReport report in sorted) {
      grouped.putIfAbsent(report.postId, () => <PostReport>[]).add(report);
    }

    final List<_ReportedPost> posts = grouped.entries.map((
      MapEntry<String, List<PostReport>> entry,
    ) {
      FeedPost? post;
      for (final PostReport report in entry.value) {
        if (report.post != null) {
          post = report.post;
          break;
        }
      }
      return _ReportedPost(postId: entry.key, reports: entry.value, post: post);
    }).toList();

    posts.sort(
      (_ReportedPost a, _ReportedPost b) =>
          b.latest.createdAt.compareTo(a.latest.createdAt),
    );

    return switch (_filter) {
      _ReportFilter.pending =>
        posts.where((_ReportedPost post) => post.needsReview).toList(),
      _ReportFilter.resolved =>
        posts.where((_ReportedPost post) => !post.needsReview).toList(),
      _ReportFilter.all => posts,
    };
  }

  String _reportedAgo(DateTime value) {
    final String label = timeAgo(value);
    return label == 'now' ? 'just now' : '$label ago';
  }

  String _reportCount(int count) => count == 1 ? '1 report' : '$count reports';

  void _snack(String message) {
    showAppToast(context, message);
  }

  Future<void> _showReportCases(_ReportedPost group) async {
    final PicnicApi? api = _api;
    final List<PostReport> reports = List<PostReport>.of(group.reports);
    FeedPost? post = group.post;
    bool actionBusy = false;
    final Set<String> busy = <String>{};
    final double sheetHeight = MediaQuery.sizeOf(context).height * 0.76;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kBg,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            Future<void> finishAction(
              PostModeration result,
              String message,
            ) async {
              post = result.post;
              for (int i = 0; i < reports.length; i++) {
                reports[i] = reports[i].copyWith(
                  status: 'resolved',
                  post: result.post,
                );
              }
              _applyPostResolution(group.postId, post: result.post);
              if (!sheetContext.mounted) return;
              setSheetState(() => actionBusy = false);
              _snack(message);
            }

            Future<void> keepPost() async {
              if (api == null || actionBusy || post == null) return;
              setSheetState(() => actionBusy = true);
              try {
                final PostModeration result = await api.keepPost(group.postId);
                await finishAction(
                  result,
                  'Post kept. Every report is now resolved.',
                );
              } on ApiException catch (error) {
                if (!sheetContext.mounted) return;
                setSheetState(() => actionBusy = false);
                _snack(error.message);
              } catch (_) {
                if (!sheetContext.mounted) return;
                setSheetState(() => actionBusy = false);
                _snack('Could not keep that post.');
              }
            }

            Future<void> removePost() async {
              if (api == null || actionBusy || post == null) return;
              setSheetState(() => actionBusy = true);
              try {
                final PostModeration result = await api.removePostByAdmin(
                  group.postId,
                );
                await finishAction(
                  result,
                  'Post removed. It is hidden from the public feed.',
                );
              } on ApiException catch (error) {
                if (!sheetContext.mounted) return;
                setSheetState(() => actionBusy = false);
                _snack(error.message);
              } catch (_) {
                if (!sheetContext.mounted) return;
                setSheetState(() => actionBusy = false);
                _snack('Could not remove that post.');
              }
            }

            final List<Widget> caseWidgets = <Widget>[];
            for (int index = 0; index < reports.length; index++) {
              if (index > 0) {
                caseWidgets.add(const SizedBox(height: 10));
              }
              final PostReport report = reports[index];
              final bool reportBusy = busy.contains(report.id);
              caseWidgets.add(
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _reportCase(
                    context,
                    report: report,
                    busy: reportBusy,
                    onToggle: () async {
                      if (reportBusy) return;
                      setSheetState(() => busy.add(report.id));
                      final bool changed = await _setStatus(report, 'pending');
                      if (!sheetContext.mounted) return;
                      setSheetState(() {
                        busy.remove(report.id);
                        if (!changed) return;
                        final int index = reports.indexWhere(
                          (PostReport item) => item.id == report.id,
                        );
                        if (index != -1) {
                          reports[index] = reports[index].copyWith(
                            status: 'pending',
                          );
                        }
                      });
                    },
                  ),
                ),
              );
            }

            return SafeArea(
              top: false,
              child: SizedBox(
                height: sheetHeight,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 20),
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 2),
                      child: Row(
                        children: <Widget>[
                          const Expanded(
                            child: Text(
                              'Reports for this post',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: kInk,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            _reportCount(reports.length),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: kAccentDeep,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _modalPostPreview(post),
                    _moderationActions(
                      post: post,
                      busy: actionBusy,
                      onKeep: keepPost,
                      onRemove: removePost,
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1, thickness: 1, color: kLine),
                    const SizedBox(height: 12),
                    ...caseWidgets,
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Resolves the grouped reports locally after an admin keeps or removes a
  /// post, so the card and filter state update without a full reload.
  void _applyPostResolution(String postId, {required FeedPost post}) {
    setState(() {
      _reports = <PostReport>[
        for (final PostReport item in _reports)
          item.postId == postId
              ? item.copyWith(status: 'resolved', post: post)
              : item,
      ];
    });
  }

  Widget _moderationActions({
    required FeedPost? post,
    required bool busy,
    required VoidCallback onKeep,
    required VoidCallback onRemove,
  }) {
    final bool removed = post?.isRemovedByAdmin ?? false;
    final bool enabled = post != null && !busy;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Row(
        children: <Widget>[
          Expanded(
            child: OutlinedButton.icon(
              onPressed: enabled ? onKeep : null,
              icon: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.check, size: 17),
              label: const Text('Keep Post'),
              style: OutlinedButton.styleFrom(
                foregroundColor: kAccentDeep,
                backgroundColor: kAccentWash,
                disabledForegroundColor: kMuted,
                disabledBackgroundColor: kAccentWash.withValues(alpha: 0.5),
                side: BorderSide.none,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: enabled && !removed ? onRemove : null,
              icon: const Icon(LucideIcons.eye_off, size: 17),
              label: const Text('Remove Post'),
              style: OutlinedButton.styleFrom(
                foregroundColor: kAlert,
                backgroundColor: kAlertBg,
                disabledForegroundColor: kMuted,
                disabledBackgroundColor: kAlertBg.withValues(alpha: 0.55),
                side: BorderSide.none,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modalPostPreview(FeedPost? post) {
    if (post == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: kAlertBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kCreamLine),
          ),
          child: const Row(
            children: <Widget>[
              Icon(LucideIcons.flag, size: 16, color: kAlert),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'The reported post is no longer available.',
                  style: TextStyle(fontSize: 12, color: kAlert),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return PostTile(post: post, showMenu: false);
  }

  Widget _reportCase(
    BuildContext context, {
    required PostReport report,
    required bool busy,
    required VoidCallback onToggle,
  }) {
    final String name = report.reporter.displayName.isEmpty
        ? '@${report.reporter.username}'
        : report.reporter.displayName;
    final String date = MaterialLocalizations.of(context)
        .formatMediumDate(report.createdAt.toLocal());

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: kCream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kCreamLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              UserAvatar(
                initials: report.reporter.initials,
                avatarUrl: report.reporter.avatarUrl,
                size: 32,
                tint: kBlushWash,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: kInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$date · ${_reportedAgo(report.createdAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: kMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _statusPill(report.isPending),
                  if (!report.isPending) ...<Widget>[
                    const SizedBox(width: 2),
                    if (busy)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      )
                    else
                      TextButton.icon(
                        onPressed: onToggle,
                        icon: const Icon(LucideIcons.rotate_ccw, size: 14),
                        label: const Text('Reopen'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: const TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            report.reason,
            style: const TextStyle(
              fontSize: 13,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: kInk,
            ),
          ),
        ],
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const ScreenTitle(
                title: 'Reports',
                sub: 'Every reported post, with all of its reports in one place.',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Row(
                  children: <Widget>[
                    for (final _ReportFilter filter
                        in _ReportFilter.values) ...<Widget>[
                      if (filter != _ReportFilter.values.first)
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
    );
  }

  Widget _filterPill(_ReportFilter filter) {
    final bool selected = _filter == filter;
    return Material(
      color: selected ? kAccentWash : Colors.transparent,
      shape: StadiumBorder(side: BorderSide(color: selected ? kAccent : kLine)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => _selectFilter(filter),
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
    final List<_ReportedPost> posts = _reportedPosts;
    if (_loading && _reports.isEmpty) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.4),
        ),
      );
    }
    if (_error != null && _reports.isEmpty) {
      return _message(_error!, icon: LucideIcons.wifi_off, retry: true);
    }
    if (posts.isEmpty) {
      return _message(
        switch (_filter) {
          _ReportFilter.pending =>
            'No posts with pending reports. The feed is all clear.',
          _ReportFilter.resolved => 'No posts with resolved reports yet.',
          _ReportFilter.all => 'No reports have come in yet.',
        },
        icon: _filter == _ReportFilter.pending
            ? LucideIcons.shield
            : LucideIcons.inbox,
      );
    }
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      color: kAccent,
      backgroundColor: kBg,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: posts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (BuildContext context, int index) {
          return _postReportsCard(posts[index]);
        },
      ),
    );
  }

  Widget _postReportsCard(_ReportedPost group) {
    final FeedPost? post = group.post;
    final PostReport latest = group.latest;

    return Material(
      color: kBg,
      elevation: 1,
      shadowColor: kAccent.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusLg),
        side: const BorderSide(color: kLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showReportCases(group),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _postThumbnail(post),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          post?.recipe.title ?? 'Post no longer available',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: kInk,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          post == null
                              ? 'The reported post was removed'
                              : post.isRemovedByAdmin
                              ? 'Removed by admin · @${post.author.username}'
                              : 'by @${post.author.username}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: post?.isRemovedByAdmin == true
                                ? kAlert
                                : kMuted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_reportCount(group.reports.length)} · latest ${_reportedAgo(latest.createdAt)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: kAccentDeep,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _statusPill(group.needsReview),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      group.needsReview
                          ? '${group.pendingCount} awaiting review'
                          : 'All reports reviewed',
                      style: const TextStyle(fontSize: 11.5, color: kMuted),
                    ),
                  ),
                  Text(
                    'View all ${group.reports.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: kAccentDeep,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    LucideIcons.chevron_right,
                    size: 16,
                    color: kAccentDeep,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _postThumbnail(FeedPost? post) {
    final String imageUrl = post == null
        ? ''
        : (post.images.isNotEmpty
              ? post.images.first.url
              : post.recipe.imageUrl);
    return SizedBox(
      width: 54,
      height: 54,
      child: post == null
          ? Container(
              decoration: BoxDecoration(
                color: kAlertBg,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: kCreamLine),
              ),
              child: const Icon(LucideIcons.flag, size: 20, color: kAlert),
            )
          : RemoteImage(url: imageUrl, radius: 11),
    );
  }

  Widget _statusPill(bool pending) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: pending ? kSunSoft : kAccentWash,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        pending ? 'Needs review' : 'Resolved',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: pending ? kInk : kAccentDeep,
        ),
      ),
    );
  }

  Widget _message(
    String message, {
    required IconData icon,
    bool retry = false,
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
