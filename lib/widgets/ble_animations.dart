import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Polished, lag-free animations: transform/opacity only, no blur,
/// no per-frame setState in lists. Controllers dispose with their widget.

/// Expanding radar rings + rotating sweep while scanning.
class RadarPulse extends StatefulWidget {
  final bool active;
  final double size;
  final Color color;
  const RadarPulse({
    super.key,
    required this.active,
    this.size = 120,
    this.color = const Color(0xFF0A84FF),
  });

  @override
  State<RadarPulse> createState() => _RadarPulseState();
}

class _RadarPulseState extends State<RadarPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(RadarPulse old) {
    super.didUpdateWidget(old);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.active && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) => CustomPaint(
          painter: _RadarPainter(
            progress: widget.active ? _ctrl.value : 0,
            color: widget.color,
            active: widget.active,
          ),
          child: Center(
            child: Icon(
              widget.active
                  ? Icons.radar_rounded
                  : Icons.bluetooth_disabled_rounded,
              size: widget.size * 0.34,
              color: widget.active ? widget.color : Colors.white38,
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final double progress;
  final Color color;
  final bool active;
  _RadarPainter(
      {required this.progress, required this.color, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width / 2;
    // Static guide rings
    final guide = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color.withValues(alpha: active ? 0.18 : 0.08);
    for (final f in [0.38, 0.68, 0.98]) {
      canvas.drawCircle(center, maxR * f, guide);
    }
    if (!active) return;
    // Expanding pulse rings (3, staggered)
    for (var i = 0; i < 3; i++) {
      final t = (progress + i / 3) % 1.0;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: (1 - t) * 0.55);
      canvas.drawCircle(center, maxR * (0.18 + 0.8 * t), paint);
    }
    // Rotating sweep wedge
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        colors: [
          color.withValues(alpha: 0.28),
          color.withValues(alpha: 0.0),
          color.withValues(alpha: 0.0),
          color.withValues(alpha: 0.28),
        ],
        stops: const [0.0, 0.22, 0.9, 1.0],
        transform: GradientRotation(progress * math.pi * 2),
      ).createShader(Rect.fromCircle(center: center, radius: maxR));
    canvas.drawCircle(center, maxR * 0.98, sweepPaint);
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.progress != progress || old.active != active;
}

/// One-shot list entry: fade + slide up + slight scale, staggered by index.
class EntryAnimation extends StatefulWidget {
  final int index;
  final Widget child;
  const EntryAnimation({super.key, required this.index, required this.child});

  @override
  State<EntryAnimation> createState() => _EntryAnimationState();
}

class _EntryAnimationState extends State<EntryAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _anim =
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    final delay = Duration(milliseconds: math.min(widget.index, 8) * 45);
    Future.delayed(delay, () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, child) => Opacity(
        opacity: _anim.value,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - _anim.value)),
          child: Transform.scale(
            scale: 0.97 + 0.03 * _anim.value,
            child: child,
          ),
        ),
      ),
      child: widget.child,
    );
  }
}

/// Tactile press scale for buttons/dock items.
class PressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const PressScale({super.key, required this.child, this.onTap});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
