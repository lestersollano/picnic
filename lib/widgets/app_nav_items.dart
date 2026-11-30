import 'package:flutter_lucide/flutter_lucide.dart';

import 'island_nav_bar.dart';

/// The app's island nav destinations, in order.
///
/// Shared by every screen that shows the nav bar so labels and icons can't
/// drift apart as more destinations are wired up.
const List<IslandNavItem> kAppNavItems = <IslandNavItem>[
  IslandNavItem(icon: LucideIcons.house, label: 'Home'),
  IslandNavItem(icon: LucideIcons.refrigerator, label: 'Fridge'),
  IslandNavItem(icon: LucideIcons.book_open, label: 'Recipes'),
  IslandNavItem(icon: LucideIcons.user, label: 'Profile'),
];
