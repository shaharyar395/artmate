import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

import '../core/app_state.dart';
import '../core/daily.dart';
import '../core/dt_catalog.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../widgets/avatar.dart';
import '../widgets/common.dart';
import '../battle/battle_service.dart';
import '../widgets/trace_item_art.dart';
import 'global_lobby_screen.dart';
import 'lobby_screen.dart';
import 'premium_screen.dart';
import 'profile_screen.dart';
import 'request_lesson_screen.dart';
import 'trace_preview_screen.dart';
import 'dt/dt_game_screen.dart';
import 'dt/dt_lobby_screen.dart';
import 'dt/dt_start.dart';
import 'dt/join_room_screen.dart';

/// Draw Together, same layout as the reference app: category chips at the
/// top (Popular, Cartoon, Anime, World Cup, Seasonal, Animal, Food, K-Pop,
/// Plant), a grid of 2-player pictures, and two floating buttons at the
/// bottom: Random Match and Join Room.
class DrawTogetherScreen extends StatefulWidget {
  const DrawTogetherScreen({super.key, this.home = false});

  /// Shown as the Home tab: top bar (avatar, Global, streak, coins),
  /// Lesson of the day, and no back button.
  final bool home;

  /// "Draw Again" on a result page: reopen the pop-up for this picture.
  static final ValueNotifier<DtTemplate?> replay = ValueNotifier(null);

  @override
  State<DrawTogetherScreen> createState() => _DrawTogetherScreenState();
}

class _DrawTogetherScreenState extends State<DrawTogetherScreen> {
  void _onReplay() {
    final t = DrawTogetherScreen.replay.value;
    if (t == null || !mounted) return;
    DrawTogetherScreen.replay.value = null;
    if (widget.home) LobbyScreen.tab.value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Back on this page, then the Quick Match / Invite Friend pop-up.
      final route = ModalRoute.of(context);
      Navigator.of(context).popUntil((r) => r == route);
      _play(t);
    });
  }

  String _category = 'popular';
  final ScrollController _grid = ScrollController();
  final ScrollController _chips = ScrollController();
  bool _loading = true;

  /// Buttons shrink to round icons while the grid scrolls down.
  bool _compact = false;

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    var c = _compact;
    if (n is UserScrollNotification) {
      if (n.direction == ScrollDirection.reverse && n.metrics.pixels > 60) {
        c = true;
      } else if (n.direction == ScrollDirection.forward) {
        c = false;
      }
    }
    if (n.metrics.pixels <= 20) c = false;
    if (c != _compact) setState(() => _compact = c);
    return false;
  }

  @override
  void initState() {
    super.initState();
    DrawTogetherScreen.replay.value = null; // nothing left from before
    DrawTogetherScreen.replay.addListener(_onReplay);
    // Short skeleton while the pictures "load", like the reference app.
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  void dispose() {
    DrawTogetherScreen.replay.removeListener(_onReplay);
    _grid.dispose();
    _chips.dispose();
    super.dispose();
  }

  /// Card pop-up: Quick Match (find a buddy for this picture) or Invite
  /// Friend (Lobby with a room code).
  Future<void> _play(DtTemplate t) async {
    final mode = await showDtStartDialog(context, t);
    if (mode == null || !mounted) return;
    final result = await Navigator.of(context).push(fadeRoute(
        mode == DtStartMode.quick
            ? DtGameScreen(template: t)
            : DtLobbyScreen(template: t)));
    if (result == 'noPlayer' && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(matchFailText(context, 'noPlayerFound'))),
      );
    }
  }

  /// Random Match: straight into a search with anyone online.
  Future<void> _randomMatch() async {
    if (kDtTemplates.isEmpty) return;
    final t = kDtTemplates[math.Random().nextInt(kDtTemplates.length)];
    final result = await Navigator.of(context)
        .push(fadeRoute(DtGameScreen(template: t, quick: true)));
    if (result == 'noPlayer' && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(matchFailText(context, 'noPlayerFound'))),
      );
    }
  }

  void _joinRoom() {
    Navigator.of(context).push(slideRoute(const JoinRoomScreen()));
  }

  void _selectCategory(String id, GlobalKey chipKey) {
    if (id == _category) return;
    setState(() => _category = id);
    if (_grid.hasClients) _grid.jumpTo(0);
    // Keep the selected chip in view.
    final ctx = chipKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          alignment: 0.5,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut);
    }
  }

  void _openLesson() {
    Navigator.of(context)
        .push(slideRoute(TracePreviewScreen(item: lessonOfTheDay())));
  }

  void _requestContent() {
    Navigator.of(context).push(slideRoute(const RequestLessonScreen()));
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context); // rebuild on language change
    final items = dtTemplatesFor(_category);
    final showLesson = widget.home && _category == 'popular';
    return Scaffold(
      backgroundColor: widget.home ? AppColors.pageBg : Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // ------------------------------------------------ title
            if (widget.home)
              const _HomeTopBar()
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                  children: [
                    const BackCircle(),
                    Expanded(
                      child: Center(
                        heightFactor: 1,
                        child: OutlinedText(tr(context, 'drawTogether'),
                            size: 30,
                            fill: AppColors.titleBlue,
                            stroke: Colors.white,
                            strokeWidth: 5),
                      ),
                    ),
                    const SizedBox(width: 38),
                  ],
                ),
              ),
            // ------------------------------------------------ chips
            SizedBox(
              height: 50,
              child: _loading
                  ? const _ChipSkeleton()
                  : _CategoryChips(
                      controller: _chips,
                      selected: _category,
                      onSelected: _selectCategory,
                    ),
            ),
            // ------------------------------------------------ grid + buttons
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _loading
                        ? const _GridSkeleton()
                        : NotificationListener<ScrollNotification>(
                            onNotification: _onScroll,
                            child: CustomScrollView(
                              controller: _grid,
                              slivers: [
                                if (showLesson)
                                  SliverPadding(
                                    padding: const EdgeInsets.fromLTRB(
                                        18, 8, 18, 6),
                                    sliver: SliverToBoxAdapter(
                                      child:
                                          _LessonOfDayCard(onTap: _openLesson),
                                    ),
                                  ),
                                SliverPadding(
                                  padding: EdgeInsets.fromLTRB(18, 10, 18,
                                      110 + (widget.home ? LobbyScreen.navSpace : 0)),
                                  sliver: SliverGrid(
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisSpacing: 20,
                                      crossAxisSpacing: 20,
                                      childAspectRatio: 1,
                                    ),
                                    delegate: SliverChildBuilderDelegate(
                                      (context, i) => i == items.length
                                          ? _RequestContentTile(
                                              onTap: _requestContent)
                                          : _TemplateTile(
                                              template: items[i],
                                              onTap: () => _play(items[i]),
                                            ),
                                      childCount: items.length + 1,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16 +
                        (widget.home
                            ? LobbyScreen.navSpace
                            : MediaQuery.of(context).padding.bottom),
                    child: _FloatingButtons(
                      compact: _compact,
                      onRandom: _randomMatch,
                      onJoin: _joinRoom,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ================================================================ home
class _HomeTopBar extends StatelessWidget {
  const _HomeTopBar();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Row(
        children: [
          Pressable(
            onTap: () =>
                Navigator.of(context).push(fadeRoute(const ProfileScreen())),
            child: const MyAvatar(size: 44),
          ),
          const Spacer(),
          // Global Lobby
          Pressable(
            onTap: () => Navigator.of(context)
                .push(slideRoute(const GlobalLobbyScreen())),
            child: Container(
              height: 38,
              padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFF2EC4B6), Color(0xFF3A9BFD)]),
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x332EC4B6),
                      blurRadius: 8,
                      offset: Offset(0, 3)),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                        color: Colors.white24, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: const Icon(Icons.public_rounded,
                        color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 6),
                  Text(tr(context, 'global'),
                      style: nunito(15,
                          weight: FontWeight.w900, color: Colors.white)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Streak
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFFFE0C2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Emoji('🔥', size: 18),
                const SizedBox(width: 4),
                Text('${s.streakDays}',
                    style: nunito(15,
                        weight: FontWeight.w900, color: AppColors.flame)),
              ],
            ),
          ),
          const Spacer(),
          // Coins / Premium
          Pressable(
            onTap: () => Navigator.of(context)
                .push(slideRoute(const PremiumScreen())),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [AppColors.premiumA, AppColors.premiumB],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                border: Border.all(color: const Color(0xFFFFE1A3), width: 2),
              ),
              alignment: Alignment.center,
              child: const Emoji('👑', size: 22),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Lesson of the day": a Trace Art picture that changes at midnight and
/// gives +100 coins once.
class _LessonOfDayCard extends StatefulWidget {
  const _LessonOfDayCard({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_LessonOfDayCard> createState() => _LessonOfDayCardState();
}

class _LessonOfDayCardState extends State<_LessonOfDayCard> {
  late Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final item = lessonOfTheDay();
    final done = s.lessonOfDayDone == s.todayKey;
    return Pressable(
      onTap: widget.onTap,
      child: Container(
        height: 118,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            colors: [Color(0xFFFFF1E3), Color(0xFFE5F6FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: const Color(0xFFFFD9B3), width: 1.4),
          boxShadow: const [
            BoxShadow(
                color: Color(0x1AFF7A59), blurRadius: 10, offset: Offset(0, 4)),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
        child: Row(
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: SizedBox(
                  width: 80, height: 80, child: TraceItemArt(item: item)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.schedule_rounded,
                            size: 13, color: AppColors.sub),
                        const SizedBox(width: 3),
                        Text(hhmmss(untilMidnight()),
                            style: nunito(12,
                                weight: FontWeight.w800,
                                color: AppColors.sub)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(tr(context, 'lessonOfDay'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: nunito(17,
                          weight: FontWeight.w900, color: AppColors.coral)),
                  Text(tr(context, done ? 'lessonDayDone' : 'drawNowToEarn'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: nunito(12.5,
                          weight: FontWeight.w600, color: AppColors.sub)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const _Coin(size: 16),
                      const SizedBox(width: 4),
                      Text('+100 ${tr(context, 'coinsWord')}',
                          style: nunito(14,
                              weight: FontWeight.w900,
                              color: done
                                  ? AppColors.sub
                                  : const Color(0xFFE09A00))),
                      if (done) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.check_circle_rounded,
                            size: 16, color: AppColors.switchGreen),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.play_circle_fill_rounded,
                size: 36, color: AppColors.coral),
          ],
        ),
      ),
    );
  }
}

class _Coin extends StatelessWidget {
  const _Coin({this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.coin,
        border: Border.all(color: const Color(0xFFFFE08A), width: size * 0.12),
      ),
    );
  }
}

/// Dashed "+ Request content" tile at the end of every category.
class _RequestContentTile extends StatelessWidget {
  const _RequestContentTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: CustomPaint(
        painter: DashedRectPainter(
            color: AppColors.teal.withOpacity(0.8), radius: 14),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.tealSoft.withOpacity(0.45),
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add_rounded, size: 44, color: AppColors.teal),
              const SizedBox(height: 4),
              Text(tr(context, 'requestContent'),
                  textAlign: TextAlign.center,
                  style: nunito(13,
                      weight: FontWeight.w800, color: AppColors.teal)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dashed rounded border.
class DashedRectPainter extends CustomPainter {
  DashedRectPainter({required this.color, this.radius = 12});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, Radius.circular(radius)));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + 7, m.length)), p);
        d += 12;
      }
    }
  }

  @override
  bool shouldRepaint(covariant DashedRectPainter old) => old.color != color;
}

/// Random Match + Join Room. While scrolling down they shrink to two round
/// buttons at the right so more pictures are visible.
class _FloatingButtons extends StatelessWidget {
  const _FloatingButtons({
    required this.compact,
    required this.onRandom,
    required this.onJoin,
  });
  final bool compact;
  final VoidCallback onRandom;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const gap = 12.0;
      const round = 52.0;
      final full = c.maxWidth;
      final randomW = compact ? round : (full - gap) * 0.6;
      final joinW = compact ? round : (full - gap) * 0.4;
      return SizedBox(
        height: 52,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              width: randomW,
              child: _PillButton(
                color: const Color(0xFF1677FF),
                shadow: const Color(0xFF0B5AD1),
                icon: Icons.casino_rounded,
                label: compact ? null : tr(context, 'randomMatch'),
                onTap: onRandom,
              ),
            ),
            const SizedBox(width: gap),
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              width: joinW,
              child: _PillButton(
                color: const Color(0xFF22C55E),
                shadow: const Color(0xFF179A47),
                icon: Icons.login_rounded,
                label: compact ? null : tr(context, 'joinRoom'),
                onTap: onJoin,
              ),
            ),
          ],
        ),
      );
    });
  }
}

// ================================================================ widgets
class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.color,
    required this.shadow,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final Color color;
  final Color shadow;
  final IconData icon;
  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(25),
          boxShadow: [
            BoxShadow(color: shadow, offset: const Offset(0, 3)),
            const BoxShadow(
                color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 5)),
          ],
        ),
        padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: label == null ? 24 : 20),
            if (label != null) ...[
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label!,
                      maxLines: 1,
                      style: nunito(16,
                          weight: FontWeight.w800, color: Colors.white)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryChips extends StatefulWidget {
  const _CategoryChips({
    required this.controller,
    required this.selected,
    required this.onSelected,
  });
  final ScrollController controller;
  final String selected;
  final void Function(String id, GlobalKey key) onSelected;

  @override
  State<_CategoryChips> createState() => _CategoryChipsState();
}

class _CategoryChipsState extends State<_CategoryChips> {
  final Map<String, GlobalKey> _keys = {
    for (final c in kDtCategories) c.id: GlobalKey(),
  };

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      controller: widget.controller,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
      itemCount: kDtCategories.length,
      separatorBuilder: (_, __) => const SizedBox(width: 10),
      itemBuilder: (context, i) {
        final c = kDtCategories[i];
        final sel = c.id == widget.selected;
        return GestureDetector(
          key: _keys[c.id],
          onTap: () {
            AppScope.read(context).tap();
            widget.onSelected(c.id, _keys[c.id]!);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              gradient: sel
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFC4E1FF), Color(0xFFA3CDFB)],
                    )
                  : null,
              color: sel ? null : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: sel ? const Color(0xFFA3CDFB) : const Color(0xFFE3E6EA),
                  width: 1.3),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (c.emoji != null) ...[
                  Emoji(c.emoji!, size: 18),
                  const SizedBox(width: 4),
                ] else if (sel) ...[
                  const Icon(Icons.auto_awesome_rounded,
                      size: 16, color: Colors.white),
                  const SizedBox(width: 4),
                ],
                Text(tr(context, c.key),
                    style: nunito(14,
                        weight: FontWeight.w700,
                        color: sel ? Colors.white : AppColors.selectBlue)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TemplateTile extends StatelessWidget {
  const _TemplateTile({required this.template, required this.onTap});
  final DtTemplate template;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFEDEFF2), width: 1.2),
          boxShadow: const [
            BoxShadow(
                color: Color(0x248FA3B8), offset: Offset(0, 4), blurRadius: 8),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: ArtSlot(
                    asset: 'tpl_${template.id}.png',
                    fallback: DtTemplatePicture(template: template),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDDEBFF),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.group_rounded,
                          size: 13, color: Color(0xFF3A8EF0)),
                      const SizedBox(width: 3),
                      Text('2',
                          style: nunito(12,
                              weight: FontWeight.w800,
                              color: const Color(0xFF3A8EF0))),
                    ],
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

class _ChipSkeleton extends StatelessWidget {
  const _ChipSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
      children: [
        for (final w in [70.0, 56.0, 56.0, 56.0, 56.0])
          Container(
            width: w,
            margin: const EdgeInsets.only(right: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F2F4),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
      ],
    );
  }
}

class _GridSkeleton extends StatelessWidget {
  const _GridSkeleton();

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
      crossAxisCount: 2,
      mainAxisSpacing: 20,
      crossAxisSpacing: 20,
      children: [
        for (var i = 0; i < 6; i++)
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF0F2F4),
              borderRadius: BorderRadius.circular(14),
            ),
          ),
      ],
    );
  }
}
