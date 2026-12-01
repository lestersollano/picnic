import 'package:flutter/widgets.dart';

import 'services/auth_controller.dart';
import 'services/picnic_api.dart';

class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.api,
    required this.auth,
    required super.child,
  });

  final PicnicApi api;
  final AuthController auth;

  static AppScope of(BuildContext context) {
    final AppScope? scope = maybeOf(context);
    assert(scope != null, 'AppScope is missing above this widget.');
    return scope!;
  }

  static AppScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppScope>();
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) {
    return api != oldWidget.api || auth != oldWidget.auth;
  }
}
