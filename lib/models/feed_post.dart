class FeedAuthor {
  const FeedAuthor({
    required this.id,
    required this.username,
    required this.displayName,
    this.avatarUrl,
  });

  final String id;
  final String username;
  final String displayName;
  final String? avatarUrl;

  String get initials {
    final List<String> parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return username.isEmpty ? '?' : username.substring(0, 1).toUpperCase();
    }
    return parts
        .take(2)
        .map((String part) => part.substring(0, 1).toUpperCase())
        .join();
  }

  factory FeedAuthor.fromJson(Map<String, dynamic> json) {
    return FeedAuthor(
      id: json['id'] as String,
      username: json['username'] as String,
      displayName: json['displayName'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String?,
    );
  }
}

class FeedRecipe {
  const FeedRecipe({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.kcal,
    required this.proteinGrams,
    required this.fatGrams,
    required this.difficulty,
    required this.serving,
    required this.estimatedTimeMinutes,
  });

  final String id;
  final String title;
  final String imageUrl;
  final int kcal;
  final int proteinGrams;
  final int fatGrams;
  final String difficulty;
  final int serving;
  final int estimatedTimeMinutes;

  factory FeedRecipe.fromJson(Map<String, dynamic> json) {
    return FeedRecipe(
      id: json['id'] as String,
      title: json['title'] as String,
      imageUrl: json['imageUrl'] as String? ?? '',
      kcal: json['kcal'] as int? ?? 0,
      proteinGrams: json['proteinGrams'] as int? ?? 0,
      fatGrams: json['fatGrams'] as int? ?? 0,
      difficulty: json['difficulty'] as String? ?? 'easy',
      serving: json['serving'] as int? ?? 1,
      estimatedTimeMinutes: json['estimatedTimeMinutes'] as int? ?? 0,
    );
  }
}

class FeedImage {
  const FeedImage({
    required this.id,
    required this.url,
    required this.sequence,
  });

  final String id;
  final String url;
  final int sequence;

  factory FeedImage.fromJson(Map<String, dynamic> json) {
    return FeedImage(
      id: json['id'] as String,
      url: json['imageUrl'] as String? ?? '',
      sequence: json['sequence'] as int? ?? 0,
    );
  }
}

class FeedPost {
  const FeedPost({
    required this.id,
    required this.author,
    required this.recipe,
    required this.images,
    required this.likeCount,
    required this.likedByMe,
    required this.isMine,
    required this.createdAt,
    this.caption,
    this.isRemovedByAdmin = false,
  });

  final String id;
  final String? caption;
  final FeedAuthor author;
  final FeedRecipe recipe;
  final List<FeedImage> images;
  final int likeCount;
  final bool likedByMe;
  final bool isMine;
  final bool isRemovedByAdmin;
  final DateTime createdAt;

  FeedPost copyWith({int? likeCount, bool? likedByMe, bool? isRemovedByAdmin}) {
    return FeedPost(
      id: id,
      caption: caption,
      author: author,
      recipe: recipe,
      images: images,
      likeCount: likeCount ?? this.likeCount,
      likedByMe: likedByMe ?? this.likedByMe,
      isMine: isMine,
      isRemovedByAdmin: isRemovedByAdmin ?? this.isRemovedByAdmin,
      createdAt: createdAt,
    );
  }

  factory FeedPost.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawImages =
        json['images'] as List<dynamic>? ?? <dynamic>[];
    return FeedPost(
      id: json['id'] as String,
      caption: json['caption'] as String?,
      author: FeedAuthor.fromJson(json['author'] as Map<String, dynamic>),
      recipe: FeedRecipe.fromJson(json['recipe'] as Map<String, dynamic>),
      images: rawImages
          .map((dynamic e) => FeedImage.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      likeCount: json['likeCount'] as int? ?? 0,
      likedByMe: json['likedByMe'] as bool? ?? false,
      isMine: json['isMine'] as bool? ?? false,
      isRemovedByAdmin: json['isRemovedByAdmin'] as bool? ?? false,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class LikeState {
  const LikeState({required this.liked, required this.likeCount});
  final bool liked;
  final int likeCount;
}

/// Result of an admin moderation decision on a whole reported post.
class PostModeration {
  const PostModeration({required this.post, required this.resolvedCount});

  final FeedPost post;
  final int resolvedCount;
}

class UploadedImage {
  const UploadedImage({required this.key, required this.url});
  final String key;
  final String url;
}
