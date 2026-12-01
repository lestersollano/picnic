import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/app_user.dart';
import '../models/feed_post.dart';
import '../models/food_item.dart';
import '../models/fridge_state.dart';
import '../models/post_report.dart';
import '../models/recipe.dart';
import 'picnic_api.dart';

/// Android emulators reach the host through 10.0.2.2. Override with:
/// flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080
class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );
}

class ApiClient implements PicnicApi {
  ApiClient({required String baseUrl, http.Client? client})
    : _baseUrl = baseUrl.replaceFirst(RegExp(r'/\$'), ''),
      _client = client ?? http.Client();

  final String _baseUrl;
  final http.Client _client;

  @override
  String? token;

  @override
  String get baseUrl => _baseUrl;

  Uri _uri(String path, [Map<String, String>? query]) {
    final Uri base = Uri.parse(_baseUrl);
    return base.replace(
      path: '${base.path}$path',
      queryParameters: query == null || query.isEmpty ? null : query,
    );
  }

  Map<String, String> _headers({bool json = true}) {
    return <String, String>{
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
      if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    final Map<String, dynamic> data = await _json(
      'POST',
      '/api/v1/auth/login',
      body: <String, dynamic>{'identifier': identifier, 'password': password},
    );
    return AuthSession.fromJson(data);
  }

  @override
  Future<AuthSession> register({
    required String username,
    required String email,
    required String password,
    required String displayName,
  }) async {
    final Map<String, dynamic> data = await _json(
      'POST',
      '/api/v1/auth/register',
      body: <String, dynamic>{
        'username': username,
        'email': email,
        'password': password,
        'displayName': displayName,
      },
    );
    return AuthSession.fromJson(data);
  }

  @override
  Future<AppUser> me() async {
    final Map<String, dynamic> data = await _json('GET', '/api/v1/auth/me');
    return AppUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  @override
  Future<AppUser> completeOnboarding() async {
    final Map<String, dynamic> data = await _json(
      'POST',
      '/api/v1/users/me/onboarding',
    );
    return AppUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  @override
  Future<void> logout() async {
    try {
      await _json('POST', '/api/v1/auth/logout');
    } on ApiException {
      // The local token is cleared regardless of server reachability.
    }
  }

  @override
  Future<AppUser> updateProfile({
    String? displayName,
    String? username,
    String? avatarUrl,
    bool clearAvatar = false,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};
    if (displayName != null) body['displayName'] = displayName;
    if (username != null) body['username'] = username;
    if (avatarUrl != null) body['avatarUrl'] = avatarUrl;
    if (clearAvatar) body['clearAvatar'] = true;
    final Map<String, dynamic> data = await _json(
      'PATCH',
      '/api/v1/users/me',
      body: body,
    );
    return AppUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  @override
  Future<List<FeedPost>> fetchFeed({int limit = 20}) async {
    final Map<String, dynamic> data = await _json(
      'GET',
      '/api/v1/feed',
      query: <String, String>{'limit': '$limit'},
    );
    final List<dynamic> posts = data['posts'] as List<dynamic>? ?? <dynamic>[];
    return posts
        .map((dynamic e) => FeedPost.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<List<FeedPost>> fetchUserPosts(String username) async {
    const int pageSize = 50;
    final List<FeedPost> all = <FeedPost>[];
    int offset = 0;
    while (true) {
      final Map<String, dynamic> data = await _json(
        'GET',
        '/api/v1/feed',
        query: <String, String>{
          'author': username,
          'limit': '$pageSize',
          'offset': '$offset',
        },
      );
      final List<dynamic> page = data['posts'] as List<dynamic>? ?? <dynamic>[];
      all.addAll(
        page.map((dynamic e) => FeedPost.fromJson(e as Map<String, dynamic>)),
      );
      if (page.length < pageSize) break;
      offset += pageSize;
    }
    return all;
  }

  @override
  Future<FeedPost> createPost({
    required String recipeId,
    String? caption,
    List<String> imageKeys = const <String>[],
  }) async {
    final Map<String, dynamic> data = await _json(
      'POST',
      '/api/v1/posts',
      body: <String, dynamic>{
        'recipeId': recipeId,
        if (caption != null && caption.trim().isNotEmpty)
          'caption': caption.trim(),
        'imageKeys': imageKeys,
      },
    );
    return FeedPost.fromJson(data['post'] as Map<String, dynamic>);
  }

  @override
  Future<LikeState> setLike(String postId, {required bool liked}) async {
    final Map<String, dynamic> data = await _json(
      liked ? 'POST' : 'DELETE',
      '/api/v1/posts/$postId/like',
    );
    return LikeState(
      liked: data['liked'] as bool? ?? liked,
      likeCount: data['likeCount'] as int? ?? 0,
    );
  }

  @override
  Future<void> reportPost(String postId, String reason) async {
    await _json(
      'POST',
      '/api/v1/posts/$postId/report',
      body: <String, dynamic>{'reason': reason},
    );
  }

  @override
  Future<void> deletePost(String postId) async {
    await _json('DELETE', '/api/v1/posts/$postId');
  }

  @override
  Future<List<AppUser>> fetchAdminUsers() async {
    final Map<String, dynamic> data = await _json('GET', '/api/v1/admin/users');
    final List<dynamic> users = data['users'] as List<dynamic>? ?? <dynamic>[];
    return users
        .map((dynamic e) => AppUser.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<AppUser> updateUserRole(String id, String role) async {
    final Map<String, dynamic> data = await _json(
      'PATCH',
      '/api/v1/admin/users/$id/role',
      body: <String, dynamic>{'role': role},
    );
    return AppUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  @override
  Future<List<PostReport>> fetchReports({String? status}) async {
    final Map<String, dynamic> data = await _json(
      'GET',
      '/api/v1/admin/reports',
      query: <String, String>{
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final List<dynamic> reports =
        data['reports'] as List<dynamic>? ?? <dynamic>[];
    return reports
        .map((dynamic e) => PostReport.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<PostReport> updateReportStatus(String id, String status) async {
    final Map<String, dynamic> data = await _json(
      'PATCH',
      '/api/v1/admin/reports/$id',
      body: <String, dynamic>{'status': status},
    );
    return PostReport.fromJson(data['report'] as Map<String, dynamic>);
  }

  @override
  Future<PostModeration> keepPost(String postId) =>
      _moderatePost(postId, 'keep');

  @override
  Future<PostModeration> removePostByAdmin(String postId) =>
      _moderatePost(postId, 'remove');

  Future<PostModeration> _moderatePost(String postId, String action) async {
    final Map<String, dynamic> data = await _json(
      'PATCH',
      '/api/v1/admin/posts/$postId',
      body: <String, dynamic>{'action': action},
    );
    return PostModeration(
      post: FeedPost.fromJson(data['post'] as Map<String, dynamic>),
      resolvedCount: data['resolvedCount'] as int? ?? 0,
    );
  }

  @override
  Future<List<Recipe>> fetchRecipes({String? query}) async {
    final Map<String, dynamic> data = await _json(
      'GET',
      '/api/v1/recipes',
      query: <String, String>{
        'limit': '50',
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      },
    );
    final List<dynamic> recipes =
        data['recipes'] as List<dynamic>? ?? <dynamic>[];
    return recipes
        .map((dynamic e) => Recipe.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<Recipe> fetchRecipe(String id) async {
    final Map<String, dynamic> data = await _json('GET', '/api/v1/recipes/$id');
    return Recipe.fromJson(data['recipe'] as Map<String, dynamic>);
  }

  @override
  Future<void> deleteRecipe(String id) async {
    await _json('DELETE', '/api/v1/recipes/$id');
  }

  @override
  Future<RecipeResult> suggestRecipes(
    List<String> items, {
    bool savePantry = true,
  }) async {
    final Map<String, dynamic> data = await _json(
      'POST',
      '/api/v1/recipes/suggest',
      body: <String, dynamic>{'items': items, 'savePantry': savePantry},
      // Web research plus recipe generation can legitimately take a while.
      timeout: const Duration(seconds: 175),
    );
    return RecipeResult.fromSuggestionJson(data);
  }

  @override
  Future<RecipeResult> suggestMoreRecipes(
    List<String> items, {
    required bool missingIngredients,
  }) async {
    final Map<String, dynamic> data = await _json(
      'POST',
      '/api/v1/recipes/suggest/more',
      body: <String, dynamic>{
        'items': items,
        'section': missingIngredients ? 'missing' : 'ready',
      },
      // One recipe still includes a web research pass.
      timeout: const Duration(seconds: 175),
    );
    return RecipeResult.fromSuggestionJson(data);
  }

  @override
  Future<List<FoodItem>> fetchPantry() async {
    final Map<String, dynamic> data = await _json('GET', '/api/v1/me/items');
    final List<dynamic> items = data['items'] as List<dynamic>? ?? <dynamic>[];
    return items
        .map(
          (dynamic e) => FoodItem(
            name: (e as Map<String, dynamic>)['name'] as String,
            confidence: 'high',
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<FridgeState> fetchFridge() async {
    final Map<String, dynamic> data = await _json('GET', '/api/v1/me/fridge');
    return FridgeState.fromJson(data);
  }

  @override
  Future<List<FoodItem>> scanFridge(List<Uint8List> photos) async {
    final http.MultipartRequest request = http.MultipartRequest(
      'POST',
      _uri('/api/v1/fridge/scan'),
    );
    request.headers.addAll(_headers(json: false));
    for (int i = 0; i < photos.length; i++) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'photos',
          photos[i],
          filename: 'fridge_$i.jpg',
        ),
      );
    }
    final Map<String, dynamic> data = await _multipart(
      request,
      timeout: const Duration(seconds: 150),
    );
    final List<dynamic> items = data['items'] as List<dynamic>? ?? <dynamic>[];
    return items
        .map((dynamic e) {
          final Map<String, dynamic> item = e as Map<String, dynamic>;
          return FoodItem(
            name: item['name'] as String,
            confidence: item['confidence'] as String? ?? 'low',
          );
        })
        .toList(growable: false);
  }

  @override
  Future<UploadedImage> uploadImage(
    Uint8List bytes, {
    String filename = 'image.jpg',
  }) async {
    final http.MultipartRequest request = http.MultipartRequest(
      'POST',
      _uri('/api/v1/uploads'),
    );
    request.headers.addAll(_headers(json: false));
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );
    final Map<String, dynamic> data = await _multipart(request);
    return UploadedImage(
      key: data['key'] as String,
      url: data['url'] as String? ?? data['imageUrl'] as String? ?? '',
    );
  }

  Future<Map<String, dynamic>> _json(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final http.Request request = http.Request(method, _uri(path, query));
    request.headers.addAll(_headers());
    if (body != null) request.body = jsonEncode(body);
    final http.StreamedResponse streamed = await _client
        .send(request)
        .timeout(timeout);
    return _decode(streamed);
  }

  Future<Map<String, dynamic>> _multipart(
    http.MultipartRequest request, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final http.StreamedResponse streamed = await _client
        .send(request)
        .timeout(timeout);
    return _decode(streamed);
  }

  Future<Map<String, dynamic>> _decode(http.StreamedResponse streamed) async {
    final String raw = await streamed.stream.bytesToString();
    Map<String, dynamic> data = <String, dynamic>{};
    if (raw.trim().isNotEmpty) {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    }
    if (streamed.statusCode >= 200 && streamed.statusCode < 300) {
      return data;
    }
    final dynamic error = data['error'];
    if (error is Map<String, dynamic>) {
      throw ApiException(
        error['message'] as String? ?? 'The request failed.',
        statusCode: streamed.statusCode,
        code: error['code'] as String?,
      );
    }
    throw ApiException(
      'The request failed (${streamed.statusCode}).',
      statusCode: streamed.statusCode,
    );
  }
}
