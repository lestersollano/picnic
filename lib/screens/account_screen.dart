import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../data/fake_recipes.dart';
import '../models/recipe.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_nav_items.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/island_nav_bar.dart';
import '../widgets/screen_title.dart';
import 'fridge_snap_screen.dart';
import 'recipe_detail_screen.dart';
import 'recipes_screen.dart';

/// Mock profile page reached from the Profile tab of the island nav bar.
///
/// Everything here is local demo data: the identity, kitchen stats, dietary
/// preferences and sign-out action do not touch a backend. The page keeps the
/// island nav bar visible with Profile selected, so Home pops back to the feed
/// and the other two tabs open their existing screens.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  /// The Profile destination in [kAppNavItems].
  static const int _profileTab = 3;

  static const List<String> _diets = <String>[
    'Everything',
    'Vegetarian',
    'Vegan',
    'Gluten-free',
    'Pescatarian',
  ];
  static const List<String> _unitOptions = <String>['Metric', 'Imperial'];
  static final List<Recipe> _savedRecipes = fakeCanMakeNow
      .take(3)
      .toList(growable: false);

  String _name = 'Maya Alvarez';
  String _handle = '@maya_cooks';
  String _diet = 'Vegetarian';
  String _units = 'Metric';
  bool _notificationsOn = true;

  /// Two-letter monogram used instead of a profile photo.
  String get _initials {
    final List<String> parts = _name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    return parts
        .take(2)
        .map((String part) => part.substring(0, 1).toUpperCase())
        .join();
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
                child: SingleChildScrollView(
                  // Keep the last row clear of the floating nav island.
                  padding: const EdgeInsets.only(
                    bottom: bottomContentInset + 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const ScreenTitle(
                        title: 'Account',
                        sub: 'Your kitchen, your rules.',
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                        child: _profileCard(),
                      ),
                      _sectionHeader('Your kitchen', trailing: 'This month'),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _kitchenCard(),
                      ),
                      _sectionHeader(
                        'Saved recipes',
                        trailing: 'See all',
                        onTap: _openRecipeLibrary,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _savedRecipesCard(),
                      ),
                      _sectionHeader('Preferences'),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _preferencesCard(),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _confirmSignOut,
                            icon: const Icon(LucideIcons.log_out, size: 18),
                            label: const Text('Sign out'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: kAlert,
                              backgroundColor: kBg,
                              side: const BorderSide(color: kLine),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(kRadius),
                              ),
                              textStyle: const TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
                        child: Center(
                          child: Text(
                            'Picnic 1.0.0 · Made for small kitchens',
                            style: TextStyle(fontSize: 11.5, color: kMuted),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Floats above the content, last in the stack, with Profile lit.
            Positioned(
              left: 24,
              right: 24,
              bottom: 0,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 16),
                child: IslandNavBar(
                  items: kAppNavItems,
                  currentIndex: _profileTab,
                  onSelected: _onNavSelected,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Sections
  // ---------------------------------------------------------------------------

  Widget _profileCard() {
    return Material(
      color: kBg,
      elevation: 3,
      shadowColor: kAccent.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusLg),
        side: const BorderSide(color: kLine),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _ProfileAvatar(initials: _initials),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 21,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: kInk,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _handle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: kMuted,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Row(
                        children: <Widget>[
                          Icon(LucideIcons.map_pin, size: 13, color: kMuted),
                          SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Manila, Philippines',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: kMuted),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Share profile',
                  onPressed: _shareProfile,
                  icon: const Icon(LucideIcons.share_2, size: 19),
                  style: IconButton.styleFrom(
                    foregroundColor: kAccentDeep,
                    backgroundColor: kAccentWash,
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(10),
                    minimumSize: const Size(40, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Cooking through my fridge one lemon at a time. Big fan of '
              'leftovers, small fan of food waste.',
              style: TextStyle(fontSize: 13.5, height: 1.45, color: kMuted),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: kCream,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kCreamLine),
              ),
              child: const Row(
                children: <Widget>[
                  Expanded(
                    child: _Stat(value: '24', label: 'Posts'),
                  ),
                  _StatDivider(),
                  Expanded(
                    child: _Stat(value: '1.2k', label: 'Followers'),
                  ),
                  _StatDivider(),
                  Expanded(
                    child: _Stat(value: '312', label: 'Following'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _editProfile,
                icon: const Icon(LucideIcons.pencil, size: 17),
                label: const Text('Edit profile'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: kAccentDeep,
                  backgroundColor: kAccentWash,
                  side: BorderSide.none,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kitchenCard() {
    return Material(
      color: kBg,
      elevation: 1,
      shadowColor: kAccent.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusLg),
        side: const BorderSide(color: kLine),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 16),
        child: Row(
          children: const <Widget>[
            Expanded(
              child: _KitchenStat(
                icon: LucideIcons.refrigerator,
                value: '12',
                label: 'Fridge scans',
                background: kAccentWash,
                foreground: kAccentDeep,
              ),
            ),
            _StatDivider(height: 34),
            Expanded(
              child: _KitchenStat(
                icon: LucideIcons.bookmark,
                value: '8',
                label: 'Recipes saved',
                background: kCream,
                foreground: kInk,
              ),
            ),
            _StatDivider(height: 34),
            Expanded(
              child: _KitchenStat(
                icon: LucideIcons.chef_hat,
                value: '23',
                label: 'Meals cooked',
                background: kBlushWash,
                foreground: kAlert,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _savedRecipesCard() {
    return Material(
      color: kBg,
      elevation: 1,
      shadowColor: kAccent.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusLg),
        side: const BorderSide(color: kLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          for (int i = 0; i < _savedRecipes.length; i++) ...<Widget>[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                indent: 70,
                endIndent: 14,
                color: kLine,
              ),
            _SavedRecipeRow(
              recipe: _savedRecipes[i],
              onTap: () => _openRecipe(_savedRecipes[i]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _preferencesCard() {
    return Material(
      color: kBg,
      elevation: 1,
      shadowColor: kAccent.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusLg),
        side: const BorderSide(color: kLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          _SettingRow(
            icon: LucideIcons.utensils,
            label: 'Dietary preferences',
            trailing: _RowValue(_diet),
            onTap: _pickDiet,
          ),
          const Divider(height: 1, thickness: 1, indent: 66, color: kLine),
          _SettingRow(
            icon: LucideIcons.ruler,
            label: 'Measurement units',
            trailing: _RowValue(_units),
            onTap: _pickUnits,
          ),
          const Divider(height: 1, thickness: 1, indent: 66, color: kLine),
          _SettingRow(
            icon: LucideIcons.bell,
            label: 'Notifications',
            subtitle: 'New recipes and fridge reminders',
            trailing: Switch(
              value: _notificationsOn,
              onChanged: (bool value) {
                setState(() => _notificationsOn = value);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, {String? trailing, VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: kAccent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: kInk,
              ),
            ),
          ),
          if (trailing != null)
            if (onTap == null)
              Text(
                trailing,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: kMuted,
                ),
              )
            else
              TextButton(
                onPressed: onTap,
                style: TextButton.styleFrom(
                  foregroundColor: kAccent,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  trailing,
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  void _onNavSelected(int index) {
    if (index == _profileTab) return;
    if (index == 0) {
      // Account is pushed on top of the feed, so Home simply goes back.
      Navigator.of(context).maybePop();
      return;
    }
    if (index == 1) {
      _push(const FridgeSnapScreen());
      return;
    }
    _openRecipeLibrary();
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _openRecipeLibrary() {
    _push(
      RecipesScreen(
        result: const RecipeResult(
          canMakeNow: fakeCanMakeNow,
          needToBuy: fakeNeedToBuy,
        ),
      ),
    );
  }

  void _openRecipe(Recipe recipe) {
    _push(RecipeDetailScreen(recipe: recipe));
  }

  Future<void> _editProfile() async {
    final (String, String)? draft = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _EditProfileDialog(name: _name, handle: _handle),
    );
    if (draft == null || !mounted) return;
    setState(() {
      _name = draft.$1;
      _handle = draft.$2;
    });
  }

  Future<void> _shareProfile() async {
    final String url = 'https://picnic.app/${_handle.replaceFirst('@', '')}';
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Profile link copied.')));
  }

  Future<void> _pickDiet() async {
    final String? picked = await _showChoices<String>(
      title: 'Dietary preferences',
      options: _diets,
      selected: _diet,
    );
    if (picked == null || !mounted) return;
    setState(() => _diet = picked);
  }

  Future<void> _pickUnits() async {
    final String? picked = await _showChoices<String>(
      title: 'Measurement units',
      options: _unitOptions,
      selected: _units,
    );
    if (picked == null || !mounted) return;
    setState(() => _units = picked);
  }

  Future<T?> _showChoices<T>({
    required String title,
    required List<T> options,
    required T selected,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kBg,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          top: false,
          // Five diet options plus the title do not fit in the default sheet
          // height on shorter phones, so let the list scroll if it has to.
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: kInk,
                    ),
                  ),
                ),
                for (final T option in options)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                    title: Text(
                      option.toString(),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: kInk,
                      ),
                    ),
                    trailing: option == selected
                        ? const Icon(
                            LucideIcons.check,
                            size: 20,
                            color: kAccent,
                          )
                        : null,
                    onTap: () => Navigator.of(context).pop(option),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmSignOut() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Sign out?'),
          content: const Text(
            'Your saved recipes and kitchen stats stay on this device.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Sign out', style: TextStyle(color: kAlert)),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(content: Text('Signed out. See you at the next picnic.')),
    );
  }
}

// -----------------------------------------------------------------------------
// Building blocks
// -----------------------------------------------------------------------------

/// Monogram avatar with a soft three-color ring from the app palette.
class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 74,
      height: 74,
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[kAccentLight, kBlush, kSunSoft],
        ),
      ),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: kBg,
          border: Border.all(color: kBg, width: 2),
        ),
        child: Text(
          initials,
          style: const TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: kAccentDeep,
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            height: 1.1,
            fontWeight: FontWeight.w800,
            color: kInk,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 11.5, color: kMuted)),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider({this.height = 28});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: height, color: kLine);
  }
}

class _KitchenStat extends StatelessWidget {
  const _KitchenStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: foreground),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 19,
            height: 1,
            fontWeight: FontWeight.w800,
            color: kInk,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10.5, color: kMuted),
        ),
      ],
    );
  }
}

/// One compact saved-recipe row that opens the full recipe.
class _SavedRecipeRow extends StatelessWidget {
  const _SavedRecipeRow({required this.recipe, required this.onTap});

  final Recipe recipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[kCream, kAccentWash],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: kCreamLine),
                ),
                child: const Icon(
                  LucideIcons.utensils,
                  size: 20,
                  color: kAccentSky,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      recipe.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: kInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${recipe.cookTimeMinutes} min · ${recipe.calories} kcal',
                      style: const TextStyle(fontSize: 11.5, color: kMuted),
                    ),
                  ],
                ),
              ),
              const Icon(LucideIcons.chevron_right, size: 17, color: kMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tappable preference row. [trailing] is usually a value + chevron, or a
/// switch for on/off settings.
class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.label,
    required this.trailing,
    this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget content = Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: kAccentWash,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: kAccentDeep),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: kInk,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: kMuted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

/// Value + chevron for preference rows.
class _RowValue extends StatelessWidget {
  const _RowValue(this.value);

  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: kMuted,
          ),
        ),
        const SizedBox(width: 3),
        const Icon(LucideIcons.chevron_right, size: 17, color: kMuted),
      ],
    );
  }
}

/// Local-only identity editor. Pops with `(name, handle)`.
class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.name, required this.handle});

  final String name;
  final String handle;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.name,
  );
  late final TextEditingController _handle = TextEditingController(
    text: widget.handle,
  );

  @override
  void dispose() {
    _name.dispose();
    _handle.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    String handle = _handle.text.trim();
    if (!handle.startsWith('@')) handle = '@$handle';
    Navigator.of(context).pop((_name.text.trim(), handle));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit profile'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (String? value) =>
                  value == null || value.trim().isEmpty
                  ? 'Add your name'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _handle,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Handle',
                helperText: 'Starts with @',
              ),
              onFieldSubmitted: (_) => _save(),
              validator: (String? value) =>
                  value == null || value.trim().isEmpty ? 'Add a handle' : null,
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
