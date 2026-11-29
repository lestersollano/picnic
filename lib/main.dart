import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/home_screen.dart';
import 'theme/app_theme.dart';
import 'theme/page_transitions.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The pastel backgrounds are light, so dark system-bar icons stay legible.
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: kBg,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const FridgeApp());
}

class FridgeApp extends StatelessWidget {
  const FridgeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fridge to Recipes',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      themeMode: ThemeMode.light,
      // Between two pages every route is transparent. Paint the app's white
      // canvas behind the navigator so that gap never shows the platform
      // backdrop (which can be black) and always reads as an empty white screen.
      builder: (BuildContext context, Widget? child) {
        return ColoredBox(
          key: kPageTransitionBackdropKey,
          color: kBg,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const HomeScreen(),
    );
  }
}
