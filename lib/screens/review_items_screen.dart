import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../models/food_item.dart';
import '../theme/app_theme.dart';
import '../utils/food_emoji.dart';
import '../widgets/app_background.dart';
import '../widgets/app_nav_items.dart';
import '../widgets/dashed_rounded_border_painter.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/island_nav_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/screen_title.dart';
import 'account_screen.dart';
import 'loading/recipes_loading_screen.dart';
import 'recipe_library_screen.dart';

class ReviewItemsScreen extends StatefulWidget {
  const ReviewItemsScreen({super.key, required this.items});
  final List<FoodItem> items;
  @override
  State<ReviewItemsScreen> createState() => _ReviewItemsScreenState();
}

/// A name's starting point for one edit, so cancelling or submitting an
/// invalid name can put the card back exactly the way it was.
class _EditSession {
  _EditSession({required this.original, required this.undoBefore});
  final String original;
  final String? undoBefore;
}

/// Width of the fixed emoji column inside each card (including its horizontal
/// padding), plus the gap between the emoji and the editable name. The emoji is
/// not part of the text field.
const double _kEmojiWidth = 30;
const EdgeInsets _kEmojiPadding = EdgeInsets.symmetric(horizontal: 4);
const double _kEmojiGap = 6;

/// Inner horizontal padding of the card. Applied on both sides, the emoji's
/// leading space (card padding + emoji padding) matches the text's trailing
/// space (name field slack + card padding).
const double _kCardHorizontalPadding = 8;

/// Width of the compact icon buttons (save, cancel, undo), used to keep the
/// swipe surface clear of them.
const double _kMiniActionWidth = 30;

/// The name field's text style is shared with the measuring pass below so the
/// card can be sized to the exact text width instead of the field's hint.
const TextStyle _kNameStyle = TextStyle(
  fontFamily: 'Nunito',
  fontSize: 14,
  fontWeight: FontWeight.w400,
  letterSpacing: 0,
);
const String _kNameHint = 'Item name';

/// A little room after the last glyph for the caret and rounding.
const double _kNameFieldSlack = 4;

/// Gap between cards in the wrapping grid.
const double _kCardGap = 10;

/// A card must travel at least this fraction of its width, or be flung fast
/// enough, before the swipe toggles it.
const double _kSwipeTrigger = 0.3;

/// The card slides at most this fraction of its width, revealing the hint
/// underneath without letting the card leave its own bounds.
const double _kSwipeMax = 0.5;

class _ReviewItemsScreenState extends State<ReviewItemsScreen> {
  static const int _fridgeTab = 1;

  static final RegExp _letterPattern = RegExp(r'\p{L}', unicode: true);

  late final List<FoodItem> _items;

  /// Controllers, focus nodes, sessions and undo names are kept parallel to
  /// [_items] so every card can be edited in place. Items are never removed
  /// from the list (only flagged as deleted), keeping these lists aligned.
  final List<TextEditingController> _controllers = <TextEditingController>[];
  final List<FocusNode> _focusNodes = <FocusNode>[];
  final List<_EditSession?> _sessions = <_EditSession?>[];
  final List<String?> _undoNames = <String?>[];
  final ScrollController _scroll = ScrollController();
  bool _disposed = false;

  void _onNavSelected(int index) {
    if (index == _fridgeTab) return;
    final NavigatorState navigator = Navigator.of(context);
    navigator.popUntil((Route<dynamic> route) => route.isFirst);
    if (index == 0) return;
    if (index == 2) {
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const RecipeLibraryScreen()),
      );
      return;
    }
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const AccountScreen()),
    );
  }

  @override
  void initState() {
    super.initState();
    _items = widget.items.map((e) => e.copy()).toList();
    for (final FoodItem item in _items) {
      _controllers.add(TextEditingController(text: item.name));
      _focusNodes.add(FocusNode());
      _sessions.add(null);
      _undoNames.add(null);
    }
    for (int i = 0; i < _focusNodes.length; i++) {
      _wireFocus(i);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final TextEditingController controller in _controllers) {
      controller.dispose();
    }
    for (final FocusNode node in _focusNodes) {
      node.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  int get _activeCount =>
      _items.where((e) => !e.isDeleted && e.name.trim().isNotEmpty).length;

  bool _isEditing(int index) =>
      !_items[index].isDeleted && _focusNodes[index].hasFocus;

  void _wireFocus(int index) {
    _focusNodes[index].addListener(() {
      if (_disposed || !mounted) return;
      if (_focusNodes[index].hasFocus) {
        _sessions[index] ??= _EditSession(
          original: _items[index].name,
          undoBefore: _undoNames[index],
        );
        setState(() {});
      } else if (_sessions[index] != null) {
        // Tapping another card or leaving the field keeps the change, just
        // like pressing the check button.
        _commitEdit(index);
      }
    });
  }

  void _addItem() {
    final int index = _items.length;
    setState(() {
      _items.add(FoodItem(name: ''));
      _controllers.add(TextEditingController());
      _focusNodes.add(FocusNode());
      _sessions.add(null);
      _undoNames.add(null);
    });
    _wireFocus(index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
      _focusNodes[index].requestFocus();
    });
  }

  /// Marks the card deselected, or brings it back if it already was. The item
  /// itself stays in the list so its name (and undo history) survives the
  /// round trip.
  void _toggleSelected(int index) {
    final int editing = _sessions.indexWhere((e) => e != null);
    if (editing != -1) _commitEdit(editing);
    setState(() => _items[index].isDeleted = !_items[index].isDeleted);
  }

  void _commitEdit(int index) {
    final _EditSession? session = _sessions[index];
    if (session == null) return;
    final FoodItem item = _items[index];
    final TextEditingController controller = _controllers[index];
    final String text = controller.text.trim();

    setState(() {
      _sessions[index] = null;
      if (!_letterPattern.hasMatch(text)) {
        // No letters: fall back to the name the card had before editing.
        controller.text = session.original;
        item.name = session.original;
        return;
      }
      controller.text = text;
      if (text == session.original) return;
      item.name = text;
      _undoNames[index] = session.original.trim().isEmpty
          ? session.undoBefore
          : session.original;
    });
    _focusNodes[index].unfocus();
  }

  void _cancelEdit(int index) {
    final _EditSession? session = _sessions[index];
    setState(() {
      _sessions[index] = null;
      if (session == null) return;
      _controllers[index].text = session.original;
      _items[index].name = session.original;
      _undoNames[index] = session.undoBefore;
    });
    _focusNodes[index].unfocus();
  }

  void _undoEdit(int index) {
    final String? previous = _undoNames[index];
    if (previous == null) return;
    setState(() {
      _undoNames[index] = null;
      _items[index].name = previous;
      _controllers[index].text = previous;
    });
  }

  void _submitName(int index) {
    _commitEdit(index);
    for (int i = index + 1; i < _items.length; i++) {
      if (!_items[i].isDeleted) {
        _focusNodes[i].requestFocus();
        return;
      }
    }
    _focusNodes[index].unfocus();
  }

  void _findRecipes() {
    final int editing = _sessions.indexWhere((e) => e != null);
    if (editing != -1) _commitEdit(editing);
    final List<FoodItem> items = _items
        .where((e) => !e.isDeleted && e.name.trim().isNotEmpty)
        .map((e) => e.copy()..name = e.name.trim())
        .toList();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipesLoadingScreen(items: items),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: flatAppBar(),
        body: Stack(
          children: <Widget>[
            Positioned.fill(
              child: SafeArea(
                child: Column(
                  children: <Widget>[
                    ScreenTitle(
                      title: 'Review your items',
                      sub:
                          '$_activeCount of ${_items.length} selected. Tap a name to edit it, or swipe a card from left to right to deselect or reselect it.',
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(
                          20,
                          20,
                          20,
                          bottomContentInset,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            // Wrap is Flutter's flex-wrap. Each card is as wide
                            // as its content, and every run is centered in the
                            // available width.
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: _kCardGap,
                              runSpacing: _kCardGap,
                              children: <Widget>[
                                for (int i = 0; i < _items.length; i++) _row(i),
                                _addItemTile(),
                              ],
                            ),
                            const SizedBox(height: 20),
                            // The primary action sits in the scroll content,
                            // just below the cards, rather than pinned to the
                            // bottom.
                            PrimaryButton(
                              label: 'Find recipes',
                              onTap: _activeCount == 0 ? null : _findRecipes,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            OverlayIslandNavBar(
              bar: IslandNavBar(
                items: kAppNavItems,
                currentIndex: _fridgeTab,
                onSelected: _onNavSelected,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A fixed, non-editable emoji column inside the card. The name field stays
  /// separate so editing the text never changes or removes the emoji.
  Widget _emojiSlot(int index) {
    final item = _items[index];
    return SizedBox(
      width: _kEmojiWidth,
      child: Padding(
        padding: _kEmojiPadding,
        child: Center(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: item.isDeleted ? 0.35 : 1,
            child: ExcludeSemantics(
              child: Text(
                foodEmojiFor(item.name),
                style: const TextStyle(fontSize: 20, height: 1),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(int index) {
    final FoodItem item = _items[index];
    return _itemCard(
      index,
      deleted: item.isDeleted,
      editing: _isEditing(index),
    );
  }

  Widget _itemCard(int index, {required bool deleted, required bool editing}) {
    final bool showUndo = !deleted && !editing && _undoNames[index] != null;
    // Size the name field from the glyphs themselves. Using the field's own
    // intrinsic width would let the "Item name" hint stretch short names,
    // making the card's side padding inconsistent.
    final TextPainter name = TextPainter(
      text: TextSpan(
        text: _controllers[index].text.isEmpty
            ? _kNameHint
            : _controllers[index].text,
        style: _kNameStyle,
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
    )..layout();
    final double nameWidth = name.width + _kNameFieldSlack;

    return _SwipeToToggle(
      // A card that is being edited needs every pointer event for its text
      // field, so swiping is off until the edit is committed or cancelled.
      enabled: !editing,
      onTap: deleted ? null : () => _focusNodes[index].requestFocus(),
      onToggle: () => _toggleSelected(index),
      hintIcon: deleted ? LucideIcons.circle_check : LucideIcons.circle_minus,
      hintColor: deleted ? kAccent : kAlert,
      hintBackground: deleted ? kAccentWash : kBlushWash,
      // Keep the undo action clickable instead of burying it under the swipe
      // surface.
      overlayInset: showUndo
          ? const EdgeInsets.only(
              right: _kCardHorizontalPadding + _kMiniActionWidth,
            )
          : EdgeInsets.zero,
      child: Material(
        color: deleted ? kCream : kBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRadius),
          side: BorderSide(color: editing ? kAccentLight : kLine),
        ),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: _kCardHorizontalPadding,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _emojiSlot(index),
                const SizedBox(width: _kEmojiGap),
                Flexible(
                  child: SizedBox(
                    width: nameWidth,
                    child: TextField(
                      controller: _controllers[index],
                      focusNode: _focusNodes[index],
                      enabled: !deleted,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: index == _items.length - 1
                          ? TextInputAction.done
                          : TextInputAction.next,
                      style: _kNameStyle.copyWith(
                        color: deleted ? kMuted : kInk,
                        decoration: deleted ? TextDecoration.lineThrough : null,
                      ),
                      decoration: InputDecoration(
                        hintText: _kNameHint,
                        hintStyle: _kNameStyle.copyWith(
                          color: kMuted.withValues(alpha: 0.7),
                        ),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                      ),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _submitName(index),
                    ),
                  ),
                ),
                // Save and cancel share the name's row so an editing card
                // stays a single line.
                if (editing) ...<Widget>[
                  const SizedBox(width: 2),
                  _miniIconButton(
                    tooltip: 'Cancel',
                    icon: LucideIcons.x,
                    onPressed: () => _cancelEdit(index),
                  ),
                  const SizedBox(width: 2),
                  _miniIconButton(
                    tooltip: 'Save',
                    icon: LucideIcons.check,
                    color: kAccent,
                    onPressed: () => _commitEdit(index),
                  ),
                ] else if (showUndo)
                  _miniIconButton(
                    tooltip: 'Undo edit',
                    icon: LucideIcons.undo_2,
                    onPressed: () => _undoEdit(index),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Small, tap-friendly icon button used inside the compact grid cards.
  Widget _miniIconButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
    Color color = kMuted,
  }) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: 18),
      color: color,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(
        width: _kMiniActionWidth,
        height: _kMiniActionWidth,
      ),
      onPressed: onPressed,
    );
  }

  Widget _addItemTile() {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(kRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(kRadius),
        onTap: _addItem,
        child: CustomPaint(
          painter: DashedRoundedBorderPainter(),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              height: 52,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(LucideIcons.plus, size: 20, color: kAccent),
                  SizedBox(width: 6),
                  Text(
                    'Add item',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: kAccent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A card that follows a left-to-right drag and toggles when the drag passes a
/// threshold. The card always springs back into place; it is never dismissed,
/// so the same gesture brings a deselected card back.
class _SwipeToToggle extends StatefulWidget {
  const _SwipeToToggle({
    required this.child,
    required this.hintIcon,
    required this.hintColor,
    required this.hintBackground,
    required this.onToggle,
    this.onTap,
    this.enabled = true,
    this.overlayInset = EdgeInsets.zero,
  });

  final Widget child;

  /// Icon and colors revealed under the card while it is swiped.
  final IconData hintIcon;
  final Color hintColor;
  final Color hintBackground;

  /// Called once per swipe that crosses the trigger, in either direction of
  /// state (selected to deselected and back).
  final VoidCallback onToggle;

  final VoidCallback? onTap;

  /// When false, the card passes pointer events straight through to its text
  /// field instead of being swipeable.
  final bool enabled;

  /// Space at the card's edge that keeps small actions clickable above the
  /// swipe surface.
  final EdgeInsets overlayInset;

  @override
  State<_SwipeToToggle> createState() => _SwipeToToggleState();
}

class _SwipeToToggleState extends State<_SwipeToToggle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _settle;
  Animation<double>? _returning;
  double _offset = 0;

  @override
  void initState() {
    super.initState();
    _settle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    )..addListener(_followSettle);
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  void _followSettle() {
    final Animation<double>? returning = _returning;
    if (!mounted || returning == null) return;
    setState(() => _offset = returning.value);
  }

  double get _cardWidth => context.size?.width ?? 0;

  void _onDragStart(DragStartDetails details) {
    _settle.stop();
    _returning = null;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final double width = _cardWidth;
    if (width == 0) return;
    setState(() {
      // Only rightward travel counts: the user swipes the card towards the
      // side the hint appears on.
      _offset = (_offset + details.delta.dx).clamp(0.0, width * _kSwipeMax);
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final double width = _cardWidth;
    final bool flicked = (details.primaryVelocity ?? 0) > 700;
    final bool draggedFar = _offset >= width * _kSwipeTrigger;
    if (flicked || draggedFar) {
      HapticFeedback.selectionClick();
      widget.onToggle();
    }
    _returning = Tween<double>(
      begin: _offset,
      end: 0,
    ).animate(CurvedAnimation(parent: _settle, curve: Curves.easeOutCubic));
    _settle
      ..reset()
      ..forward();
  }

  @override
  Widget build(BuildContext context) {
    // Keep the sliding card inside its own bounds so it cannot overlap the
    // neighbouring card.
    return ClipRect(
      child: Stack(
        children: <Widget>[
          // Sits under the card and is only revealed by the swipe.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: widget.hintBackground,
                borderRadius: BorderRadius.circular(kRadius),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Icon(
                    widget.hintIcon,
                    size: 18,
                    color: widget.hintColor,
                  ),
                ),
              ),
            ),
          ),
          Transform.translate(offset: Offset(_offset, 0), child: widget.child),
          // Covers the text field while idle so a swipe anywhere on the card is
          // unambiguous; tapping it starts an edit instead.
          if (widget.enabled)
            Positioned(
              top: 0,
              left: 0,
              right: widget.overlayInset.right,
              bottom: 0,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                onHorizontalDragStart: _onDragStart,
                onHorizontalDragUpdate: _onDragUpdate,
                onHorizontalDragEnd: _onDragEnd,
                child: const SizedBox.expand(),
              ),
            ),
        ],
      ),
    );
  }
}
