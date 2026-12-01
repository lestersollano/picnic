import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../theme/app_theme.dart';
import '../widgets/app_logo.dart';
import '../widgets/dashed_rounded_border_painter.dart';
import '../widgets/primary_button.dart';
import '../widgets/step_label.dart';

/// A soft, three-page welcome tour that explains what Picnic is for.
///
/// Nothing here is a task: every page is read-only, swiping is optional, and
/// "Skip" is always one tap away. When [onFinished] is omitted the screen simply
/// closes, which makes the same widget double as the "How Picnic works" tour
/// pushed from Account and the login screen.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.onFinished, this.firstName});

  /// Called when the guest is done (or skips). The app's welcome gate passes
  /// [AuthController.completeOnboarding]; a pushed tour leaves it null.
  final VoidCallback? onFinished;

  /// First name for the greeting, when the account has one.
  final String? firstName;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const Duration _pageDuration = Duration(milliseconds: 420);

  final PageController _controller = PageController();
  late final List<_OnboardingPage> _pages;
  int _page = 0;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _pages = <_OnboardingPage>[
      _OnboardingPage(
        eyebrow: 'A LITTLE WELCOME',
        title: widget.firstName == null
            ? 'Pull up a blanket.'
            : 'Hi, ${widget.firstName}!\nPull up a blanket.',
        body:
            'Picnic is a soft little corner of the internet for cooking with '
            'what you already have. Here is a peek at what is inside — no '
            'setup, no checklist.',
        art: const _WelcomeArt(),
        artLabel: 'The Picnic fridge mascot smiling with a camera.',
      ),
      const _OnboardingPage(
        eyebrow: 'THE LITTLE CAMERA',
        title: 'A peek inside\nyour fridge.',
        body:
            'Snap a photo and Picnic names the ingredients it can see. Keep '
            'what looks right, rename anything, and they will be waiting in '
            'your pantry for whenever you are ready.',
        art: _FridgeArt(),
        artLabel:
            'A fridge shelf filled with eggs, tomatoes, cheese and greens with '
            'a camera focus frame over it.',
      ),
      const _OnboardingPage(
        eyebrow: 'THE PICNIC TABLE',
        title: 'Recipes for\nright now.',
        body:
            'Ask for ideas and Picnic writes a few around your ingredients — '
            'some ready to make, some just a quick shop away. When something '
            'turns out lovely, share it with the table.',
        art: _RecipeArt(),
        artLabel:
            'A recipe card for lemon garlic pasta with a heart and a little '
            'group of picnickers.',
        note:
            'Take your time. You can look around, cook, or just peek — nothing '
            'here is required.',
      ),
    ];
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isLast => _page == _pages.length - 1;

  void _next() {
    if (_finishing) return;
    if (_isLast) {
      _finish();
      return;
    }
    _controller.nextPage(duration: _pageDuration, curve: Curves.easeOutCubic);
  }

  void _back() {
    if (_page > 0) {
      _controller.previousPage(
        duration: _pageDuration,
        curve: Curves.easeOutCubic,
      );
      return;
    }
    Navigator.of(context).maybePop();
  }

  void _goTo(int index) {
    if (index == _page) return;
    _controller.animateToPage(
      index,
      duration: _pageDuration,
      curve: Curves.easeOutCubic,
    );
  }

  void _finish() {
    if (_finishing) return;
    setState(() => _finishing = true);
    final VoidCallback? onFinished = widget.onFinished;
    if (onFinished != null) {
      onFinished();
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final bool canPop = Navigator.of(context).canPop();
    return _OnboardingBackdrop(
      page: _page,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: <Widget>[
                  _header(canPop),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _pages.length,
                      onPageChanged: (int page) => setState(() => _page = page),
                      itemBuilder: (BuildContext context, int index) {
                        return _PageBody(
                          key: ValueKey<int>(index),
                          page: _pages[index],
                          isLast: index == _pages.length - 1,
                        );
                      },
                    ),
                  ),
                  _footer(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(bool canPop) {
    final bool showBack = canPop || _page > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
      child: Row(
        children: <Widget>[
          if (showBack)
            _RoundIconButton(
              icon: LucideIcons.arrow_left,
              tooltip: 'Back',
              onTap: _finishing ? null : _back,
            )
          else
            const AppLogo(size: 30, wordmarkSize: 22),
          const Spacer(),
          TextButton(
            onPressed: _finishing ? null : _finish,
            style: TextButton.styleFrom(
              foregroundColor: kMuted,
              textStyle: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(canPop ? 'Close' : 'Skip'),
          ),
        ],
      ),
    );
  }

  Widget _footer() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _dots(),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: PrimaryButton(
              label: _isLast ? 'Start exploring' : 'Next',
              trailingIcon: _isLast
                  ? LucideIcons.sparkles
                  : LucideIcons.arrow_right,
              onTap: _finishing ? null : _next,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            widget.onFinished == null
                ? 'Just a peek — take your time.'
                : 'You can come back to this anytime in Account.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, color: kMuted),
          ),
        ],
      ),
    );
  }

  Widget _dots() {
    return Semantics(
      label: 'Page ${_page + 1} of ${_pages.length}',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          for (int i = 0; i < _pages.length; i++)
            Semantics(
              button: true,
              selected: i == _page,
              label: 'Go to page ${i + 1}',
              child: GestureDetector(
                onTap: _finishing ? null : () => _goTo(i),
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: 34,
                  height: 30,
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      width: i == _page ? 26 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page ? kAccent : kAccentLight,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The dedicated pale-blue art shipped for the welcome tour.
///
/// The first and second pages have their own backdrop; the last page returns to
/// the calmer artwork so the tour closes on the same soft note it opened with.
class _OnboardingBackdrop extends StatelessWidget {
  const _OnboardingBackdrop({required this.page, required this.child});

  static const List<String> _art = <String>[
    'assets/images/onboarding1.jpeg',
    'assets/images/onboarding2.jpeg',
  ];

  final int page;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final int? cacheWidth = screenWidth <= 0
        ? null
        : (screenWidth * MediaQuery.devicePixelRatioOf(context)).round();
    // Alternate the two pieces of art so both are part of the tour: the first
    // and last pages share the calmer wash, and the fridge page gets the
    // sparklier one.
    final int active = page.isEven ? 0 : 1;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const ColoredBox(color: kBg),
        for (int i = 0; i < _art.length; i++)
          AnimatedOpacity(
            opacity: i == active ? 1 : 0,
            duration: const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            child: Image.asset(
              _art[i],
              fit: BoxFit.cover,
              cacheWidth: cacheWidth,
              excludeFromSemantics: true,
              frameBuilder:
                  (
                    BuildContext context,
                    Widget child,
                    int? frame,
                    bool wasSynchronouslyLoaded,
                  ) {
                    return AnimatedOpacity(
                      opacity: wasSynchronouslyLoaded || frame != null ? 1 : 0,
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOut,
                      child: child,
                    );
                  },
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: <double>[0, 0.3, 0.7, 1],
                colors: <Color>[
                  Color(0x78FFFFFF),
                  Color(0x3DFFFFFF),
                  Color(0x33FFFFFF),
                  Color(0x78FFFFFF),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _OnboardingPage {
  const _OnboardingPage({
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.art,
    required this.artLabel,
    this.note,
  });

  final String eyebrow;
  final String title;
  final String body;
  final Widget art;
  final String artLabel;
  final String? note;
}

class _PageBody extends StatelessWidget {
  const _PageBody({super.key, required this.page, required this.isLast});

  final _OnboardingPage page;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 2, 24, 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  height: 252,
                  width: double.infinity,
                  child: Semantics(
                    label: page.artLabel,
                    child: ExcludeSemantics(child: page.art),
                  ),
                ),
                const SizedBox(height: 16),
                StepLabel(page.eyebrow),
                const SizedBox(height: 11),
                Text(
                  page.title,
                  style: const TextStyle(
                    fontSize: 33,
                    height: 1.08,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.9,
                    color: kInk,
                  ),
                ),
                const SizedBox(height: 13),
                Text(
                  page.body,
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.5,
                    color: kMuted,
                  ),
                ),
                if (isLast && page.note != null) ...<Widget>[
                  const SizedBox(height: 18),
                  _NoPressureNote(text: page.note!),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _NoPressureNote extends StatelessWidget {
  const _NoPressureNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: kBg.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: CustomPaint(
        painter: DashedRoundedBorderPainter(
          color: kAccentLight,
          radius: 16,
          strokeWidth: 1.4,
          dashLength: 6,
          gapLength: 4,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(LucideIcons.heart, size: 15, color: kBlush),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                    color: kMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: kBg,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: 36,
            child: Icon(icon, size: 18, color: kInk),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Page one: the mascot in a little polaroid, surrounded by ingredients.
// ---------------------------------------------------------------------------

class _WelcomeArt extends StatelessWidget {
  const _WelcomeArt();

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 340,
        height: 252,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: <Widget>[
            Positioned(
              left: 50,
              top: 24,
              child: Container(
                width: 244,
                height: 204,
                decoration: BoxDecoration(
                  color: kAccentWash.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(120),
                ),
              ),
            ),
            Positioned(
              left: 22,
              bottom: 16,
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: kBlushWash.withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              right: 20,
              bottom: 34,
              child: Container(
                width: 58,
                height: 58,
                decoration: const BoxDecoration(
                  color: kSunSoft,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              left: 10,
              top: 48,
              child: _Bobbing(
                phase: 0.08,
                child: _IngredientBubble(emoji: '\u{1F955}', size: 46),
              ),
            ),
            Positioned(
              right: 8,
              top: 56,
              child: _Bobbing(
                phase: 0.42,
                child: _IngredientBubble(emoji: '\u{1F34B}', size: 42),
              ),
            ),
            Positioned(
              left: 42,
              bottom: 8,
              child: _Bobbing(
                phase: 0.66,
                amplitude: 5,
                child: _IngredientBubble(emoji: '\u{1F9C0}', size: 40),
              ),
            ),
            Positioned(
              right: 52,
              bottom: 6,
              child: _Bobbing(
                phase: 0.24,
                child: _IngredientBubble(emoji: '\u{1F96C}', size: 44),
              ),
            ),
            const Center(child: _Polaroid()),
            Positioned(top: 22, right: 38, child: _SpeechBubble(text: 'hi!')),
            const Positioned(
              top: 42,
              left: 74,
              child: Icon(LucideIcons.sparkles, size: 20, color: kSun),
            ),
            const Positioned(
              bottom: 44,
              right: 48,
              child: Icon(LucideIcons.sparkles, size: 14, color: kAccentSky),
            ),
          ],
        ),
      ),
    );
  }
}

class _Polaroid extends StatelessWidget {
  const _Polaroid();

  @override
  Widget build(BuildContext context) {
    final double dpr = MediaQuery.devicePixelRatioOf(context);
    return Transform.rotate(
      angle: -0.035,
      child: SizedBox(
        width: 204,
        height: 218,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.fromLTRB(11, 11, 11, 9),
              decoration: BoxDecoration(
                color: kBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: kLine),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: kAccentDeep.withValues(alpha: 0.14),
                    blurRadius: 26,
                    offset: const Offset(0, 14),
                  ),
                  BoxShadow(
                    color: kAccentDeep.withValues(alpha: 0.06),
                    blurRadius: 5,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 158,
                      width: double.infinity,
                      color: kAccentWash.withValues(alpha: 0.45),
                      child: Image.asset(
                        kAppLogoAsset,
                        fit: BoxFit.contain,
                        cacheWidth: (158 * dpr).round(),
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(LucideIcons.sparkles, size: 12, color: kAccent),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'your little fridge friend',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: kMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              top: -7,
              left: 64,
              child: Transform.rotate(
                angle: 0.04,
                child: Container(
                  width: 76,
                  height: 16,
                  decoration: BoxDecoration(
                    color: kSunSoft.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(3),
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

class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: kSunSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: kInk,
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(left: 10),
          child: SizedBox(
            width: 7,
            height: 7,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: kSunSoft,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Page two: a fridge shelf seen through a soft camera frame.
// ---------------------------------------------------------------------------

class _FridgeArt extends StatelessWidget {
  const _FridgeArt();

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 340,
        height: 252,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned(
              left: 22,
              top: 20,
              child: Container(
                width: 286,
                height: 208,
                decoration: BoxDecoration(
                  color: kAccentWash.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(110),
                ),
              ),
            ),
            Positioned(
              right: 6,
              top: 30,
              child: Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: kBlushWash.withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              left: 18,
              top: 14,
              child: Transform.rotate(
                angle: -0.012,
                child: const _FridgeCard(),
              ),
            ),
            Positioned(
              left: 3,
              top: 54,
              child: _Bobbing(
                phase: 0.12,
                child: _IngredientBubble(emoji: '\u{1F34B}', size: 38),
              ),
            ),
            Positioned(
              right: 5,
              bottom: 24,
              child: _Bobbing(
                phase: 0.58,
                child: _IngredientBubble(emoji: '\u{1F345}', size: 40),
              ),
            ),
            const Positioned(
              top: 12,
              right: 44,
              child: Icon(LucideIcons.sparkles, size: 18, color: kSun),
            ),
          ],
        ),
      ),
    );
  }
}

class _FridgeCard extends StatelessWidget {
  const _FridgeCard();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 300,
      height: 218,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
            decoration: BoxDecoration(
              color: kBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: kLine),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: kAccentDeep.withValues(alpha: 0.14),
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                ),
                BoxShadow(
                  color: kAccentDeep.withValues(alpha: 0.05),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: <Widget>[
                const Row(
                  children: <Widget>[
                    _SoftIcon(
                      icon: LucideIcons.refrigerator,
                      size: 31,
                      iconSize: 15,
                    ),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'your fridge',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: kInk,
                        ),
                      ),
                    ),
                    Spacer(),
                    _MiniPill(label: 'just now'),
                  ],
                ),
                const SizedBox(height: 9),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: kAccentWash.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Column(
                      children: <Widget>[
                        Expanded(
                          child: _Shelf(
                            items: <String>[
                              '\u{1F95A}',
                              '\u{1F345}',
                              '\u{1F9C0}',
                            ],
                          ),
                        ),
                        Divider(height: 1, color: kLine),
                        Expanded(
                          child: _Shelf(
                            items: <String>[
                              '\u{1F96C}',
                              '\u{1F955}',
                              '\u{1F34B}',
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ViewfinderPainter(
                  color: kAccent.withValues(alpha: 0.8),
                  inset: 17,
                  length: 17,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -13,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: kBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: kLine),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: kAccentDeep.withValues(alpha: 0.12),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(LucideIcons.scan, size: 14, color: kAccentDeep),
                    SizedBox(width: 6),
                    Text(
                      '4 ingredients spotted',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: kAccentDeep,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Shelf extends StatelessWidget {
  const _Shelf({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: <Widget>[
        for (final String item in items)
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: kBg,
              shape: BoxShape.circle,
              border: Border.all(color: kLine),
            ),
            child: Text(item, style: const TextStyle(fontSize: 18)),
          ),
      ],
    );
  }
}

class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter({
    required this.color,
    required this.inset,
    required this.length,
  });

  final Color color;
  final double inset, length;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final Rect rect = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    final Path path = Path()
      ..moveTo(rect.left, rect.top + length)
      ..lineTo(rect.left, rect.top)
      ..lineTo(rect.left + length, rect.top)
      ..moveTo(rect.right - length, rect.top)
      ..lineTo(rect.right, rect.top)
      ..lineTo(rect.right, rect.top + length)
      ..moveTo(rect.right, rect.bottom - length)
      ..lineTo(rect.right, rect.bottom)
      ..lineTo(rect.right - length, rect.bottom)
      ..moveTo(rect.left + length, rect.bottom)
      ..lineTo(rect.left, rect.bottom)
      ..lineTo(rect.left, rect.bottom - length);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ViewfinderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.inset != inset ||
        oldDelegate.length != length;
  }
}

// ---------------------------------------------------------------------------
// Page three: a recipe card on the community table.
// ---------------------------------------------------------------------------

class _RecipeArt extends StatelessWidget {
  const _RecipeArt();

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 340,
        height: 252,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned(
              left: 66,
              top: 16,
              child: Transform.rotate(
                angle: 0.055,
                child: Container(
                  width: 244,
                  height: 150,
                  decoration: BoxDecoration(
                    color: kSunSoft.withValues(alpha: 0.62),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: kSun.withValues(alpha: 0.45)),
                  ),
                  child: const Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(14, 6, 0, 0),
                      child: _MiniPill(
                        label: 'missing 2 things',
                        foreground: kAlert,
                        background: kBlushWash,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 26,
              top: 40,
              child: Transform.rotate(
                angle: -0.022,
                child: const _RecipeCard(),
              ),
            ),
            Positioned(
              top: 16,
              right: 14,
              child: _Bobbing(
                phase: 0.2,
                amplitude: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: kBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: kLine),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: kBlush.withValues(alpha: 0.22),
                        blurRadius: 16,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(LucideIcons.heart, size: 14, color: kBlush),
                      SizedBox(width: 5),
                      Text(
                        '128',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: kAlert,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 4,
              child: _Bobbing(
                phase: 0.7,
                amplitude: 3,
                child: const _TableBubble(),
              ),
            ),
            const Positioned(
              left: 14,
              top: 30,
              child: Icon(LucideIcons.sparkles, size: 16, color: kAccentSky),
            ),
            const Positioned(
              right: 38,
              bottom: 22,
              child: Icon(LucideIcons.sparkles, size: 20, color: kSun),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 288,
      height: 184,
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 13),
      decoration: BoxDecoration(
        color: kBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kLine),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: kAccentDeep.withValues(alpha: 0.15),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: kAccentDeep.withValues(alpha: 0.05),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              _SoftIcon(
                icon: LucideIcons.chef_hat,
                size: 40,
                iconSize: 19,
                background: kBlushWash,
                foreground: kAlert,
              ),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Lemon garlic pasta',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: kInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          const Text(
            '25 min  ·  easy  ·  serves 2',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: kMuted,
            ),
          ),
          const SizedBox(height: 6),
          const Expanded(
            child: Text(
              'Bright lemon, soft garlic, and a handful of pasta.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, height: 1.4, color: kMuted),
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: const <Widget>[
              _MiniPill(
                label: 'Ready now',
                foreground: kAccentDeep,
                background: kAccentWash,
              ),
              _MiniPill(
                label: 'from your fridge',
                foreground: kMuted,
                background: kLoadingBg,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TableBubble extends StatelessWidget {
  const _TableBubble();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
      decoration: BoxDecoration(
        color: kBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: kLine),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: kAccentDeep.withValues(alpha: 0.12),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _AvatarStack(),
          SizedBox(width: 7),
          Text(
            'at the table',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: kMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarStack extends StatelessWidget {
  const _AvatarStack();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 58,
      height: 24,
      child: Stack(
        children: const <Widget>[
          _TinyAvatar(
            label: 'M',
            background: kAccentWash,
            foreground: kAccentDeep,
          ),
          Positioned(
            left: 17,
            child: _TinyAvatar(
              label: 'J',
              background: kBlushWash,
              foreground: kAlert,
            ),
          ),
          Positioned(
            left: 34,
            child: _TinyAvatar(
              label: 'R',
              background: kSunSoft,
              foreground: kInk,
            ),
          ),
        ],
      ),
    );
  }
}

class _TinyAvatar extends StatelessWidget {
  const _TinyAvatar({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background, foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        border: Border.all(color: kBg, width: 1.6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: foreground,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Small shared pieces.
// ---------------------------------------------------------------------------

class _Bobbing extends StatefulWidget {
  const _Bobbing({required this.child, this.phase = 0, this.amplitude = 4});

  final Widget child;
  final double phase, amplitude;

  @override
  State<_Bobbing> createState() => _BobbingState();
}

class _BobbingState extends State<_Bobbing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );
  bool _animating = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool disable = MediaQuery.disableAnimationsOf(context);
    if (!disable && !_animating) {
      _animating = true;
      // A few gentle passes are enough for a screen that is read once. The
      // tour also stays still for people who ask the platform for less motion.
      _controller.repeat(count: 3);
    } else if (disable && _animating) {
      _animating = false;
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double wave =
            math.sin((_controller.value + widget.phase) * math.pi * 2) *
            widget.amplitude;
        return Transform.translate(offset: Offset(0, wave), child: child);
      },
      child: widget.child,
    );
  }
}

class _IngredientBubble extends StatelessWidget {
  const _IngredientBubble({required this.emoji, required this.size});

  final String emoji;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: kBg,
        shape: BoxShape.circle,
        border: Border.all(color: kLine),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: kAccentDeep.withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Text(emoji, style: TextStyle(fontSize: size * 0.46)),
    );
  }
}

class _SoftIcon extends StatelessWidget {
  const _SoftIcon({
    required this.icon,
    required this.size,
    required this.iconSize,
    this.background = kAccentWash,
    this.foreground = kAccentDeep,
  });

  final IconData icon;
  final double size, iconSize;
  final Color background, foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      child: Icon(icon, size: iconSize, color: foreground),
    );
  }
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({
    required this.label,
    this.foreground = kMuted,
    this.background = kLoadingBg,
  });

  final String label;
  final Color foreground, background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          height: 1.1,
          fontWeight: FontWeight.w800,
          color: foreground,
        ),
      ),
    );
  }
}
