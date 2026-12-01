import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:picnic/app_scope.dart';
import 'package:picnic/models/app_user.dart';
import 'package:picnic/models/feed_post.dart';
import 'package:picnic/models/food_item.dart';
import 'package:picnic/models/fridge_state.dart';
import 'package:picnic/models/post_report.dart';
import 'package:picnic/models/recipe.dart';
import 'package:picnic/services/auth_controller.dart';
import 'package:picnic/services/picnic_api.dart';
import 'package:picnic/services/session_store.dart';
import 'package:picnic/theme/app_theme.dart';

const AppUser sampleUser = AppUser(
  id: 'user-1',
  username: 'maya_cooks',
  email: 'maya@picnic.app',
  displayName: 'Maya Alvarez',
  role: 'user',
  isDoneOnboarding: true,
);

const AppUser sampleAdmin = AppUser(
  id: 'admin-1',
  username: 'picnic_admin',
  email: 'admin@picnic.app',
  displayName: 'Picnic Admin',
  role: 'admin',
  isDoneOnboarding: true,
);

PostReport sampleReport({
  String id = 'report-1',
  String status = 'pending',
  String reason = 'Harassment',
  FeedPost? post,
  FeedAuthor reporter = const FeedAuthor(
    id: 'user-2',
    username: 'nina.picnic',
    displayName: 'Nina Reyes',
  ),
  DateTime? createdAt,
}) {
  final DateTime reportedAt =
      createdAt ?? DateTime.now().subtract(const Duration(hours: 3));
  return PostReport(
    id: id,
    postId: post?.id ?? 'post-2',
    reason: reason,
    reporter: reporter,
    status: status,
    createdAt: reportedAt,
    updatedAt: reportedAt,
    post: post,
  );
}

Recipe sampleRecipe1() => const Recipe(
  id: 'recipe-1',
  title: 'Lemon Garlic Chicken',
  imageUrl: '',
  shortDescription: 'Golden pan-seared chicken finished with lemon and garlic.',
  cookTimeMinutes: 25,
  difficulty: 'easy',
  servings: 2,
  calories: 480,
  proteinG: 46,
  fatG: 24,
  ingredientsUsed: <String>['chicken breast', 'garlic', 'lemons'],
  ingredientsMissing: <String>[],
  steps: <String>['Sear the chicken.', 'Make the lemon butter sauce.'],
);

Recipe sampleRecipe2() => const Recipe(
  id: 'recipe-2',
  title: 'Shakshuka',
  imageUrl: '',
  shortDescription: 'Eggs poached in a rich tomato and pepper sauce.',
  cookTimeMinutes: 30,
  difficulty: 'medium',
  servings: 2,
  calories: 420,
  proteinG: 24,
  fatG: 26,
  ingredientsUsed: <String>['eggs', 'tomatoes', 'bell pepper'],
  ingredientsMissing: <String>['feta cheese'],
  steps: <String>['Soften the vegetables.', 'Poach the eggs.'],
);

FeedPost samplePost1() => FeedPost(
  id: 'post-1',
  caption: 'Sunday market haul: peaches, basil, and fist-sized lemons.',
  author: const FeedAuthor(
    id: 'user-1',
    username: 'maya_cooks',
    displayName: 'Maya Alvarez',
  ),
  recipe: const FeedRecipe(
    id: 'recipe-1',
    title: 'Lemon Garlic Chicken',
    imageUrl: '',
    kcal: 480,
    proteinGrams: 46,
    fatGrams: 24,
    difficulty: 'easy',
    serving: 2,
    estimatedTimeMinutes: 25,
  ),
  images: const <FeedImage>[
    FeedImage(id: 'image-1', url: '', sequence: 0),
    FeedImage(id: 'image-2', url: '', sequence: 1),
  ],
  likeCount: 128,
  likedByMe: false,
  isMine: true,
  createdAt: DateTime.now().subtract(const Duration(hours: 2)),
);

FeedPost samplePost2() => FeedPost(
  id: 'post-2',
  caption: 'Fridge clean-out fried rice.',
  author: const FeedAuthor(
    id: 'user-2',
    username: 'nina.picnic',
    displayName: 'Nina Reyes',
  ),
  recipe: const FeedRecipe(
    id: 'recipe-2',
    title: 'Shakshuka',
    imageUrl: '',
    kcal: 420,
    proteinGrams: 24,
    fatGrams: 26,
    difficulty: 'medium',
    serving: 2,
    estimatedTimeMinutes: 30,
  ),
  images: const <FeedImage>[FeedImage(id: 'image-3', url: '', sequence: 0)],
  likeCount: 84,
  likedByMe: true,
  isMine: false,
  createdAt: DateTime.now().subtract(const Duration(hours: 5)),
);

class FakeApi implements PicnicApi {
  FakeApi() {
    posts = <FeedPost>[samplePost1(), samplePost2()];
    recipes = <Recipe>[sampleRecipe1(), sampleRecipe2()];
  }

  @override
  String? token;

  @override
  String get baseUrl => 'http://fake';

  late List<FeedPost> posts;
  late List<Recipe> recipes;
  List<FoodItem> scanItems = <FoodItem>[
    FoodItem(name: 'eggs', confidence: 'high'),
    FoodItem(name: 'tomatoes', confidence: 'low'),
  ];
  List<FoodItem> pantry = <FoodItem>[];
  List<FridgePhoto> fridgePhotos = <FridgePhoto>[];

  Duration scanDelay = const Duration(milliseconds: 200);
  Duration suggestDelay = const Duration(milliseconds: 200);
  ApiException? loginFailure;
  bool loggedOut = false;
  int likeCalls = 0;
  int uploadCalls = 0;
  int createPostCalls = 0;
  final List<String> reports = <String>[];
  List<PostReport> postReports = <PostReport>[];
  List<AppUser> adminUsers = <AppUser>[sampleAdmin, sampleUser];

  AppUser currentUser = sampleUser;

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    if (loginFailure != null) throw loginFailure!;
    return AuthSession(
      token: 'fake-token',
      expiresAt: DateTime.now().add(const Duration(days: 30)),
      user: currentUser,
    );
  }

  @override
  Future<AuthSession> register({
    required String username,
    required String email,
    required String password,
    required String displayName,
  }) async {
    currentUser = AppUser(
      id: 'user-new',
      username: username,
      email: email,
      displayName: displayName,
      role: 'user',
    );
    return AuthSession(
      token: 'fake-token',
      expiresAt: DateTime.now().add(const Duration(days: 30)),
      user: currentUser,
    );
  }

  @override
  Future<AppUser> me() async => currentUser;

  int completeOnboardingCalls = 0;

  @override
  Future<AppUser> completeOnboarding() async {
    completeOnboardingCalls++;
    currentUser = currentUser.copyWith(isDoneOnboarding: true);
    return currentUser;
  }

  @override
  Future<void> logout() async {
    loggedOut = true;
    token = null;
  }

  @override
  Future<AppUser> updateProfile({
    String? displayName,
    String? username,
    String? avatarUrl,
    bool clearAvatar = false,
  }) async {
    currentUser = AppUser(
      id: currentUser.id,
      username: username ?? currentUser.username,
      email: currentUser.email,
      displayName: displayName ?? currentUser.displayName,
      role: currentUser.role,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? currentUser.avatarUrl),
      isDoneOnboarding: currentUser.isDoneOnboarding,
    );
    return currentUser;
  }

  @override
  Future<List<FeedPost>> fetchFeed({int limit = 20}) async => posts;

  @override
  Future<List<FeedPost>> fetchUserPosts(String username) async => posts
      .where((FeedPost post) => post.author.username == username)
      .toList(growable: false);

  @override
  Future<FeedPost> createPost({
    required String recipeId,
    String? caption,
    List<String> imageKeys = const <String>[],
  }) async {
    createPostCalls++;
    final Recipe recipe = recipes.firstWhere((Recipe r) => r.id == recipeId);
    final FeedPost post = FeedPost(
      id: 'post-new',
      caption: caption,
      author: FeedAuthor(
        id: currentUser.id,
        username: currentUser.username,
        displayName: currentUser.displayName,
      ),
      recipe: FeedRecipe(
        id: recipe.id,
        title: recipe.title,
        imageUrl: recipe.imageUrl ?? '',
        kcal: recipe.calories,
        proteinGrams: recipe.proteinG,
        fatGrams: recipe.fatG,
        difficulty: recipe.difficulty,
        serving: recipe.servings,
        estimatedTimeMinutes: recipe.cookTimeMinutes,
      ),
      images: <FeedImage>[
        for (int i = 0; i < imageKeys.length; i++)
          FeedImage(id: 'new-image-$i', url: '', sequence: i),
      ],
      likeCount: 0,
      likedByMe: false,
      isMine: true,
      createdAt: DateTime.now(),
    );
    posts = <FeedPost>[post, ...posts];
    return post;
  }

  @override
  Future<LikeState> setLike(String postId, {required bool liked}) async {
    likeCalls++;
    final int index = posts.indexWhere((FeedPost p) => p.id == postId);
    final FeedPost post = posts[index];
    final FeedPost updated = post.copyWith(
      likedByMe: liked,
      likeCount: post.likeCount + (liked ? 1 : -1),
    );
    posts = <FeedPost>[
      for (final FeedPost p in posts) p.id == postId ? updated : p,
    ];
    return LikeState(liked: updated.likedByMe, likeCount: updated.likeCount);
  }

  @override
  Future<void> reportPost(String postId, String reason) async {
    reports.add(reason);
  }

  @override
  Future<void> deletePost(String postId) async {
    posts = posts.where((FeedPost p) => p.id != postId).toList();
  }

  @override
  Future<List<AppUser>> fetchAdminUsers() async => List<AppUser>.of(adminUsers);

  @override
  Future<AppUser> updateUserRole(String id, String role) async {
    final int index = adminUsers.indexWhere((AppUser user) => user.id == id);
    final AppUser existing = adminUsers[index];
    final AppUser updated = AppUser(
      id: existing.id,
      username: existing.username,
      email: existing.email,
      displayName: existing.displayName,
      role: role,
      avatarUrl: existing.avatarUrl,
      isDoneOnboarding: existing.isDoneOnboarding,
    );
    adminUsers = <AppUser>[
      for (final AppUser user in adminUsers) user.id == id ? updated : user,
    ];
    if (currentUser.id == id) currentUser = updated;
    return updated;
  }

  @override
  Future<List<PostReport>> fetchReports({String? status}) async {
    if (status == null || status.isEmpty) {
      return List<PostReport>.of(postReports);
    }
    return postReports
        .where((PostReport report) => report.status == status)
        .toList(growable: false);
  }

  @override
  Future<PostReport> updateReportStatus(String id, String status) async {
    final int index = postReports.indexWhere((PostReport r) => r.id == id);
    final PostReport updated = postReports[index].copyWith(status: status);
    postReports = <PostReport>[
      for (final PostReport report in postReports)
        report.id == id ? updated : report,
    ];
    return updated;
  }

  FeedPost _postForReports(String postId) {
    final int index = posts.indexWhere((FeedPost p) => p.id == postId);
    if (index != -1) return posts[index];
    final PostReport report = postReports.firstWhere(
      (PostReport r) => r.postId == postId && r.post != null,
    );
    return report.post!;
  }

  int _resolveReports(String postId, FeedPost post) {
    int resolved = 0;
    for (int i = 0; i < postReports.length; i++) {
      final PostReport report = postReports[i];
      if (report.postId != postId) continue;
      if (report.status != 'resolved') resolved++;
      postReports[i] = report.copyWith(status: 'resolved', post: post);
    }
    return resolved;
  }

  @override
  Future<PostModeration> keepPost(String postId) async {
    final FeedPost post = _postForReports(postId);
    final int resolved = _resolveReports(postId, post);
    return PostModeration(post: post, resolvedCount: resolved);
  }

  @override
  Future<PostModeration> removePostByAdmin(String postId) async {
    final FeedPost removed = _postForReports(postId)
        .copyWith(isRemovedByAdmin: true);
    posts = <FeedPost>[
      for (final FeedPost post in posts) post.id == postId ? removed : post,
    ];
    final int resolved = _resolveReports(postId, removed);
    return PostModeration(post: removed, resolvedCount: resolved);
  }

  @override
  Future<List<Recipe>> fetchRecipes({String? query}) async {
    final String q = (query ?? '').toLowerCase();
    if (q.isEmpty) return recipes;
    return recipes
        .where((Recipe r) => r.title.toLowerCase().contains(q))
        .toList();
  }

  @override
  Future<Recipe> fetchRecipe(String id) async =>
      recipes.firstWhere((Recipe r) => r.id == id);

  int deleteRecipeCalls = 0;

  @override
  Future<void> deleteRecipe(String id) async {
    deleteRecipeCalls++;
    recipes = recipes.where((Recipe r) => r.id != id).toList();
  }

  @override
  Future<RecipeResult> suggestRecipes(
    List<String> items, {
    bool savePantry = true,
  }) async {
    await Future<void>.delayed(suggestDelay);
    return RecipeResult(
      canMakeNow: <Recipe>[recipes.first],
      needToBuy: <Recipe>[recipes.last],
      existingRecipes: recipes,
      sources: const <RecipeSource>[
        RecipeSource(
          title: 'Example kitchen',
          url: 'https://example.com/kitchen',
        ),
      ],
      aiGenerated: true,
      webSearchUsed: true,
    );
  }

  int suggestMoreCalls = 0;

  /// Number of upcoming extra-recipe requests that should fail.
  int suggestMoreFailures = 0;
  ApiException suggestMoreFailure = const ApiException(
    'Picnic AI could not write another recipe right now.',
  );

  @override
  Future<RecipeResult> suggestMoreRecipes(
    List<String> items, {
    required bool missingIngredients,
  }) async {
    suggestMoreCalls++;
    await Future<void>.delayed(suggestDelay);
    if (suggestMoreFailures > 0) {
      suggestMoreFailures--;
      throw suggestMoreFailure;
    }
    final Recipe extra = Recipe(
      id: 'extra-$suggestMoreCalls',
      title: missingIngredients ? 'Extra Missing Recipe' : 'Extra Ready Recipe',
      imageUrl: '',
      shortDescription: 'A freshly written extra recipe.',
      cookTimeMinutes: 20,
      difficulty: 'easy',
      servings: 2,
      calories: 350,
      proteinG: 18,
      fatG: 12,
      ingredientsUsed: const <String>['eggs'],
      ingredientsMissing: missingIngredients
          ? const <String>['feta cheese']
          : const <String>[],
      steps: const <String>['Cook it.'],
    );
    return RecipeResult(
      canMakeNow: missingIngredients ? const <Recipe>[] : <Recipe>[extra],
      needToBuy: missingIngredients ? <Recipe>[extra] : const <Recipe>[],
      aiGenerated: true,
    );
  }

  @override
  Future<List<FoodItem>> fetchPantry() async => pantry;

  @override
  Future<FridgeState> fetchFridge() async {
    return FridgeState(
      items: List<FoodItem>.of(pantry),
      photos: List<FridgePhoto>.of(fridgePhotos),
    );
  }

  @override
  Future<List<FoodItem>> scanFridge(List<Uint8List> photos) async {
    await Future<void>.delayed(scanDelay);
    return scanItems;
  }

  @override
  Future<UploadedImage> uploadImage(
    Uint8List bytes, {
    String filename = 'image.jpg',
  }) async {
    uploadCalls++;
    return UploadedImage(
      key: 's3://uploads/$filename',
      url: 'https://example.com/$filename',
    );
  }
}

Future<AuthController> signedInAuth(FakeApi api) async {
  final AuthController auth = AuthController(
    api: api,
    store: InMemorySessionStore('fake-token'),
  );
  await auth.initialize();
  return auth;
}

Widget testApp(Widget home, {FakeApi? api, AuthController? auth}) {
  final FakeApi resolvedApi = api ?? FakeApi();
  return AppScope(
    api: resolvedApi,
    auth:
        auth ??
        AuthController(
          api: resolvedApi,
          store: InMemorySessionStore('fake-token'),
        ),
    child: MaterialApp(theme: buildAppTheme(), home: home),
  );
}
