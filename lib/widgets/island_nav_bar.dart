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
/// Prefer [OverlayIslandNavBar] when the bar is shown inside a page: the page
/// route fades as a whole during navigation, and only an overlay child can stay
/// opaque through that fade.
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
    return _IslandNavBarItem(
      item: items[index],
      selected: index == currentIndex,
      onTap: () => onSelected(index),
    );
  }
}

/// One destination, with a springy press-down scale, a ripple, and smooth
/// color transitions for the selection pill and icon.
class _IslandNavBarItem extends StatefulWidget {
  const _IslandNavBarItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final IslandNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_IslandNavBarItem> createState() => _IslandNavBarItemState();
}

class _IslandNavBarItemState extends State<_IslandNavBarItem> {
  static const Duration _colorDuration = Duration(milliseconds: 220);
  static const Duration _pressInDuration = Duration(milliseconds: 90);
  static const Duration _pressOutDuration = Duration(milliseconds: 280);

  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (_pressed == pressed) return;
    setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final Color color = widget.selected ? kAccent : kMuted;

    return Semantics(
      selected: widget.selected,
      button: true,
      label: widget.item.label,
      child: Tooltip(
        message: widget.item.label,
        // A raw pointer listener reacts on the first frame of the touch; the
        // InkWell's own tap-down waits for the gesture arena, which makes the
        // press feel sluggish next to the ripple.
        child: Listener(
          onPointerDown: (_) => _setPressed(true),
          onPointerUp: (_) => _setPressed(false),
          onPointerCancel: (_) => _setPressed(false),
          child: AnimatedScale(
            // Quick, damped press-in; a softer overshoot on release makes the
            // tap feel like it springs back rather than snapping.
            scale: _pressed ? 0.9 : 1.0,
            duration: _pressed ? _pressInDuration : _pressOutDuration,
            curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onTap,
                customBorder: const StadiumBorder(),
                splashColor: kAccent.withValues(alpha: 0.10),
                highlightColor: kAccent.withValues(alpha: 0.05),
                child: AnimatedContainer(
                  duration: _colorDuration,
                  curve: Curves.easeOutCubic,
                  height: 52,
                  decoration: BoxDecoration(
                    color: widget.selected ? kAccentWash : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Center(
                    child: TweenAnimationBuilder<Color?>(
                      tween: ColorTween(begin: color, end: color),
                      duration: _colorDuration,
                      curve: Curves.easeOutCubic,
                      builder: (BuildContext context, Color? value, Widget? _) {
                        return Icon(
                          widget.item.icon,
                          size: 24,
                          color: value ?? color,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hosts an [IslandNavBar] in the ambient [Overlay], outside the enclosing
/// route's fade transition.
///
/// Page transitions fade the whole route, including its [Stack]. Hoisting the
/// bar to the overlay keeps it fully opaque while the page behind it fades out
/// and the next page fades in. The page's [Stack] can list this widget directly;
/// it paints nothing inside the page itself.
class OverlayIslandNavBar extends StatefulWidget {
  const OverlayIslandNavBar({super.key, required this.bar});

  /// The bar to keep floating above the route transitions.
  final IslandNavBar bar;

  @override
  State<OverlayIslandNavBar> createState() => _OverlayIslandNavBarState();
}

class _OverlayIslandNavBarState extends State<OverlayIslandNavBar> {
  final OverlayPortalController _controller = OverlayPortalController();

  @override
  void initState() {
    super.initState();
    _controller.show();
  }

  @override
  Widget build(BuildContext context) {
    // Filling the page's [Stack] keeps the host out of the Stack's sizing
    // while still letting the overlay child float over the screen edges.
    return Positioned.fill(
      child: OverlayPortal(
        controller: _controller,
        overlayChildBuilder: (BuildContext context) {
          return Positioned(
            left: 24,
            right: 24,
            bottom: 0,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 16),
              child: widget.bar,
            ),
          );
        },
      ),
    );
  }
}
