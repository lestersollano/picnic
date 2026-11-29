import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../theme/app_theme.dart';

/// A flat, see-through app bar. Kept as a helper so every pushed screen opts
/// into the same treatment, letting the AppBackground artwork run behind it.
PreferredSizeWidget flatAppBar() => AppBar(
  backgroundColor: Colors.transparent,
  foregroundColor: kInk,
  elevation: 0,
  scrolledUnderElevation: 0,
  surfaceTintColor: Colors.transparent,
  leading: Builder(
    builder: (BuildContext context) {
      if (!Navigator.of(context).canPop()) return const SizedBox.shrink();
      return IconButton(
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        icon: const Icon(LucideIcons.arrow_left),
        onPressed: () => Navigator.of(context).maybePop(),
      );
    },
  ),
);
