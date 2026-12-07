import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../tokens/tokens.dart';
import 'vh_player_sheet_controller.dart';
import 'vh_sheet_motion.dart';

/// One part of the full player, coming in over its [slice] of the sheet's
/// [progress]: fading in and, with [rise], rising into place. Without a
/// progress (the player on a page of its own) the part is simply there.
///
/// Its own layer under the fade, so the part is drawn once and only
/// composited while it fades, rather than painted again on every frame.
class VhSheetSection extends StatelessWidget {
  const VhSheetSection({
    super.key,
    required this.progress,
    required this.slice,
    required this.child,
    this.rise = true,
  });

  final ValueListenable<double>? progress;
  final VhSheetSlice slice;
  final bool rise;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final progress = this.progress;
    if (progress == null) return child;
    return ValueListenableBuilder<double>(
      valueListenable: progress,
      child: RepaintBoundary(child: child),
      builder: (context, p, child) => Transform.translate(
        offset: Offset(0, rise ? slice.offset(p) : 0),
        child: Opacity(opacity: slice.opacity(p), child: child),
      ),
    );
  }
}

/// What rides with the floating card, such as the round add button: it
/// sinks with the card when the card is pulled down, and fades and drops
/// out of the way as the player opens, as the card's tabs do. Untouchable
/// and unread while the player is out.
class VhSheetRider extends StatelessWidget {
  const VhSheetRider({super.key, required this.sheet, required this.child});

  final VhPlayerSheetController sheet;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: sheet.position,
    child: child,
    builder: (context, r, child) {
      final p = r.clamp(0.0, 1.0);
      final sink = r < 0 ? sheet.geometry?.sink(r) ?? 0 : 0.0;
      return IgnorePointer(
        ignoring: p > 0,
        child: ExcludeSemantics(
          excluding: p > 0,
          child: Transform.translate(
            offset: Offset(0, sink + vhSheetRiderDrop(p)),
            child: Opacity(opacity: vhSheetRiderOpacity(p), child: child),
          ),
        ),
      );
    },
  );
}

/// The picture that flies from the card's cover to the full player's, and
/// the shape it lands in there: the big cover's corner radius and turn.
class VhSheetCover {
  const VhSheetCover({required this.picture, this.radius = 0, this.angle = 0});

  /// Drawn from the same image source as both covers, so the flight shows
  /// a picture already in memory rather than loading it again.
  final Widget picture;
  final double radius;

  /// In radians.
  final double angle;
}

/// The open sheet's vertical drag. With [eager] true at touch-down it takes
/// a mostly downward move after [VhMotion.sheetDragSlop], before a control
/// inside the player can claim it at the platform's usual distance; moves
/// up or sideways still go to the player's own drags first.
class VhSheetDragRecognizer extends VerticalDragGestureRecognizer {
  VhSheetDragRecognizer({super.debugOwner});

  bool Function() eager = _never;
  static bool _never() => false;

  Offset _moved = Offset.zero;
  bool _watching = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _moved = Offset.zero;
    _watching = eager();
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    super.handleEvent(event);
    if (!_watching || event is! PointerMoveEvent) return;
    _moved += event.delta;
    if (_moved.dy > VhMotion.sheetDragSlop && _moved.dy >= _moved.dx.abs()) {
      _watching = false;
      resolve(GestureDisposition.accepted);
    }
  }
}

/// Takes a touch for itself while [absorb] says so, decided when the touch
/// lands: a finger that catches the moving sheet holds it and presses
/// nothing under it. What is above (the sheet's drag) still sees it.
class VhSheetShield extends SingleChildRenderObjectWidget {
  const VhSheetShield({super.key, required this.absorb, super.child});

  final bool Function() absorb;

  @override
  RenderObject createRenderObject(BuildContext context) => _Shield(absorb);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _Shield).absorb = absorb;
}

class _Shield extends RenderProxyBox {
  _Shield(this.absorb);

  bool Function() absorb;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!absorb()) return super.hitTest(result, position: position);
    if (!size.contains(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}
