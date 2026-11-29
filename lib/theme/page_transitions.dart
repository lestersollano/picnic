import 'package:flutter/material.dart';

/// Total length of the fade-out → empty → fade-in sequence.
const Duration kPageTransitionDuration = Duration(milliseconds: 500);

/// Easing applied to each fade segment.
///
/// `easeInOutSine` has no hard acceleration anywhere: it eases in from rest,
/// moves at a gentle, even pace and settles back to rest. That reads softer
/// than a cubic curve, which speeds up much more sharply in the middle.
const Curve kPageTransitionCurve = Curves.easeInOutSine;

/// Key for the canvas painted behind every route.
///
/// Both pages are fully transparent during the middle of a transition, so this
/// canvas is what the user sees as the empty screen.
const Key kPageTransitionBackdropKey = Key('page-transition-backdrop');

/// Fades the old page out, holds a blank frame, then fades the new page in.
///
/// Unlike a cross-fade, the pages never overlap: the first 40% of the sequence
/// (200 ms) fades the old page away, the last 40% (200 ms) fades the new page
/// in, and the 20% in between (100 ms) is the empty screen. Reversing the setup
/// (a pop) plays the same sequence in the opposite direction.
class FadeThroughPageTransitionsBuilder extends PageTransitionsBuilder {
  const FadeThroughPageTransitionsBuilder({
    this.curve = kPageTransitionCurve,
    this.duration = kPageTransitionDuration,
  });

  /// The easing used for both the fade-out and the fade-in segment.
  final Curve curve;

  /// The duration used for both push and pop transitions.
  final Duration duration;

  /// Where the old page has fully faded out.
  static const double _fadeOutEnd = 0.4;

  /// Where the new page starts fading in.
  static const double _fadeInStart = 0.6;

  @override
  Duration get transitionDuration => duration;

  @override
  Duration get reverseTransitionDuration => duration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Incoming page: stays empty until the old page is gone, then fades in.
    final Animation<double> fadeIn = animation.drive(
      CurveTween(curve: Interval(_fadeInStart, 1.0, curve: curve)),
    );

    // Outgoing page: fades out first, then stays empty until the pop finishes.
    final Animation<double> fadeOut = secondaryAnimation.drive(
      Tween<double>(
        begin: 1,
        end: 0,
      ).chain(CurveTween(curve: Interval(0.0, _fadeOutEnd, curve: curve))),
    );

    return FadeTransition(
      opacity: fadeIn,
      child: FadeTransition(opacity: fadeOut, child: child),
    );
  }
}
