import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/vh_theme_x.dart';
import '../tokens/tokens.dart';
import 'vh_player_sheet.dart';
import 'vh_player_sheet_controller.dart';
import 'vh_sheet_motion.dart';
import 'vh_sheet_parts.dart';

/// The player's panel over the screen: the shape growing out of the card,
/// the surface handing over to the ground, the pinned player, the flying
/// cover, and the finger that drags or holds it (see [VhPlayerSheet]).
class VhSheetPanel extends StatefulWidget {
  const VhSheetPanel({
    super.key,
    required this.sheet,
    required this.player,
    this.cover,
  });

  final VhPlayerSheetController sheet;
  final Widget player;
  final VhSheetCover? cover;

  static const panelKey = ValueKey('sheet-panel');
  static const flightKey = ValueKey('sheet-flight');

  @override
  State<VhSheetPanel> createState() => _VhSheetPanelState();
}

class _VhSheetPanelState extends State<VhSheetPanel> {
  int? _caught;
  bool _dragging = false;
  bool _scrolled = false;

  VhPlayerSheetController get _sheet => widget.sheet;

  /// The finger that caught the sheet lifted. Without a drag it settles
  /// from where it was held to the nearer end; a drag settles on its own.
  /// The pointer's lifting is heard here before the drag's end.
  void _release(int pointer) {
    if (_caught != pointer) return;
    _caught = null;
    if (!_dragging) _sheet.settleNearer();
  }

  @override
  Widget build(BuildContext context) {
    final player = NotificationListener<ScrollNotification>(
      // A list inside the player scrolled down scrolls back up before a
      // downward drag folds the player.
      onNotification: (n) {
        if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
          _scrolled = n.metrics.extentBefore > 0;
        }
        return false;
      },
      child: widget.player,
    );
    final panel = Listener(
      onPointerDown: (event) {
        if (!_sheet.isMoving) return;
        _sheet.stop();
        _caught = event.pointer;
      },
      onPointerUp: (event) => _release(event.pointer),
      onPointerCancel: (event) => _release(event.pointer),
      child: RawGestureDetector(
        gestures: {
          VhSheetDragRecognizer:
              GestureRecognizerFactoryWithHandlers<VhSheetDragRecognizer>(
                () => VhSheetDragRecognizer(debugOwner: this),
                (r) => r
                  ..eager = (() => _sheet.progress.value >= 0.95 && !_scrolled)
                  ..onStart = (_) {
                    _dragging = true;
                    _sheet.dragStart();
                  }
                  ..onUpdate = (d) {
                    _sheet.dragUpdate(d.delta.dy);
                  }
                  ..onEnd = (d) {
                    _dragging = false;
                    _sheet.dragEnd(d.velocity.pixelsPerSecond.dy);
                  }
                  ..onCancel = () {
                    if (!_dragging) return;
                    _dragging = false;
                    _sheet.dragCancel();
                  },
              ),
        },
        child: AnimatedBuilder(
          animation: _sheet.position,
          builder: (context, _) => _frame(context, player),
        ),
      ),
    );
    return ValueListenableBuilder<bool>(
      valueListenable: _sheet.opened,
      child: panel,
      builder: (context, open, panel) => Offstage(
        offstage: !open,
        child: TickerMode(enabled: open, child: panel!),
      ),
    );
  }

  Widget _frame(BuildContext context, Widget player) {
    final r = _sheet.position.value;
    // Folded, nothing is measured: on the first frame the card has not been
    // laid out yet. The shape stays the same so the player is kept.
    final geometry = r > 0 ? _sheet.geometry : null;
    final theme = VhThemeX.of(context);
    final palette = theme.palette;
    final solid = MediaQuery.highContrastOf(context);
    final p = r.clamp(0.0, 1.0);
    final rect = geometry?.panel(r) ?? Offset.zero & MediaQuery.sizeOf(context);
    final radius = vhSheetRadius(p);
    final handed = vhSheetHandover(p);
    final shown = p > VhMotion.sheetShown;
    final surface = VhDock.surface(palette, solid: solid);
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          key: VhSheetPanel.panelKey,
          clipper: _Clip(
            RRect.fromRectAndRadius(rect, Radius.circular(radius)),
          ),
          child: ExcludeSemantics(
            // One update at each end rather than every node's place worked
            // out again on every frame for a screen reader.
            excluding: shown && p < VhMotion.sheetHandoff,
            child: VhSheetShield(
              absorb: () => _sheet.isMoving || _caught != null,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Faded by its colour and its blur, not by an opacity
                  // over it, which would cost one more pass of the blur.
                  BackdropFilter(
                    enabled: !solid && handed < 1,
                    filter: ImageFilter.blur(
                      sigmaX: VhDock.blur * (1 - handed),
                      sigmaY: VhDock.blur * (1 - handed),
                    ),
                    child: ColoredBox(
                      color: surface.withValues(
                        alpha: surface.a * (1 - handed),
                      ),
                    ),
                  ),
                  ColoredBox(color: palette.bg.withValues(alpha: handed)),
                  Transform.translate(
                    offset: Offset(0, -(geometry?.lift(r) ?? 0)),
                    child: Offstage(
                      offstage: !shown,
                      child: TickerMode(enabled: shown, child: player),
                    ),
                  ),
                  if (widget.cover case final cover?) _flight(p, cover),
                ],
              ),
            ),
          ),
        ),
        // The card's edge, gone as soon as the panel leaves its shape.
        Positioned.fromRect(
          rect: rect,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(
                  color: palette.line2.withValues(
                    alpha: palette.line2.a * (1 - 5 * p).clamp(0.0, 1.0),
                  ),
                  width: theme.hairline,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The cover in flight, laid out at the big cover's size and only moved
  /// and scaled, so no frame lays it out again; it stays built between
  /// flights so it never starts from a blank picture.
  Widget _flight(double p, VhSheetCover cover) {
    // From the first sliver out of the card, not from where the player
    // starts being drawn: the card hides its own cover as soon as the sheet
    // leaves it, and a closing spring spends about a sixth of a second in
    // the last hundredth of the way, where no cover at all was drawn and the
    // picture blinked out just before it landed. The big cover is measured
    // all the same, as an offstage player is still laid out.
    final moving = p > 0 && p < VhMotion.sheetHandoff;
    final from = moving ? _sheet.anchor : null;
    final to = moving ? _target() : null;
    final flying = from != null && to != null;
    final size = to?.width ?? from?.cover.width ?? 0;
    var matrix = Matrix4.identity();
    var angle = 0.0;
    var corner = 0.0;
    if (flying) {
      final at = vhSheetCoverFlight(
        p,
        from: from,
        to: to,
        toRadius: cover.radius,
        toAngle: cover.angle,
      );
      final scale = at.rect.width / size;
      matrix = Matrix4.translationValues(at.rect.left, at.rect.top, 0)
        ..scaleByDouble(scale, scale, 1, 1);
      angle = at.angle;
      corner = at.radius / scale;
    }
    return Positioned(
      key: VhSheetPanel.flightKey,
      left: 0,
      top: 0,
      width: size,
      height: size,
      child: IgnorePointer(
        child: Offstage(
          offstage: !flying,
          child: Transform(
            transform: matrix,
            child: Transform.rotate(
              angle: angle,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(corner),
                child: cover.picture,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The big cover's rectangle in this panel, measured where it is laid
  /// out: the player is pinned, so it does not move.
  Rect? _target() {
    final cover = _sheet.coverKey.currentContext?.findRenderObject();
    final stage = context.findRenderObject();
    if (cover is! RenderBox || !cover.attached || !cover.hasSize) return null;
    if (stage is! RenderBox || !stage.attached) return null;
    return cover.localToGlobal(Offset.zero, ancestor: stage) & cover.size;
  }
}

class _Clip extends CustomClipper<RRect> {
  const _Clip(this.shape);

  final RRect shape;

  @override
  RRect getClip(Size size) => shape;

  @override
  bool shouldReclip(_Clip old) => old.shape != shape;
}
