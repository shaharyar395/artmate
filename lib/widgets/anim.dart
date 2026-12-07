import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Fades + slides + scales its child in after [delay] (used for staggered
/// lists and cards on the onboarding screens).
class StaggerIn extends StatefulWidget {
  const StaggerIn({
    super.key,
    required this.child,
    this.index = 0,
    this.step = const Duration(milliseconds: 70),
    this.delay = Duration.zero,
    this.offset = const Offset(0, 0.25),
    this.fromScale = 0.92,
    this.duration = const Duration(milliseconds: 450),
  });

  final Widget child;
  final int index;
  final Duration step;
  final Duration delay;
  final Offset offset; // in child sizes
  final double fromScale;
  final Duration duration;

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration);
  late final Animation<double> _a =
      CurvedAnimation(parent: _c, curve: Curves.easeOutBack);
  late final Animation<double> _fade =
      CurvedAnimation(parent: _c, curve: const Interval(0, 0.6));

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay + widget.step * widget.index, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Opacity(
        opacity: _fade.value.clamp(0.0, 1.0),
        child: FractionalTranslation(
          translation: widget.offset * (1 - _a.value),
          child: Transform.scale(
            scale: widget.fromScale + (1 - widget.fromScale) * _a.value,
            child: child,
          ),
        ),
      ),
      child: widget.child,
    );
  }
}

/// Gentle endless bobbing (floating stickers, mascots).
class Bob extends StatefulWidget {
  const Bob({
    super.key,
    required this.child,
    this.amplitude = 6,
    this.period = const Duration(milliseconds: 2200),
    this.phase = 0,
    this.rotate = 0.0,
  });
  final Widget child;
  final double amplitude;
  final Duration period;
  final double phase; // 0..1
  final double rotate; // max radians

  @override
  State<Bob> createState() => _BobState();
}

class _BobState extends State<Bob> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.period)..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = (_c.value + widget.phase) * 2 * math.pi;
        return Transform.translate(
          offset: Offset(0, math.sin(t) * widget.amplitude),
          child: Transform.rotate(
              angle: math.sin(t + 1) * widget.rotate, child: child),
        );
      },
      child: widget.child,
    );
  }
}

/// Pops a widget in with an elastic scale when [show] becomes true.
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.show, required this.child});
  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: show ? 1 : 0,
      duration: const Duration(milliseconds: 420),
      curve: show ? Curves.elasticOut : Curves.easeIn,
      child: AnimatedOpacity(
        opacity: show ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: child,
      ),
    );
  }
}
