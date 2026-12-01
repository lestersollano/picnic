import 'dart:typed_data';

import '../models/app_user.dart';
import '../models/feed_post.dart';
import '../models/food_item.dart';
import '../models/fridge_state.dart';
import '../models/post_report.dart';
import '../models/recipe.dart';

/// The backend operations used by the UI. Keeping this as an interface lets
/// widget tests run against an in-memory fake instead of a live server.
abstract class PicnicApi {
  String? get token;
  set token(String? value);
  String get baseUrl;

  Future<AuthSession> login({
    required String identifier,
    required String password,
  });

  Future<AuthSession> register({
    required String username,
    required String email,
    required String password,
    required String displayName,
  });

  Future<AppUser> me();

  /// Remembers that the signed-in account has seen the welcome tour.
  Future<AppUser> completeOnboarding();
  Future<void> logout();
  Future<AppUser> updateProfile({
    String? displayName,
    String? username,
    String? avatarUrl,
    bool clearAvatar = false,
  });

  Future<List<FeedPost>> fetchFeed({int limit = 20});

  /// Every post authored by [username], newest first. Pages through the feed
  /// until the account's whole history has been collected.
  Future<List<FeedPost>> fetchUserPosts(String username);
  Future<FeedPost> createPost({
    required String recipeId,
    String? caption,
    List<String> imageKeys = const <String>[],
  });
  Future<LikeState> setLike(String postId, {required bool liked});
  Future<void> reportPost(String postId, String reason);
  Future<void> deletePost(String postId);

  /// Admin account list. Admins are returned first, then normal users.
  Future<List<AppUser>> fetchAdminUsers();

  /// Promotes or demotes an account. [role] is 'admin' or 'user'.
  Future<AppUser> updateUserRole(String id, String role);

  /// Admin queue. Pass [status] of 'pending' or 'resolved'; omit it for all.
  Future<List<PostReport>> fetchReports({String? status});
  Future<PostReport> updateReportStatus(String id, String status);

  /// Resolves every report on a post and leaves the post visible.
  Future<PostModeration> keepPost(String postId);

  /// Hides the post from public feeds and resolves its reports.
  Future<PostModeration> removePostByAdmin(String postId);

  Future<List<Recipe>> fetchRecipes({String? query});
  Future<Recipe> fetchRecipe(String id);

  /// Deletes a recipe the signed-in user owns. Posts sharing it are removed
  /// too.
  Future<void> deleteRecipe(String id);
  Future<RecipeResult> suggestRecipes(
    List<String> items, {
    bool savePantry = true,
  });

  /// Asks Picnic AI for one more recipe in the ready or missing section.
  Future<RecipeResult> suggestMoreRecipes(
    List<String> items, {
    required bool missingIngredients,
  });
  Future<List<FoodItem>> fetchPantry();

  /// The saved fridge items plus the photos from recent scans.
  Future<FridgeState> fetchFridge();

  Future<List<FoodItem>> scanFridge(List<Uint8List> photos);
  Future<UploadedImage> uploadImage(
    Uint8List bytes, {
    String filename = 'image.jpg',
  });
}

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() => message;
}
