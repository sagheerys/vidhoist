import 'dart:math' as math;
import 'dart:ui' show Rect, Offset, Size, lerpDouble;

import 'package:flutter/animation.dart';

import '../tokens/tokens.dart';

/// **The music player's sheet as pure functions of one number**, so every
/// frame can be checked without a device. The sheet's position `r` is 0
/// with the player folded into the floating card and 1 with it open over
/// the whole screen. Past either end it is the finger's overshoot, which
/// is drawn with a rubber band: above 1 the open player lifts a little,
/// below 0 the card sinks toward the screen's edge.
///
/// Everything here is linear in the position: the springs that move it
/// give the motion its easing, so a drag and a settle look alike.

/// How far something moves when pulled [x] past an edge it may not pass,
/// toward the limit [d]: as far as the finger at first, then less and
/// less, never reaching [d]. The constant 0.55 is the resistance a touch
/// screen's overscroll has long used, so it feels familiar.
double vhRubberBand(double x, double d) {
  if (x <= 0 || d <= 0) return 0;
  return x * d * _band / (d + _band * x);
}

const double _band = 0.55;

/// Where a released drag goes. Pulled past an end, back to that end: a
/// small flick while letting go of a stretch must not throw the sheet to
/// the other side. Otherwise a quick enough flick decides, up to open and
/// down to close, the downward one needing less because closing is what a
/// downward hand means; a slow release goes to the nearer side, with
/// "open" needing most of the way so a half-hearted pull falls back.
double vhSheetReleaseTarget(double r, double velocityY) {
  if (r > 1) return 1;
  if (r < 0) return 0;
  if (velocityY < -VhMotion.sheetOpenFling) return 1;
  if (velocityY > VhMotion.sheetCloseFling) return 0;
  return r > VhMotion.sheetOpenPast ? 1 : 0;
}

/// Where the sheet starts from, in global coordinates: the floating card
/// and the cover inside it, which flies to the full player's cover.
class VhSheetAnchor {
  const VhSheetAnchor({
    required this.card,
    required this.cover,
    required this.coverRadius,
  });

  final Rect card;
  final Rect cover;
  final double coverRadius;
}

/// The sheet's shape for one screen and one card.
class VhSheetGeometry {
  const VhSheetGeometry({required this.screen, required this.card});

  final Size screen;
  final Rect card;

  Rect get full => Offset.zero & screen;

  /// How far the panel's top edge travels between the card and the top of
  /// the screen. A drag is divided by this rather than by the screen's
  /// height, so the edge stays under the finger.
  double get travel => math.max(card.top, 1);

  /// The most the open player lifts when pulled further up.
  double get stretchMax => screen.height * VhMotion.sheetStretch;

  /// The most the card sinks when pulled down: out past the screen's edge.
  double get sinkMax => screen.height - card.top + VhSpace.xxl;

  /// The progress a vertical speed in points per second makes, opening
  /// positive.
  double velocity(double pixelsPerSecondY) => -pixelsPerSecondY / travel;

  /// How far the open player is lifted at [r].
  double lift(double r) =>
      r > 1 ? vhRubberBand((r - 1) * travel, stretchMax) : 0;

  /// How far the card is sunk at [r].
  double sink(double r) => r < 0 ? vhRubberBand(-r * travel, sinkMax) : 0;

  /// The panel at [r]: from the card's rectangle to the whole screen, the
  /// top edge lifted past the open end, everything moved down below the
  /// folded one.
  Rect panel(double r) {
    final shape = Rect.lerp(card, full, r.clamp(0.0, 1.0))!;
    if (r > 1) {
      return Rect.fromLTRB(
        shape.left,
        shape.top - lift(r),
        shape.right,
        shape.bottom,
      );
    }
    return shape.translate(0, sink(r));
  }
}

/// The panel's corners: the card's own all the way, so it keeps looking
/// like the card it came from, then squared off over the last few
/// hundredths to meet the screen's edges.
double vhSheetRadius(double p) {
  const from = VhMotion.sheetSquareFrom;
  if (p <= from) return VhDock.bar / 2;
  if (p >= 1) return 0;
  final t = Curves.easeInOut.transform((p - from) / (1 - from));
  return lerpDouble(VhDock.bar / 2, 0, t)!;
}

/// How far the card's translucent, blurred surface has handed over to the
/// player's opaque ground, from 0 to 1. Early on purpose: a blur over the
/// whole screen costs a phone half its frame rate, so it is gone within
/// the first [VhMotion.sheetHandover] of the way.
double vhSheetHandover(double p) =>
    Curves.easeInOut.transform((p / VhMotion.sheetHandover).clamp(0.0, 1.0));

/// The card's player row riding the panel's top edge, gone by a third of
/// the way: by then the player's own parts are coming in.
double vhSheetRowOpacity(double p) => (1 - 3 * p).clamp(0.0, 1.0);

/// The tabs and the round add button: fading faster than the row and
/// dropping toward the screen's edge, out of the player's way.
double vhSheetRiderOpacity(double p) => (1 - 4 * p).clamp(0.0, 1.0);
double vhSheetRiderDrop(double p) => VhDock.card * p;

/// The flying cover at [p]: from the card's cover to the full player's,
/// its corners and its turn changing on the way.
({Rect rect, double radius, double angle}) vhSheetCoverFlight(
  double p, {
  required VhSheetAnchor from,
  required Rect to,
  required double toRadius,
  required double toAngle,
}) => (
  rect: Rect.lerp(from.cover, to, p)!,
  radius: lerpDouble(from.coverRadius, toRadius, p)!,
  angle: lerpDouble(0, toAngle, p)!,
);

/// One part of the full player coming in: it fades in and rises
/// [VhMotion.sheetRise] into place over its own share of the way. The
/// parts go bottom-up, as the panel grows upward and uncovers the lowest
/// first; the top row and the big cover's frame finish last, at the very
/// end of the way.
class VhSheetSlice {
  const VhSheetSlice(this.start, this.end);

  final double start;
  final double end;

  static const peek = VhSheetSlice(0.25, 0.70);
  static const utility = VhSheetSlice(0.30, 0.75);
  static const transport = VhSheetSlice(0.35, 0.80);
  static const seek = VhSheetSlice(0.40, 0.85);
  static const info = VhSheetSlice(0.45, 0.90);
  static const top = VhSheetSlice(0.55, 1.0);

  /// The big cover's frame and glow, last: shown earlier they stood in
  /// place before the flying picture got there and read as a second cover.
  static const frame = VhSheetSlice(0.80, 1.0);

  double _t(double p) =>
      VhMotion.entrance.transform(((p - start) / (end - start)).clamp(0, 1));

  double opacity(double p) => _t(p);

  double offset(double p) => (1 - _t(p)) * VhMotion.sheetRise;
}
