import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/catalog.dart';
import '../../core/dt_catalog.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../core/trace_catalog.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';
import '../../widgets/trace_item_art.dart';
import '../dt/dt_game_screen.dart' show DtTemplatePicture;
import 'name_screen.dart';

/// First-launch feature tour (after the language), same order as the
/// reference app:
/// 1. "Always Something Fun to Draw": sticker collage popping in.
/// 2. "Meet Friends Through Drawing": carousel of 2-player pictures.
/// 3. "Chat, Connect, Draw Together.": chat bubbles, then "add buddy".
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  final PageController _pages = PageController();
  int _page = 0;

  static const _titles = ['introFunTitle', 'introFriendsTitle', 'introChatTitle'];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_page < 2) {
      _pages.nextPage(
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic);
    } else {
      Navigator.of(context).push(fadeRoute(const NameScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    return Scaffold(
      body: BrushBackground(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _page = i),
                  children: const [_FunPage(), _FriendsPage(), _ChatPage()],
                ),
              ),
              // Title changes with a slide + fade.
              SizedBox(
                height: 92,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                              begin: const Offset(0, 0.3), end: Offset.zero)
                          .animate(a),
                      child: child,
                    ),
                  ),
                  child: Padding(
                    key: ValueKey(_page),
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Text(tr(context, _titles[_page]),
                        textAlign: TextAlign.center,
                        style: nunito(26,
                            weight: FontWeight.w900, color: AppColors.text)),
                  ),
                ),
              ),
              // Page dots
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: i == _page ? 22 : 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: i == _page
                            ? AppColors.selectBlue
                            : const Color(0xFFD5DAE0),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                child: PrimaryButton(
                  label: tr(context, _page == 2 ? 'drawNow' : 'continue'),
                  onPressed: _next,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// White rounded card with a soft shadow.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.size = 110, this.border});
  final Widget child;
  final double size;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.16),
        border: border == null ? null : Border.all(color: border!, width: 3),
        boxShadow: const [
          BoxShadow(
              color: Color(0x22000000), blurRadius: 12, offset: Offset(0, 5)),
        ],
      ),
      child: child,
    );
  }
}

// ============================================================== page 1
class _FunPage extends StatelessWidget {
  const _FunPage();

  // (picture, x 0..1, y 0..1, size factor, tilt)
  static const _stickers = [
    ('cartoon_waffle_bear', 0.30, 0.10, 0.34, -0.12),
    ('animal_kitten', 0.66, 0.06, 0.30, 0.10),
    ('beginner_cherry', 0.08, 0.34, 0.28, -0.08),
    ('trending_cat_fish', 0.42, 0.36, 0.40, 0.04),
    ('animal_turtle', 0.78, 0.36, 0.28, 0.14),
    ('cartoon_cloud_puppy', 0.12, 0.66, 0.30, 0.10),
    ('halloween_pumpkin_bunny', 0.50, 0.70, 0.30, -0.06),
    ('anime_spirit_fox', 0.82, 0.68, 0.26, -0.12),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth, h = c.maxHeight;
      final unit = math.min(w, h * 0.9);
      return Stack(
        children: [
          for (var i = 0; i < _stickers.length; i++)
            Positioned(
              left: _stickers[i].$2 * w - unit * _stickers[i].$4 / 2 + 10,
              top: _stickers[i].$3 * h,
              child: StaggerIn(
                index: i,
                step: const Duration(milliseconds: 110),
                delay: const Duration(milliseconds: 150),
                offset: const Offset(0, 0.6),
                fromScale: 0.3,
                duration: const Duration(milliseconds: 650),
                child: Bob(
                  phase: i / _stickers.length,
                  amplitude: 5,
                  rotate: 0.03,
                  child: Transform.rotate(
                    angle: _stickers[i].$5,
                    child: _Card(
                      size: unit * _stickers[i].$4,
                      child: TraceItemArt(
                          item: traceItemById(_stickers[i].$1)),
                    ),
                  ),
                ),
              ),
            ),
          const Positioned(
              left: 18, top: 8, child: Bob(child: Emoji('🦇', size: 30))),
          const Positioned(
              right: 22,
              bottom: 6,
              child: Bob(phase: 0.5, child: Emoji('🎃', size: 30))),
        ],
      );
    });
  }
}

// ============================================================== page 2
class _FriendsPage extends StatefulWidget {
  const _FriendsPage();

  @override
  State<_FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<_FriendsPage> {
  late final PageController _c =
      PageController(viewportFraction: 0.46, initialPage: 1000);
  Timer? _auto;
  int _current = 1000;
  final List<DtTemplate> _pics = [
    for (var i = 0; i < kDtTemplates.length; i += 6) kDtTemplates[i]
  ];

  @override
  void initState() {
    super.initState();
    _auto = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (!mounted || !_c.hasClients) return;
      _c.nextPage(
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _auto?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Center(
          child: SizedBox(
            height: 220,
            child: PageView.builder(
              controller: _c,
              onPageChanged: (i) => setState(() => _current = i),
              itemBuilder: (context, i) {
                final sel = i == _current;
                return AnimatedScale(
                  scale: sel ? 1.0 : 0.82,
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutBack,
                  child: Center(
                    child: _Card(
                      size: 170,
                      border: sel ? AppColors.selectBlue : null,
                      child: DtTemplatePicture(
                          template: _pics[i % _pics.length]),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        // Little avatars floating around: people meeting.
        for (final (i, e) in const [(0, 0.12, 0.18), (1, 0.80, 0.14), (2, 0.18, 0.80), (3, 0.76, 0.82)].indexed)
          Positioned.fill(
            child: Align(
              alignment: Alignment(e.$2 * 2 - 1, e.$3 * 2 - 1),
              child: StaggerIn(
                index: i,
                delay: const Duration(milliseconds: 300),
                fromScale: 0.2,
                child: Bob(
                  phase: i * 0.25,
                  child: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: Color(0x22000000), blurRadius: 8)
                      ],
                    ),
                    child: Emoji(kAvatars[(i * 5 + 2) % kAvatars.length],
                        size: 30),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ============================================================== page 3
class _ChatPage extends StatefulWidget {
  const _ChatPage();

  @override
  State<_ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<_ChatPage> {
  int _stage = 0; // 1 bubble, 2 reply, 3 friend row, 4 tap, 5 added, 6 buddies
  final List<Timer> _timers = [];

  @override
  void initState() {
    super.initState();
    const at = [500, 1500, 2700, 3500, 4100, 4900];
    for (var i = 0; i < at.length; i++) {
      _timers.add(Timer(Duration(milliseconds: at[i]), () {
        if (mounted) setState(() => _stage = i + 1);
      }));
    }
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  Widget _bubble(String avatar, String name, String text) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 3))
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Emoji(avatar, size: 24),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  style: nunito(12,
                      weight: FontWeight.w800, color: AppColors.selectBlue)),
              Text(text, style: nunito(14, weight: FontWeight.w700)),
            ],
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chat_bubble_rounded,
              size: 16, color: Color(0xFF8FC3FF)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = AppScope.of(context);
    final friendRow = _stage >= 3;
    return Stack(
      alignment: Alignment.center,
      children: [
        // Picture with chat bubbles
        AnimatedOpacity(
          opacity: friendRow ? 0 : 1,
          duration: const Duration(milliseconds: 400),
          child: AnimatedScale(
            scale: friendRow ? 0.85 : 1,
            duration: const Duration(milliseconds: 400),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                _Card(
                  size: 230,
                  child: DtTemplatePicture(template: kDtTemplates[13]),
                ),
                Positioned(
                  top: -34,
                  left: -10,
                  child: PopIn(
                    show: _stage >= 1,
                    child: _bubble('👧', 'Mie', tr(context, 'chatHi')),
                  ),
                ),
                Positioned(
                  bottom: -26,
                  right: -10,
                  child: PopIn(
                    show: _stage >= 2,
                    child: _bubble(
                        kAvatars[me.avatarIndex % kAvatars.length],
                        tr(context, 'you'),
                        tr(context, 'chatOk')),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Friend row: add buddy
        AnimatedSlide(
          offset: friendRow ? Offset.zero : const Offset(0, 0.6),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutBack,
          child: AnimatedOpacity(
            opacity: friendRow ? 1 : 0,
            duration: const Duration(milliseconds: 300),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    height: 64,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x22000000),
                            blurRadius: 12,
                            offset: Offset(0, 4))
                      ],
                    ),
                    child: Row(
                      children: [
                        const Emoji('👧', size: 34),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text('Mie',
                                style: nunito(17, weight: FontWeight.w800))),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          transitionBuilder: (c, a) =>
                              ScaleTransition(scale: a, child: c),
                          child: _stage >= 6
                              ? _tag('🎉 ${tr(context, 'buddiesTag')}',
                                  const Color(0xFFFFF4C7),
                                  const Color(0xFFC79A00),
                                  key: const ValueKey('b'))
                              : _stage >= 5
                                  ? _tag('✓ ${tr(context, 'addedTag')}',
                                      const Color(0xFFEAF5FF),
                                      AppColors.selectBlue,
                                      key: const ValueKey('a'))
                                  : Container(
                                      key: const ValueKey('p'),
                                      width: 44,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEAF5FF),
                                        borderRadius:
                                            BorderRadius.circular(16),
                                      ),
                                      child: const Icon(
                                          Icons.person_add_alt_1_rounded,
                                          size: 18,
                                          color: AppColors.selectBlue),
                                    ),
                        ),
                      ],
                    ),
                  ),
                  // Finger tapping "add"
                  Positioned(
                    right: -4,
                    top: 26,
                    child: AnimatedOpacity(
                      opacity: _stage == 3 || _stage == 4 ? 1 : 0,
                      duration: const Duration(milliseconds: 250),
                      child: AnimatedScale(
                        scale: _stage == 4 ? 0.8 : 1,
                        duration: const Duration(milliseconds: 180),
                        child: const Emoji('👆', size: 44),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const Positioned(
            right: 24, top: 12, child: Bob(child: Emoji('🦇', size: 28))),
        const Positioned(
            left: 24,
            bottom: 8,
            child: Bob(phase: 0.4, child: Emoji('🎃', size: 26))),
      ],
    );
  }

  Widget _tag(String text, Color bg, Color fg, {Key? key}) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(text, style: nunito(13, weight: FontWeight.w800, color: fg)),
    );
  }
}
