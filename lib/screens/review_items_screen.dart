import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../models/food_item.dart';
import '../theme/app_theme.dart';
import '../widgets/dashed_rounded_border_painter.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/screen_title.dart';
import 'recipes_screen.dart';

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

class _ReviewItemsScreenState extends State<ReviewItemsScreen> {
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

  void _removeItem(int index) {
    if (_focusNodes[index].hasFocus) _focusNodes[index].unfocus();
    setState(() => _items[index].isDeleted = true);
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
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipesScreen(
          items: _items
              .where((e) => !e.isDeleted && e.name.trim().isNotEmpty)
              .map((e) => e.copy()..name = e.name.trim())
              .toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: flatAppBar(),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ScreenTitle(
              step: 'Step 2 of 3',
              title: 'Review your items',
              sub:
                  '$_activeCount of ${_items.length} selected. Tap a name to edit it, or remove what\u2019s wrong.',
            ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                itemCount: _items.length + 1,
                itemBuilder: (_, i) =>
                    i < _items.length ? _row(i) : _addItemTile(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: PrimaryButton(
                label: 'Find recipes',
                onTap: _activeCount == 0 ? null : _findRecipes,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(int index) {
    final item = _items[index];
    final deleted = item.isDeleted;
    final editing = _isEditing(index);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: deleted ? kCream : kBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRadius),
          side: BorderSide(color: editing ? kAccentLight : kLine),
        ),
        clipBehavior: Clip.antiAlias,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: deleted ? null : () => _focusNodes[index].requestFocus(),
          child: Container(
            padding: const EdgeInsets.only(left: 16, right: 4),
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _controllers[index],
                    focusNode: _focusNodes[index],
                    enabled: !deleted,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: index == _items.length - 1
                        ? TextInputAction.done
                        : TextInputAction.next,
                    style: TextStyle(
                      fontSize: 15,
                      color: deleted ? kMuted : kInk,
                      decoration: deleted ? TextDecoration.lineThrough : null,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Item name',
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 14),
                    ),
                    onSubmitted: (_) => _submitName(index),
                  ),
                ),
                _actions(index, editing: editing),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _actions(int index, {required bool editing}) {
    final item = _items[index];
    if (item.isDeleted) {
      return IconButton(
        tooltip: 'Undo',
        icon: const Icon(LucideIcons.undo_2, size: 20),
        color: kMuted,
        onPressed: () => setState(() => item.isDeleted = false),
      );
    }
    if (editing) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(
            tooltip: 'Save',
            icon: const Icon(LucideIcons.check, size: 20),
            color: kAccent,
            onPressed: () => _commitEdit(index),
          ),
          IconButton(
            tooltip: 'Cancel',
            icon: const Icon(LucideIcons.x, size: 20),
            color: kMuted,
            onPressed: () => _cancelEdit(index),
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_undoNames[index] != null)
          IconButton(
            tooltip: 'Undo edit',
            icon: const Icon(LucideIcons.undo_2, size: 20),
            color: kMuted,
            onPressed: () => _undoEdit(index),
          ),
        IconButton(
          tooltip: 'Remove',
          icon: const Icon(LucideIcons.trash, size: 20),
          color: kMuted,
          onPressed: () => _removeItem(index),
        ),
      ],
    );
  }

  Widget _addItemTile() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(kRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(kRadius),
          onTap: _addItem,
          child: CustomPaint(
            painter: DashedRoundedBorderPainter(),
            child: const SizedBox(
              height: 52,
              child: Center(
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
      ),
    );
  }
}
