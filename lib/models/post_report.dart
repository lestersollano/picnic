import 'feed_post.dart';

/// One post report from the admin queue. Mirrors models.PostReport on the
/// backend; [post] is absent when the reported post was deleted.
class PostReport {
  const PostReport({
    required this.id,
    required this.postId,
    required this.reason,
    required this.reporter,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.post,
  });

  final String id;
  final String postId;
  final String reason;
  final FeedAuthor reporter;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final FeedPost? post;

  bool get isPending => status == 'pending';

  PostReport copyWith({String? status, FeedPost? post}) {
    return PostReport(
      id: id,
      postId: postId,
      reason: reason,
      reporter: reporter,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt,
      post: post ?? this.post,
    );
  }

  factory PostReport.fromJson(Map<String, dynamic> json) {
    final dynamic rawPost = json['post'];
    return PostReport(
      id: json['id'] as String,
      postId: json['postId'] as String,
      reason: json['reason'] as String? ?? '',
      reporter: FeedAuthor.fromJson(
        json['reporter'] as Map<String, dynamic>? ??
            <String, dynamic>{
              'id': '',
              'username': 'unknown',
              'displayName': 'Unknown reporter',
            },
      ),
      status: json['status'] as String? ?? 'pending',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      post: rawPost is Map<String, dynamic> ? FeedPost.fromJson(rawPost) : null,
    );
  }
}
