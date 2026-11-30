import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Bottom padding page content needs so it can scroll clear of the nav island.
const double bottomContentInset = 112;

/// One destination in an [IslandNavBar].
class IslandNavItem {
  const IslandNavItem({required this.icon, required this.label});

  /// Lucide icon; selection is shown with color and a tinted pill.
  final IconData icon;

  /// Accessible/tooltip name for the item.
  final String label;
}

/// A floating, pill-shaped bottom navigation bar.
///
/// Place it last in a [Stack] so it paints above the page content, and leave
/// bottom clearance in that content so nothing hides underneath the island.
class IslandNavBar extends StatelessWidget {
  const IslandNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
  });

  final List<IslandNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  static const Duration _animationDuration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: kBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: kLine),
        boxShadow: <BoxShadow>[
          // Soft, wide blue-tinted shadow that lifts the island off the page.
          BoxShadow(
            color: kAccentDeep.withValues(alpha: 0.12),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
          // Tight shadow for contact with the surface.
          BoxShadow(
            color: kAccentDeep.withValues(alpha: 0.06),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < items.length; i++) Expanded(child: _buildItem(i)),
        ],
      ),
    );
  }

  Widget _buildItem(int index) {
    final IslandNavItem item = items[index];
    final bool selected = index == currentIndex;
    final Color color = selected ? kAccent : kMuted;

    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: Tooltip(
        message: item.label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => onSelected(index),
            customBorder: const StadiumBorder(),
            child: AnimatedContainer(
              duration: _animationDuration,
              curve: Curves.easeOutCubic,
              height: 52,
              decoration: BoxDecoration(
                color: selected ? kAccentWash : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Icon(item.icon, size: 24, color: color),
            ),
          ),
        ),
      ),
    );
  }
}
