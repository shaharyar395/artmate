import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/sound.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../widgets/anim.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import '../lobby_screen.dart';

/// End of onboarding, like the reference app:
/// 1. a spark grows into a ring and bursts into a green flame: "1 day
///    streak — Here's a welcome gift" → Open Gift;
/// 2. the gift shakes and opens: "Here's what you got!" 1,000 Coins,
///    3 Freezes, New frame, "Your first goal: 3 days" → Set my goal;
/// 3. the week with today ticked and a chest on the goal day,
///    "Goal set: 3 days 🔥" → Let's draw (Lobby).
class StreakGiftScreen extends StatefulWidget {
  const StreakGiftScreen({super.key});

  @override
  State<StreakGiftScreen> createState() => _StreakGiftScreenState();
}

class _StreakGiftScreenState extends State<StreakGiftScreen>
    with TickerProviderStateMixin {
  int _phase = 0; // 0 streak, 1 gift, 2 calendar
  int _goal = 3;

  // Phase 0: ignite (spark → ring → flame), then texts.
  late final AnimationController _ignite = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1700))
    ..forward();
  late final AnimationController _flicker = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat(reverse: true);
  // Phase 1: gift shake, then open.
  late final AnimationController _gift = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500));
  bool _opened = false;
  bool _goalToast = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) Sound.instance.play(Sfx.praise);
    });
  }

  @override
  void dispose() {
    _ignite.dispose();
    _flicker.dispose();
    _gift.dispose();
    super.dispose();
  }

  Future<void> _openGift() async {
    setState(() => _phase = 1);
    await _gift.forward(from: 0);
    if (!mounted) return;
    Sound.instance.play(Sfx.finish);
    setState(() => _opened = true);
  }

  void _setGoal() {
    final s = AppScope.read(context);
    s.claimWelcomeGift();
    s.setGoalDays(_goal);
    s.touchStreak();
    setState(() => _phase = 2);
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      Sound.instance.play(Sfx.select);
      setState(() => _goalToast = true);
    });
  }

  void _letsDraw() {
    final s = AppScope.read(context);
    s.completeOnboarding();
    Navigator.of(context)
        .pushAndRemoveUntil(fadeRoute(const LobbyScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    final String label;
    final VoidCallback action;
    switch (_phase) {
      case 0:
        label = tr(context, 'openGift');
        action = _openGift;
      case 1:
        label = tr(context, 'setGoal');
        action = _setGoal;
      default:
        label = tr(context, 'letsDrawShort');
        action = _letsDraw;
    }
    // Read inside the AnimatedBuilder so the button appears once the
    // ignition animation finishes.
    bool buttonVisible() => _phase == 0
        ? _ignite.isCompleted || _ignite.value > 0.95
        : _phase == 1
            ? _opened
            : true;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 450),
                  transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: ScaleTransition(
                          scale: Tween(begin: 0.94, end: 1.0).animate(a),
                          child: c)),
                  child: switch (_phase) {
                    0 => _streakView(key: const ValueKey(0)),
                    1 => _giftView(key: const ValueKey(1)),
                    _ => _calendarView(key: const ValueKey(2)),
                  },
                ),
              ),
              AnimatedBuilder(
                animation: _ignite,
                builder: (_, __) => AnimatedOpacity(
                  opacity: buttonVisible() ? 1 : 0,
                  duration: const Duration(milliseconds: 300),
                  child: IgnorePointer(
                    ignoring: !buttonVisible(),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                      child: PrimaryButton(label: label, onPressed: action),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ phase 0
  Widget _streakView({Key? key}) {
    return AnimatedBuilder(
      key: key,
      animation: Listenable.merge([_ignite, _flicker]),
      builder: (_, __) {
        final t = _ignite.value;
        final textT = ((t - 0.8) / 0.2).clamp(0.0, 1.0);
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 220,
              height: 220,
              child: CustomPaint(
                painter: _IgnitePainter(t: t, flicker: _flicker.value),
              ),
            ),
            const SizedBox(height: 8),
            Opacity(
              opacity: textT,
              child: Transform.scale(
                scale: 0.6 + 0.4 * Curves.elasticOut.transform(textT),
                child: Text('1',
                    style: nunito(84,
                        weight: FontWeight.w900,
                        color: const Color(0xFFFF8A1F))),
              ),
            ),
            Opacity(
              opacity: textT,
              child: Text(tr(context, 'dayStreak'),
                  style: nunito(28,
                      weight: FontWeight.w900,
                      color: const Color(0xFFFF8A1F))),
            ),
            const SizedBox(height: 6),
            Opacity(
              opacity: textT,
              child: Text(tr(context, 'welcomeGift'),
                  style: nunito(16,
                      weight: FontWeight.w600, color: AppColors.sub)),
            ),
          ],
        );
      },
    );
  }

  // ------------------------------------------------------------ phase 1
  Widget _giftView({Key? key}) {
    if (!_opened) {
      return AnimatedBuilder(
        key: key,
        animation: _gift,
        builder: (_, __) {
          final t = _gift.value;
          // drop in, shake harder and harder, then puff
          final drop = Curves.bounceOut.transform((t / 0.35).clamp(0.0, 1.0));
          final shake = t < 0.35
              ? 0.0
              : math.sin(t * 60) * 0.18 * ((t - 0.35) / 0.65);
          final puff = t > 0.88 ? 1 + (t - 0.88) * 3 : 1.0;
          return Center(
            child: Transform.translate(
              offset: Offset(0, -300 * (1 - drop)),
              child: Transform.rotate(
                angle: shake,
                child: Transform.scale(
                    scale: puff, child: const Emoji('🎁', size: 130)),
              ),
            ),
          );
        },
      );
    }
    return SingleChildScrollView(
      key: const ValueKey('opened'),
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
      child: Column(
        children: [
          StaggerIn(
            fromScale: 0.3,
            offset: Offset.zero,
            duration: const Duration(milliseconds: 700),
            child: SizedBox(
              height: 170,
              child: Stack(
                alignment: Alignment.center,
                children: const [
                  Positioned(left: 30, top: 10, child: Emoji('🎉', size: 46)),
                  Positioned(right: 26, top: 0, child: Emoji('🎈', size: 54)),
                  Emoji('🎁', size: 110),
                  Positioned(left: 60, bottom: 6, child: Emoji('🪙', size: 34)),
                  Positioned(right: 70, bottom: 0, child: Emoji('🪙', size: 40)),
                ],
              ),
            ),
          ),
          StaggerIn(
            index: 3,
            child: Text(tr(context, 'youGot'),
                style: nunito(24, weight: FontWeight.w900)),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              StaggerIn(
                  index: 5,
                  step: const Duration(milliseconds: 120),
                  fromScale: 0.2,
                  child: _reward(const Emoji('🪙', size: 40),
                      tr(context, 'coinsN', {'n': '1,000'}))),
              StaggerIn(
                  index: 6,
                  step: const Duration(milliseconds: 120),
                  fromScale: 0.2,
                  child: _reward(const Emoji('❄️', size: 40),
                      tr(context, 'freezesN', {'n': '3'}))),
              StaggerIn(
                  index: 7,
                  step: const Duration(milliseconds: 120),
                  fromScale: 0.2,
                  child: _reward(
                      const SizedBox(
                          width: 46,
                          height: 46,
                          child: CustomPaint(painter: _FrameIconPainter())),
                      tr(context, 'newFrame'))),
            ],
          ),
          const SizedBox(height: 22),
          StaggerIn(
            index: 9,
            step: const Duration(milliseconds: 120),
            child: GestureDetector(
              onTap: () {
                AppScope.read(context).tap(Sfx.toggle);
                setState(() => _goal = _goal == 3 ? 5 : (_goal == 5 ? 7 : 3));
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E8),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Emoji('🔥', size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(tr(context, 'firstGoal'),
                          style: nunito(15, weight: FontWeight.w800)),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      transitionBuilder: (c, a) =>
                          ScaleTransition(scale: a, child: c),
                      child: Text(tr(context, 'daysN', {'n': '$_goal'}),
                          key: ValueKey(_goal),
                          style: nunito(15,
                              weight: FontWeight.w800,
                              color: const Color(0xFFFF8A1F))),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.unfold_more_rounded,
                        size: 18, color: Color(0xFFFF8A1F)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reward(Widget icon, String label) {
    return SizedBox(
      width: 96,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 70,
                height: 70,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFF6F8FB),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: icon,
              ),
              const Positioned(
                right: -6,
                top: -6,
                child: Icon(Icons.check_circle_rounded,
                    color: AppColors.switchGreen, size: 22),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(label,
              textAlign: TextAlign.center,
              style: nunito(13, weight: FontWeight.w700)),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ phase 2
  Widget _calendarView({Key? key}) {
    final s = AppScope.of(context);
    final days = tr(context, 'weekdaysShort').split(',');
    final today = DateTime.now().weekday - 1; // 0 = Monday
    final chestDay = today + _goal - 1;
    return Stack(
      key: key,
      children: [
        Positioned(
          top: 8,
          right: 16,
          child: StaggerIn(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF5FF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text('❄️ ${s.freezes}',
                  style: nunito(14, weight: FontWeight.w800)),
            ),
          ),
        ),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _flicker,
                  builder: (_, __) => SizedBox(
                    width: 150,
                    height: 150,
                    child: CustomPaint(
                        painter:
                            _IgnitePainter(t: 1, flicker: _flicker.value)),
                  ),
                ),
                Text('${s.streakDays < 1 ? 1 : s.streakDays}',
                    style: nunito(72,
                        weight: FontWeight.w900,
                        color: const Color(0xFFFF8A1F))),
                Text(tr(context, 'dayStreak'),
                    style: nunito(26,
                        weight: FontWeight.w900,
                        color: const Color(0xFFFF8A1F))),
                const SizedBox(height: 18),
                // Week row
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7F0),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFFFE6D2)),
                  ),
                  child: Row(
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: StaggerIn(
                            index: i,
                            step: const Duration(milliseconds: 60),
                            fromScale: 0.3,
                            offset: Offset.zero,
                            child: Column(
                              children: [
                                SizedBox(
                                  height: 30,
                                  child: i == today
                                      ? Container(
                                          width: 26,
                                          height: 26,
                                          decoration: const BoxDecoration(
                                              color: Color(0xFFFF9A2E),
                                              shape: BoxShape.circle),
                                          child: const Icon(Icons.check_rounded,
                                              color: Colors.white, size: 18),
                                        )
                                      : i == chestDay
                                          ? const Emoji('🎁', size: 22)
                                          : Container(
                                              width: 22,
                                              height: 22,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                    color:
                                                        const Color(0xFFE2E4E8),
                                                    width: 2),
                                              ),
                                            ),
                                ),
                                const SizedBox(height: 4),
                                Text(i < days.length ? days[i] : '',
                                    style: nunito(11,
                                        weight: FontWeight.w700,
                                        color: i == today
                                            ? const Color(0xFFFF8A1F)
                                            : AppColors.sub)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                    tr(context, 'toChest', {
                      'n': '${(_goal - 1).clamp(1, 7)}'
                    }),
                    style: nunito(14,
                        weight: FontWeight.w600, color: AppColors.sub)),
                const SizedBox(height: 16),
                PopIn(
                  show: _goalToast,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x22000000),
                            blurRadius: 10,
                            offset: Offset(0, 3)),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_circle_rounded,
                            color: AppColors.switchGreen, size: 20),
                        const SizedBox(width: 6),
                        Text('${tr(context, 'goalSet', {'n': '$_goal'})} 🔥',
                            style: nunito(14,
                                weight: FontWeight.w800,
                                color: const Color(0xFF22A04E))),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ================================================================ painters
/// Spark → ring → green flame with flying sparks.
class _IgnitePainter extends CustomPainter {
  _IgnitePainter({required this.t, required this.flicker});
  final double t; // 0..1 ignition progress
  final double flicker; // 0..1 loop

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    const green = Color(0xFF8BD62E);

    // 1) spark grows (0 – 0.2)
    if (t < 0.25) {
      final k = (t / 0.2).clamp(0.0, 1.0);
      canvas.drawCircle(c + Offset(-r * 0.35 * (1 - k), r * 0.3 * (1 - k)),
          4 + 6 * k, Paint()..color = green);
    }
    // 2) ring draws itself (0.15 – 0.55)
    if (t > 0.15 && t < 0.62) {
      final k = ((t - 0.15) / 0.4).clamp(0.0, 1.0);
      final fade = t > 0.55 ? 1 - (t - 0.55) / 0.07 : 1.0;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * 0.42),
        -math.pi / 2,
        math.pi * 2 * k,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 9
          ..color = green.withOpacity(fade.clamp(0.0, 1.0)),
      );
    }
    // 3) flame bursts (0.5 – 1)
    if (t > 0.5) {
      final k = Curves.elasticOut.transform(((t - 0.5) / 0.5).clamp(0.0, 1.0));
      final glow = Paint()
        ..shader = RadialGradient(colors: [
          green.withOpacity(0.35),
          green.withOpacity(0),
        ]).createShader(Rect.fromCircle(center: c, radius: r));
      canvas.drawCircle(c, r * (0.9 + 0.05 * flicker), glow);

      final h = r * 1.25 * k * (0.97 + 0.06 * flicker);
      final w = r * 0.85 * k;
      final base = c + Offset(0, r * 0.55);
      Path flame(double hh, double ww, double sway) => Path()
        ..moveTo(base.dx, base.dy)
        ..cubicTo(base.dx - ww * 0.75, base.dy, base.dx - ww * 0.6,
            base.dy - hh * 0.55, base.dx - ww * 0.05 + sway, base.dy - hh)
        ..cubicTo(base.dx + ww * 0.15, base.dy - hh * 0.6, base.dx + ww * 0.45,
            base.dy - hh * 0.65, base.dx + ww * 0.4, base.dy - hh * 0.45)
        ..cubicTo(base.dx + ww * 0.75, base.dy - hh * 0.2, base.dx + ww * 0.6,
            base.dy, base.dx, base.dy)
        ..close();
      final sway = (flicker - 0.5) * r * 0.08;
      canvas.drawPath(
          flame(h, w, sway),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFB8F05A), Color(0xFF5DBB1E)],
            ).createShader(Rect.fromLTWH(base.dx - w, base.dy - h, w * 2, h)));
      canvas.drawPath(
          flame(h * 0.5, w * 0.5, -sway * 0.6),
          Paint()..color = const Color(0xFFD9FF9A).withOpacity(0.85));

      // sparks flying out
      final sparkT = ((t - 0.5) / 0.5).clamp(0.0, 1.0);
      if (sparkT < 1) {
        final p = Paint()..color = green.withOpacity(1 - sparkT);
        for (var i = 0; i < 10; i++) {
          final a = -math.pi / 2 + (i - 4.5) * 0.32;
          final d = r * (0.35 + 0.6 * sparkT);
          canvas.drawCircle(
              c + Offset(math.cos(a), math.sin(a)) * d, 3.5, p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _IgnitePainter old) =>
      old.t != t || old.flicker != flicker;
}

/// Small preview of the welcome frame (for the reward row).
class _FrameIconPainter extends CustomPainter {
  const _FrameIconPainter();

  @override
  void paint(Canvas canvas, Size size) => LeafFramePainter().paint(canvas, size);

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
