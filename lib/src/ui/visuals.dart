import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Animated equalizer bars. The motion is decorative; it is not driven by audio.
class EqualizerBars extends StatefulWidget {
  const EqualizerBars({
    super.key,
    this.color = Palette.live,
    this.bars = 3,
    this.width = 14,
    this.height = 12,
    this.active = true,
  });

  final Color color;
  final int bars;
  final double width;
  final double height;
  final bool active;

  @override
  State<EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<EqualizerBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) controller.repeat();
  }

  @override
  void didUpdateWidget(EqualizerBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !controller.isAnimating) controller.repeat();
    if (!widget.active && controller.isAnimating) controller.stop();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => CustomPaint(
          painter: _BarsPainter(
            t: controller.value,
            bars: widget.bars,
            color: widget.color,
          ),
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({required this.t, required this.bars, required this.color});

  final double t;
  final int bars;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final barWidth = size.width / (bars + (bars - 1) * 0.45);
    final gap = barWidth * 0.45;
    for (var i = 0; i < bars; i++) {
      final phase = t * math.pi * 2 * (2 + i % 3) + i * 1.7;
      final level =
          0.3 +
          0.7 *
              (0.5 + 0.5 * math.sin(phase)) *
              (0.6 + 0.4 * math.cos(phase * 0.5));
      final height = size.height * level.clamp(0.2, 1.0);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          i * (barWidth + gap),
          size.height - height,
          barWidth,
          height,
        ),
        Radius.circular(barWidth / 2),
      );
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.t != t || old.color != color;
}

/// Pulsing rings that surround the station badge while radio plays.
class RadioHalo extends StatefulWidget {
  const RadioHalo({
    super.key,
    required this.color,
    required this.child,
    this.active = true,
    this.size = 180,
  });

  final Color color;
  final Widget child;
  final bool active;
  final double size;

  @override
  State<RadioHalo> createState() => _RadioHaloState();
}

class _RadioHaloState extends State<RadioHalo>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) controller.repeat();
  }

  @override
  void didUpdateWidget(RadioHalo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !controller.isAnimating) controller.repeat();
    if (!widget.active && controller.isAnimating) controller.stop();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) => CustomPaint(
          painter: _HaloPainter(
            t: widget.active ? controller.value : 0,
            color: widget.color,
            active: widget.active,
          ),
          child: child,
        ),
        child: Center(child: widget.child),
      ),
    );
  }
}

class _HaloPainter extends CustomPainter {
  _HaloPainter({required this.t, required this.color, required this.active});

  final double t;
  final Color color;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxRadius = size.shortestSide / 2;
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: center, radius: maxRadius));
    canvas.drawCircle(center, maxRadius, glow);
    if (!active) {
      canvas.drawCircle(
        center,
        maxRadius * 0.62,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = color.withValues(alpha: 0.35),
      );
      return;
    }
    for (var i = 0; i < 3; i++) {
      final progress = (t + i / 3) % 1;
      final radius = maxRadius * (0.45 + 0.55 * progress);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withValues(alpha: (1 - progress) * 0.7),
      );
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) =>
      old.t != t || old.color != color || old.active != active;
}
