import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import 'picnic_api.dart';
import 'session_store.dart';

class AuthController extends ChangeNotifier {
  AuthController({required this.api, required this.store});

  final PicnicApi api;
  final SessionStore store;

  AppUser? _user;
  bool _initialized = false;
  bool _busy = false;

  AppUser? get user => _user;
  bool get initialized => _initialized;
  bool get busy => _busy;
  bool get isSignedIn => _user != null;

  Future<void> initialize() async {
    final String? token = await store.readToken();
    if (token != null && token.isNotEmpty) {
      api.token = token;
      try {
        _user = await api.me();
      } catch (_) {
        api.token = null;
        await store.writeToken(null);
      }
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> login(String identifier, String password) async {
    _setBusy(true);
    try {
      final AuthSession session = await api.login(
        identifier: identifier,
        password: password,
      );
      await _applySession(session);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> register({
    required String username,
    required String email,
    required String password,
    required String displayName,
  }) async {
    _setBusy(true);
    try {
      final AuthSession session = await api.register(
        username: username,
        email: email,
        password: password,
        displayName: displayName,
      );
      await _applySession(session);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> updateProfile({
    String? displayName,
    String? username,
    String? avatarUrl,
    bool clearAvatar = false,
  }) async {
    final AppUser updated = await api.updateProfile(
      displayName: displayName,
      username: username,
      avatarUrl: avatarUrl,
      clearAvatar: clearAvatar,
    );
    _user = updated;
    notifyListeners();
  }

  /// Marks the welcome tour as seen. The UI moves on immediately; a failed
  /// write is retried silently the next time the account opens the app.
  Future<void> completeOnboarding() async {
    final AppUser? user = _user;
    if (user == null || user.isDoneOnboarding) return;
    _user = user.copyWith(isDoneOnboarding: true);
    notifyListeners();
    try {
      final AppUser updated = await api.completeOnboarding();
      _user = updated;
      notifyListeners();
    } catch (_) {
      // Keep the local flag so a network blip never traps someone in the tour.
    }
  }

  Future<void> logout() async {
    await api.logout();
    api.token = null;
    _user = null;
    await store.writeToken(null);
    notifyListeners();
  }

  Future<void> _applySession(AuthSession session) async {
    api.token = session.token;
    _user = session.user;
    await store.writeToken(session.token);
    notifyListeners();
  }

  void _setBusy(bool value) {
    if (_busy == value) return;
    _busy = value;
    notifyListeners();
  }
}
