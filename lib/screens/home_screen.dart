import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/island_nav_bar.dart';
import '../widgets/primary_button.dart';
import 'fridge_snap_screen.dart';

/// The app's home page.
///
/// The page body is intentionally empty for now. Page content goes in the
/// first [Stack] child; the island nav bar is the last child so it always
/// paints above that content on the z axis.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const List<IslandNavItem> _navItems = <IslandNavItem>[
    IslandNavItem(icon: LucideIcons.house, label: 'Home'),
    IslandNavItem(icon: LucideIcons.refrigerator, label: 'Fridge'),
    IslandNavItem(icon: LucideIcons.book_open, label: 'Recipes'),
    IslandNavItem(icon: LucideIcons.user, label: 'Profile'),
  ];

  int _currentIndex = 0;

  void _openFridgeSnap() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const FridgeSnapScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: <Widget>[
            // Page content. Give it at least [bottomContentInset] of bottom
            // padding so the island doesn't cover it.
            Positioned.fill(
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    24,
                    32,
                    24,
                    bottomContentInset,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Text(
                        'Welcome to Picnic',
                        style: TextStyle(
                          fontSize: 28,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: kInk,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Snap a photo of your fridge and get recipes you can make '
                        'right now.',
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.45,
                          color: kMuted,
                        ),
                      ),
                      const SizedBox(height: 28),
                      PrimaryButton(
                        label: 'Snap your fridge',
                        onTap: _openFridgeSnap,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Floats above the content, last in the stack.
            Positioned(
              left: 24,
              right: 24,
              bottom: 0,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 16),
                child: Center(
                  child: IslandNavBar(
                    items: _navItems,
                    currentIndex: _currentIndex,
                    onSelected: (int index) {
                      setState(() => _currentIndex = index);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom padding page content needs so it can scroll clear of the nav island.
const double bottomContentInset = 112;
