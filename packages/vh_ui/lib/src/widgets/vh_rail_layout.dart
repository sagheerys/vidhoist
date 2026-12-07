import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../tokens/tokens.dart';
import 'vh_adaptive.dart' show VhBreakpoint, VhAdaptiveScaffold;

/// Where the content column stands beside the tablet's rail, handed down
/// by [VhAdaptiveScaffold], which lays out the rail and the end pane: the
/// floating player is centred in the content, never under the rail or the
/// pane, and folds to the foot of the rail.
class VhRailLayout extends InheritedWidget {
  const VhRailLayout({
    super.key,
    required this.railInset,
    required this.rail,
    required this.pane,
    required super.child,
  });

  /// The system's inset on the rail's side, before the rail starts.
  final double railInset;

  /// From the start edge to the content: that inset, the rail and its
  /// divider.
  final double rail;

  /// From the end edge to the content: the end pane and its divider, or 0.
  final double pane;

  static VhRailLayout? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<VhRailLayout>();

  @override
  bool updateShouldNotify(VhRailLayout old) =>
      old.railInset != railInset || old.rail != rail || old.pane != pane;
}

/// Where the tablet's card, its cover, and the ring and round cover at the
/// foot of the rail stand in the box laid over the scaffold's body.
class VhRailSpots {
  const VhRailSpots(this.card, this.cover, this.ring, this.round);

  final Rect card;
  final Rect cover;
  final Rect ring;
  final Rect round;

  factory VhRailSpots.of(BuildContext context, Size size) {
    final layout = VhRailLayout.maybeOf(context);
    final rail = layout?.rail ?? 0;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final content = size.width - rail - (layout?.pane ?? 0);
    final width = math.max(
      0.0,
      math.min(VhBreakpoint.player, content - 2 * VhDock.beside),
    );
    // Above the system's strip by the same lift as the phone's bar.
    final bottom =
        size.height - MediaQuery.paddingOf(context).bottom - VhDock.lift;
    double x(double start, double extent) =>
        rtl ? size.width - start - extent : start;
    final card = Rect.fromLTWH(
      x(rail + (content - width) / 2, width),
      bottom - VhDock.bar,
      width,
      VhDock.bar,
    );
    const side = VhDock.coverCard;
    final cover = Rect.fromLTWH(
      rtl
          ? card.right - VhDock.coverInset - side
          : card.left + VhDock.coverInset,
      card.top + VhDock.coverInset,
      side,
      side,
    );
    final railStart =
        (layout?.railInset ?? 0) + (VhRail.width - VhDock.ring) / 2;
    final ring = Rect.fromLTWH(
      x(railStart, VhDock.ring),
      bottom - VhDock.ring,
      VhDock.ring,
      VhDock.ring,
    );
    return VhRailSpots(card, cover, ring, ring.deflate(VhDock.ringInset));
  }
}
