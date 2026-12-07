import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/vh_theme_x.dart';
import '../tokens/tokens.dart';

/// How far a clip has played, as a thin ring around the floating bar's
/// folded cover: a hairline track and an accent arc from the top,
/// clockwise in every language, as a clock reads.
class VhProgressRing extends StatelessWidget {
  const VhProgressRing({super.key, required this.value});

  /// From 0 to 1.
  final double value;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    return CustomPaint(
      painter: _Ring(
        value: value.clamp(0.0, 1.0),
        track: p.line2,
        arc: p.accent,
      ),
      size: const Size.square(VhDock.ring),
    );
  }
}

class _Ring extends CustomPainter {
  const _Ring({required this.value, required this.track, required this.arc});

  final double value;
  final Color track;
  final Color arc;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(VhDock.ringStroke / 2 + 0.5);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = VhDock.ringStroke;
    canvas.drawOval(rect, paint..color = track);
    if (value <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * value,
      false,
      paint
        ..color = arc
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.value != value || old.track != track || old.arc != arc;
}
