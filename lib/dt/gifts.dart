import 'dart:math' as math;

import 'package:flutter/material.dart';

/// What a gift does when it arrives.
enum GiftKind { gift, effect, frame }

/// Something you can send to your drawing partner with coins.
class GiftItem {
  const GiftItem(this.id, this.kind, this.emoji, this.price,
      {this.colors = const []});
  final String id;
  final GiftKind kind;
  final String emoji;
  final int price;

  /// Frame ring colours (frames only).
  final List<Color> colors;

  /// Translation key of the name.
  String get nameKey => 'g_$id';
}

/// Our own gifts, effects and frames (names in strings.dart as g_<id>).
const List<GiftItem> kGifts = [
  // Gifts: a big sticker pops over the canvas.
  GiftItem('heart', GiftKind.gift, '💖', 100),
  GiftItem('pencil', GiftKind.gift, '✏️', 200),
  GiftItem('balloon', GiftKind.gift, '🎈', 350),
  GiftItem('chick', GiftKind.gift, '🐣', 500),
  GiftItem('rainbowcake', GiftKind.gift, '🎂', 700),
  GiftItem('fish', GiftKind.gift, '🐠', 950),
  GiftItem('trophy', GiftKind.gift, '🏆', 1200),
  GiftItem('star', GiftKind.gift, '🌟', 1500),
  GiftItem('dragon', GiftKind.gift, '🐉', 1800),
  // Effects: a short animation over the whole canvas.
  GiftItem('fx_rainbow', GiftKind.effect, '🌈', 200),
  GiftItem('fx_sparkle', GiftKind.effect, '✨', 400),
  GiftItem('fx_bubbles', GiftKind.effect, '💧', 600),
  GiftItem('fx_confetti', GiftKind.effect, '🎊', 800),
  GiftItem('fx_hearts', GiftKind.effect, '💕', 1000),
  GiftItem('fx_fireworks', GiftKind.effect, '🎆', 1200),
  GiftItem('fx_petals', GiftKind.effect, '🌸', 1500),
  // Frames: the partner keeps the frame and can wear it.
  GiftItem('fr_ocean', GiftKind.frame, '🌊', 400,
      colors: [Color(0xFF2EC4FF), Color(0xFF1D6FE0), Color(0xFF7FE7FF)]),
  GiftItem('fr_sunny', GiftKind.frame, '☀️', 400,
      colors: [Color(0xFFFFD43B), Color(0xFFFF9F1C), Color(0xFFFFE89A)]),
  GiftItem('fr_candy', GiftKind.frame, '🍬', 600,
      colors: [Color(0xFFFF8FB1), Color(0xFFB57CFF), Color(0xFFFFD1E3)]),
  GiftItem('fr_mint', GiftKind.frame, '🍃', 800,
      colors: [Color(0xFF34D399), Color(0xFF14B8A6), Color(0xFFB7F7DD)]),
  GiftItem('fr_galaxy', GiftKind.frame, '🌌', 1000,
      colors: [Color(0xFF6D28D9), Color(0xFF1E3A8A), Color(0xFFDB2777)]),
  GiftItem('fr_rainbow', GiftKind.frame, '🌈', 1500, colors: [
    Color(0xFFFF5A5F),
    Color(0xFFFFB400),
    Color(0xFF34D399),
    Color(0xFF3A9BFD),
    Color(0xFFB57CFF),
  ]),
  GiftItem('fr_gold', GiftKind.frame, '👑', 3000,
      colors: [Color(0xFFFFD700), Color(0xFFFFA500), Color(0xFFFFF3B0)]),
];

GiftItem? giftById(String id) {
  for (final g in kGifts) {
    if (g.id == id) return g;
  }
  return null;
}

/// Ring colours of a frame id (null for the leaf frame / unknown ids).
List<Color>? frameColors(String? id) {
  if (id == null) return null;
  final g = giftById(id);
  return g == null || g.kind != GiftKind.frame ? null : g.colors;
}

/// A gradient ring frame with little dots (frames sent as gifts).
class RingFramePainter extends CustomPainter {
  RingFramePainter(this.colors, {this.turn = 0});
  final List<Color> colors;
  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final w = r * 0.14;
    final rect = Rect.fromCircle(center: c, radius: r - w / 2 - 1);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..shader = SweepGradient(
          colors: [...colors, colors.first],
          transform: GradientRotation(turn * math.pi * 2),
        ).createShader(rect),
    );
    final dot = Paint()..color = Colors.white.withOpacity(0.9);
    for (var i = 0; i < 8; i++) {
      final a = turn * math.pi * 2 + i * math.pi / 4;
      canvas.drawCircle(
          c + Offset(math.cos(a), math.sin(a)) * (r - w / 2 - 1), w * 0.18, dot);
    }
  }

  @override
  bool shouldRepaint(covariant RingFramePainter old) =>
      old.turn != turn || old.colors != colors;
}

/// Plays a received / sent gift over the canvas, then calls [onDone].
class GiftShow extends StatefulWidget {
  const GiftShow({
    super.key,
    required this.gift,
    required this.avatarEmoji,
    required this.onDone,
  });
  final GiftItem gift;

  /// Avatar of the person who receives it (shown inside a frame gift).
  final String avatarEmoji;
  final VoidCallback onDone;

  @override
  State<GiftShow> createState() => _GiftShowState();
}

class _GiftShowState extends State<GiftShow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2800))
    ..forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  final math.Random _r = math.Random();
  late final List<_Particle> _parts = List.generate(36, (_) => _Particle(_r));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.gift;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          final fade = t < 0.85 ? 1.0 : (1 - (t - 0.85) / 0.15);
          return Opacity(
            opacity: fade.clamp(0.0, 1.0),
            child: switch (g.kind) {
              GiftKind.effect => CustomPaint(
                  size: Size.infinite,
                  painter: _EffectPainter(g.id, t, _parts),
                ),
              GiftKind.gift => _popGift(g, t),
              GiftKind.frame => _popFrame(g, t),
            },
          );
        },
      ),
    );
  }

  Widget _popGift(GiftItem g, double t) {
    final pop = Curves.elasticOut.transform((t / 0.4).clamp(0.0, 1.0));
    return Container(
      color: Colors.black.withOpacity(0.25 * (1 - t)),
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (var i = 0; i < 10; i++)
            Transform.translate(
              offset: Offset(math.cos(i * math.pi / 5), math.sin(i * math.pi / 5)) *
                  (40 + 160 * t),
              child: Opacity(
                opacity: (1 - t).clamp(0.0, 1.0),
                child: Text(g.emoji, style: const TextStyle(fontSize: 26)),
              ),
            ),
          Transform.rotate(
            angle: t * math.pi * 2,
            child: Container(
              width: 210 * pop,
              height: 210 * pop,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  Color(0x99FFF3B0),
                  Color(0x00FFF3B0),
                ]),
              ),
            ),
          ),
          Transform.scale(
            scale: pop,
            child: Text(g.emoji, style: const TextStyle(fontSize: 110)),
          ),
        ],
      ),
    );
  }

  Widget _popFrame(GiftItem g, double t) {
    final pop = Curves.elasticOut.transform((t / 0.45).clamp(0.0, 1.0));
    return Container(
      color: Colors.black.withOpacity(0.3 * (1 - t)),
      alignment: Alignment.center,
      child: Transform.scale(
        scale: pop,
        child: SizedBox(
          width: 190,
          height: 190,
          child: CustomPaint(
            painter: RingFramePainter(g.colors, turn: t),
            child: Center(
              child: Container(
                width: 140,
                height: 140,
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text(widget.avatarEmoji,
                    style: const TextStyle(fontSize: 86)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Particle {
  _Particle(math.Random r)
      : x = r.nextDouble(),
        y = r.nextDouble(),
        speed = 0.5 + r.nextDouble(),
        size = 0.5 + r.nextDouble(),
        phase = r.nextDouble(),
        hue = r.nextDouble() * 360;
  final double x, y, speed, size, phase, hue;
}

class _EffectPainter extends CustomPainter {
  _EffectPainter(this.id, this.t, this.parts);
  final String id;
  final double t;
  final List<_Particle> parts;

  void _emoji(Canvas canvas, String e, Offset at, double size) {
    final tp = TextPainter(
        text: TextSpan(text: e, style: TextStyle(fontSize: size)),
        textDirection: TextDirection.ltr)
      ..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size s) {
    switch (id) {
      case 'fx_rainbow':
        const cols = [
          Color(0xFFFF5A5F),
          Color(0xFFFFB400),
          Color(0xFFFFE14D),
          Color(0xFF34D399),
          Color(0xFF3A9BFD),
          Color(0xFFB57CFF),
        ];
        final sweep = math.pi * (t / 0.5).clamp(0.0, 1.0);
        for (var i = 0; i < cols.length; i++) {
          final r = s.width * 0.45 - i * 14;
          canvas.drawArc(
              Rect.fromCircle(
                  center: Offset(s.width / 2, s.height * 0.62), radius: r),
              math.pi,
              sweep,
              false,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 14
                ..strokeCap = StrokeCap.round
                ..color = cols[i].withOpacity(0.85));
        }
      case 'fx_sparkle':
        for (final p in parts) {
          final tw = (math.sin((t * 6 + p.phase) * math.pi * 2) + 1) / 2;
          _emoji(canvas, '✨', Offset(p.x * s.width, p.y * s.height),
              14 + 18 * p.size * tw);
        }
      case 'fx_bubbles':
        for (final p in parts) {
          final y = s.height * (1.1 - ((t * p.speed + p.phase) % 1.2));
          final c = Offset(p.x * s.width + math.sin(t * 8 + p.phase * 6) * 12, y);
          final r = 8 + 16 * p.size;
          canvas.drawCircle(
              c,
              r,
              Paint()
                ..color = const Color(0x5590E0FF)
                ..style = PaintingStyle.fill);
          canvas.drawCircle(
              c,
              r,
              Paint()
                ..color = const Color(0xAAFFFFFF)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2);
        }
      case 'fx_confetti':
        for (final p in parts) {
          final y = s.height * ((t * p.speed * 1.4 + p.phase * 0.3) - 0.2);
          canvas.save();
          canvas.translate(
              p.x * s.width + math.sin(t * 10 + p.phase * 6) * 16, y);
          canvas.rotate(t * 12 * p.speed);
          canvas.drawRect(
              const Rect.fromLTWH(-5, -3, 10, 6),
              Paint()
                ..color =
                    HSVColor.fromAHSV(1, p.hue, 0.7, 1).toColor());
          canvas.restore();
        }
      case 'fx_hearts':
        for (final p in parts.take(20)) {
          final y = s.height * (1.1 - ((t * p.speed + p.phase * 0.4) % 1.3));
          _emoji(canvas, p.size > 1 ? '💕' : '💖',
              Offset(p.x * s.width + math.sin(t * 6 + p.phase * 5) * 14, y),
              18 + 14 * p.size);
        }
      case 'fx_fireworks':
        for (var b = 0; b < 4; b++) {
          final p = parts[b];
          final local = ((t - b * 0.15) / 0.5).clamp(0.0, 1.0);
          if (local <= 0) continue;
          final centre = Offset(s.width * (0.2 + 0.6 * p.x),
              s.height * (0.2 + 0.4 * p.y));
          final col = HSVColor.fromAHSV(1, p.hue, 0.8, 1).toColor();
          for (var i = 0; i < 14; i++) {
            final a = i * math.pi * 2 / 14;
            final d = 90 * Curves.easeOut.transform(local);
            canvas.drawCircle(
                centre + Offset(math.cos(a), math.sin(a)) * d,
                3.5 * (1 - local) + 1,
                Paint()..color = col.withOpacity(1 - local * 0.7));
          }
        }
      default: // petals
        for (final p in parts) {
          final y = s.height * ((t * p.speed + p.phase * 0.4) - 0.2);
          _emoji(canvas, '🌸',
              Offset(p.x * s.width + math.sin(t * 5 + p.phase * 6) * 20, y),
              14 + 12 * p.size);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _EffectPainter old) => old.t != t;
}
