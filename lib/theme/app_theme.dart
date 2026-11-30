import 'package:flutter/material.dart';

import 'page_transitions.dart';

// Palette sampled from assets/images/mascot.png: the fridge's cream shell,
// periwinkle-blue trim, navy outline, bright blue camera and blush cheeks.
// Screens sit on pastel photo backgrounds; the tint lives in the surfaces.

/// Surface white for cards, sheets and controls that float over the
/// app-wide background artwork (see `widgets/app_background.dart`).
const Color kBg = Color(0xFFFFFFFF);

/// Soft white used behind loading states so their content sits on a calmer
/// surface than the rest of the app's pure-white chrome.
const Color kLoadingBg = Color(0xFFF6F6F6);

/// Primary text: the mascot's deep navy outline, softened for long reading.
const Color kInk = Color(0xFF2A3550);

/// Primary action / interactive blue (readable white-on-blue and text-on-white).
const Color kAccent = Color(0xFF3F6FB4);

/// Darker mascot outline blue for small text and icons on tinted surfaces.
const Color kAccentDeep = Color(0xFF385291);

/// Pale periwinkle from the mascot's body band.
const Color kAccentLight = Color(0xFFA9C7EF);

/// Bright blue from the camera lens / sticky notes.
const Color kAccentSky = Color(0xFF76B2EF);

/// Soft blue wash for selected pills and tinted chips.
const Color kAccentWash = Color(0xFFEAF2FD);

/// Warm yellow used for little hand-drawn accents (sparkles, highlights).
const Color kSun = Color(0xFFFFC94A);
const Color kSunSoft = Color(0xFFFFE08A);

/// Hairline borders tuned slightly blue so they sit with the accent.
const Color kLine = Color(0xFFE3EBF6);

/// Secondary text.
const Color kMuted = Color(0xFF5E6C85);

/// Warm cream from the mascot's shell, used for soft secondary surfaces.
const Color kCream = Color(0xFFFDF5ED);
const Color kCreamLine = Color(0xFFF2E6DA);

/// Blush from the mascot's cheeks.
const Color kBlush = Color(0xFFFCB2A8);
const Color kBlushWash = Color(0xFFFDEAE6);

/// Blush-derived alert color with enough contrast for text.
const Color kAlert = Color(0xFFA95048);
const Color kAlertBg = Color(0xFFFDEAE6);

/// Image placeholder surface.
const Color kPh = Color(0xFFF7F1E8);

/// Nutrition chip trio: blush (kcal), blue (protein), cream (fat).
const Color kFatFg = kInk;
const Color kFatBg = kCream;
const Color kProteinBg = kAccentWash;

const double kRadius = 16;
const double kRadiusLg = 20;

ThemeData buildAppTheme() {
  final ColorScheme scheme =
      ColorScheme.fromSeed(
        seedColor: kAccent,
        brightness: Brightness.light,
        surface: kBg,
      ).copyWith(
        primary: kAccent,
        onPrimary: Colors.white,
        primaryContainer: kAccentWash,
        onPrimaryContainer: kAccentDeep,
        secondary: kBlush,
        onSecondary: kInk,
        secondaryContainer: kBlushWash,
        onSecondaryContainer: kAlert,
        tertiary: kCream,
        onTertiary: kInk,
        surface: kBg,
        onSurface: kInk,
        surfaceContainerHighest: kCream,
        outline: kLine,
        outlineVariant: kLine,
        error: kAlert,
        onError: Colors.white,
      );

  final TextTheme textTheme = ThemeData.light().textTheme
      .apply(fontFamily: 'Nunito', bodyColor: kInk, displayColor: kInk)
      .copyWith(
        bodyLarge: const TextStyle(fontFamily: 'Nunito', color: kInk),
        bodyMedium: const TextStyle(fontFamily: 'Nunito', color: kInk),
        bodySmall: const TextStyle(fontFamily: 'Nunito', color: kMuted),
        labelLarge: const TextStyle(
          fontFamily: 'Nunito',
          fontWeight: FontWeight.w700,
          color: kInk,
        ),
      );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Nunito',
    colorScheme: scheme,
    scaffoldBackgroundColor: kBg,
    canvasColor: kBg,
    textTheme: textTheme,
    iconTheme: const IconThemeData(color: kInk),
    // Every page fades out to the blank canvas, then the next one fades in,
    // regardless of the platform's default slide/zoom transition.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: FadeThroughPageTransitionsBuilder(),
        TargetPlatform.fuchsia: FadeThroughPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeThroughPageTransitionsBuilder(),
        TargetPlatform.linux: FadeThroughPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeThroughPageTransitionsBuilder(),
        TargetPlatform.windows: FadeThroughPageTransitionsBuilder(),
      },
    ),
    dividerTheme: const DividerThemeData(color: kLine, thickness: 1, space: 1),
    appBarTheme: const AppBarTheme(
      backgroundColor: kBg,
      foregroundColor: kInk,
      surfaceTintColor: kBg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: kAccentDeep),
      actionsIconTheme: IconThemeData(color: kAccentDeep),
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: kInk,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: kInk,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
      actionTextColor: kAccentLight,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: kBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: kInk,
      ),
      contentTextStyle: const TextStyle(
        fontSize: 14,
        height: 1.45,
        color: kMuted,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: kCream,
      hintStyle: TextStyle(color: kMuted.withValues(alpha: 0.7)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kLine),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kCreamLine),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kAccent, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kAlert),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kAlert, width: 1.6),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: kAccent),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: kAccent,
      selectionColor: kAccentLight.withValues(alpha: 0.5),
      selectionHandleColor: kAccent,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: kAccent,
        textStyle: const TextStyle(
          fontFamily: 'Nunito',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: kMuted),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: kAccent,
      foregroundColor: Colors.white,
    ),
  );
}
