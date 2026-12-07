import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/catalog.dart';
import '../dt/gifts.dart';
import 'common.dart';

/// The player's own avatar: their photo if they picked one, otherwise the
/// emoji avatar, with the frame they wear around it.
class MyAvatar extends StatelessWidget {
  const MyAvatar({super.key, this.size = 48, this.showFrame = true});
  final double size;
  final bool showFrame;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return FramedAvatar(
      size: size,
      emoji: kAvatars[s.avatarIndex % kAvatars.length],
      photoPath: s.avatarPhotoPath,
      frame: showFrame ? s.frame : null,
    );
  }
}

/// Avatar (photo or emoji) inside an optional decorative frame.
class FramedAvatar extends StatelessWidget {
  const FramedAvatar({
    super.key,
    required this.size,
    required this.emoji,
    this.photoPath,
    this.frame,
    this.background = Colors.white,
  });
  final double size;
  final String emoji;
  final String? photoPath;
  final String? frame;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final path = photoPath;
    final hasPhoto = path != null && File(path).existsSync();
    final inner = frame != null ? size * 0.78 : size;
    final face = ClipOval(
      child: Container(
        width: inner,
        height: inner,
        color: background,
        alignment: Alignment.center,
        child: hasPhoto
            ? Image.file(File(path!), width: inner, height: inner, fit: BoxFit.cover)
            : Emoji(emoji, size: inner * 0.66),
      ),
    );
    if (frame == null) return SizedBox(width: size, height: size, child: Center(child: face));
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: frameColors(frame) != null
            ? RingFramePainter(frameColors(frame)!)
            : LeafFramePainter(),
        child: Center(child: face),
      ),
    );
  }
}

/// The welcome-gift frame: a blue→green ring with little leaves and stars.
class LeafFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final ringW = r * 0.13;
    final rect = Rect.fromCircle(center: c, radius: r - ringW / 2 - 1);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringW
        ..shader = const SweepGradient(colors: [
          Color(0xFF3A9BFD),
          Color(0xFF6FD3FF),
          Color(0xFF5ED36B),
          Color(0xFF2E9BF0),
          Color(0xFF3A9BFD),
        ]).createShader(rect),
    );
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withOpacity(0.7),
    );
    // Leaves at the bottom-left.
    final leaf = Paint()..color = const Color(0xFF4CC35A);
    for (var i = 0; i < 3; i++) {
      final a = math.pi * (0.62 + i * 0.09);
      final p = c + Offset(math.cos(a), math.sin(a)) * (r - ringW * 0.4);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(a + math.pi / 2);
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset.zero, width: ringW * 1.1, height: ringW * 2.0),
          leaf);
      canvas.restore();
    }
    // Sparkles at the top-right.
    final star = Paint()..color = const Color(0xFFFFD43B);
    for (final f in const [(-0.32, 0.9, 0.16), (-0.18, 1.02, 0.1)]) {
      final a = math.pi * f.$1;
      final p = c + Offset(math.cos(a), math.sin(a)) * r * f.$2;
      final s = r * f.$3;
      final path = Path()
        ..moveTo(p.dx, p.dy - s)
        ..quadraticBezierTo(p.dx, p.dy, p.dx + s, p.dy)
        ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + s)
        ..quadraticBezierTo(p.dx, p.dy, p.dx - s, p.dy)
        ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - s);
      canvas.drawPath(path, star);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
