import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Bundled artwork used as the app's brand mark.
const String kAppLogoAsset = 'assets/images/full_size.png';

/// The Picnic fridge mascot and wordmark.
///
/// The artwork appears wherever the app introduces itself: the splash screen,
/// the login screen and the community feed header. Pass [axis] to stack the
/// wordmark under the mark instead of beside it.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.size = 32,
    this.wordmarkSize,
    this.axis = Axis.horizontal,
  });

  /// Height and width of the square mark, in logical pixels.
  final double size;

  /// Font size of the "Picnic" wordmark. Defaults to a size proportional to
  /// [size].
  final double? wordmarkSize;

  final Axis axis;

  @override
  Widget build(BuildContext context) {
    final double textSize = wordmarkSize ?? size * 0.9;
    // Decode the 1024px source at the size it is actually painted.
    final double devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final Image mark = Image.asset(
      kAppLogoAsset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      cacheWidth: (size * devicePixelRatio).round(),
      filterQuality: FilterQuality.high,
      semanticLabel: 'Picnic logo',
    );
    final Widget wordmark = Text(
      'Picnic',
      style: TextStyle(
        fontSize: textSize,
        height: 1.1,
        fontWeight: FontWeight.w800,
        letterSpacing: textSize * -0.03,
        color: kInk,
      ),
    );
    final double gap = size * 0.12;

    return axis == Axis.vertical
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              mark,
              SizedBox(height: gap),
              wordmark,
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              mark,
              SizedBox(width: gap),
              wordmark,
            ],
          );
  }
}
