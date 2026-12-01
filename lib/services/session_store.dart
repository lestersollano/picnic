import 'package:shared_preferences/shared_preferences.dart';

/// Small persistence boundary so auth tests can use memory instead of disk.
abstract class SessionStore {
  Future<String?> readToken();
  Future<void> writeToken(String? token);
}

class SharedPreferencesSessionStore implements SessionStore {
  static const String _key = 'picnic.session_token';

  @override
  Future<String?> readToken() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key);
  }

  @override
  Future<void> writeToken(String? token) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (token == null || token.isEmpty) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, token);
    }
  }
}

class InMemorySessionStore implements SessionStore {
  InMemorySessionStore([this._token]);

  String? _token;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> writeToken(String? token) async => _token = token;
}
