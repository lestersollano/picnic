class AppUser {
  const AppUser({
    required this.id,
    required this.username,
    required this.email,
    required this.displayName,
    required this.role,
    this.avatarUrl,
    this.isDoneOnboarding = false,
  });

  final String id;
  final String username;
  final String email;
  final String displayName;
  final String role;
  final String? avatarUrl;

  /// Whether this account has already seen the in-app welcome tour.
  final bool isDoneOnboarding;

  String get handle => '@$username';

  AppUser copyWith({
    String? id,
    String? username,
    String? email,
    String? displayName,
    String? role,
    String? avatarUrl,
    bool? isDoneOnboarding,
  }) {
    return AppUser(
      id: id ?? this.id,
      username: username ?? this.username,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isDoneOnboarding: isDoneOnboarding ?? this.isDoneOnboarding,
    );
  }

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

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String,
      username: json['username'] as String,
      email: json['email'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      role: json['role'] as String? ?? 'user',
      avatarUrl: json['avatarUrl'] as String?,
      isDoneOnboarding: json['isDoneOnboarding'] as bool? ?? false,
    );
  }
}

class AuthSession {
  const AuthSession({
    required this.token,
    required this.expiresAt,
    required this.user,
  });

  final String token;
  final DateTime expiresAt;
  final AppUser user;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      token: json['token'] as String,
      expiresAt: DateTime.parse(json['expiresAt'] as String),
      user: AppUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}
