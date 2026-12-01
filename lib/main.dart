import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_scope.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/splash_screen.dart';
import 'services/api_client.dart';
import 'services/auth_controller.dart';
import 'services/picnic_api.dart';
import 'services/session_store.dart';
import 'theme/app_theme.dart';
import 'theme/page_transitions.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The app is light-only, so dark system-bar icons stay legible. The theme's
  // app bars repeat this for as long as a route is on screen.
  SystemChrome.setSystemUIOverlayStyle(kLightSystemUiOverlayStyle);
  runApp(const FridgeApp());
}

class FridgeApp extends StatefulWidget {
  const FridgeApp({super.key, this.api, this.auth});

  /// Test seams. Production passes neither and uses [ApiConfig.baseUrl] plus
  /// [SharedPreferencesSessionStore].
  final PicnicApi? api;
  final AuthController? auth;

  @override
  State<FridgeApp> createState() => _FridgeAppState();
}

class _FridgeAppState extends State<FridgeApp> {
  late final PicnicApi _api;
  late final AuthController _auth;
  late final bool _ownsAuth;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? ApiClient(baseUrl: ApiConfig.baseUrl);
    _ownsAuth = widget.auth == null;
    _auth =
        widget.auth ??
        AuthController(api: _api, store: SharedPreferencesSessionStore());
    unawaited(_auth.initialize());
  }

  @override
  void dispose() {
    if (_ownsAuth) _auth.dispose();
    super.dispose();
  }

  Widget _home() {
    if (!_auth.initialized) return const SplashScreen();
    final user = _auth.user;
    if (user == null) return const LoginScreen();
    if (!user.isDoneOnboarding) {
      return OnboardingScreen(
        firstName: _firstName(user.displayName),
        onFinished: () => unawaited(_auth.completeOnboarding()),
      );
    }
    return const HomeScreen();
  }

  static String? _firstName(String displayName) {
    final String name = displayName.trim();
    if (name.isEmpty) return null;
    return name.split(RegExp(r'\s+')).first;
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      api: _api,
      auth: _auth,
      child: AnimatedBuilder(
        animation: _auth,
        builder: (BuildContext context, _) {
          return MaterialApp(
            title: 'Fridge to Recipes',
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            themeMode: ThemeMode.light,
            // Between two pages every route is transparent. Paint the app's
            // white canvas behind the navigator so that gap never shows the
            // platform backdrop (which can be black).
            builder: (BuildContext context, Widget? child) {
              return ColoredBox(
                key: kPageTransitionBackdropKey,
                color: kBg,
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: _home(),
          );
        },
      ),
    );
  }
}
