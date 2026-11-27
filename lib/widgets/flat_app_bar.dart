import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../theme/app_theme.dart';

/// A flat, white app bar. Kept as a helper so every pushed screen opts into
/// the same treatment as [AppBarTheme] in `app_theme.dart`.
PreferredSizeWidget flatAppBar() => AppBar(
  backgroundColor: kBg,
  foregroundColor: kInk,
  elevation: 0,
  scrolledUnderElevation: 0,
  surfaceTintColor: kBg,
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
