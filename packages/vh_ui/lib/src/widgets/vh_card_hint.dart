import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../icons/vh_icon.dart';
import '../icons/vh_icons.dart';
import '../theme/vh_theme_x.dart';
import '../tokens/tokens.dart';
import 'vh_polish.dart';
import 'vh_player_sheet_controller.dart';

/// What the floating card teaches the first time it comes: that pulling it
/// down stops playback. The card has no close button, and nothing else on
/// it says so.
class VhStopHint {
  const VhStopHint({
    required this.text,
    required this.spoken,
    required this.onShown,
  });

  /// The words in the bubble over the card.
  final String text;

  /// What a screen reader hears instead, naming the card's stop action: a
  /// drag described to someone who moves through the screen by its parts
  /// says nothing they can do.
  final String spoken;

  /// Told the moment it is shown or read out, so it is never shown again,
  /// even if the app is closed while the bubble is up.
  final VoidCallback onShown;
}

/// Shows [hint] once, when [ready] says the card is out in full: a small
/// bubble above the card's start, clear of the round add button over its
/// end, while the card sinks a little and springs back as a pull would
/// move it. It goes at a touch anywhere, at once when the card itself is
/// touched or pulled, and by itself after [VhMotion.hintTime].
///
/// With less motion asked for, the card stays where it is. With a screen
/// reader on there is no bubble, which would sit over the content
/// unannounced; the hint is read out instead.
class VhCardHint extends StatefulWidget {
  const VhCardHint({
    super.key,
    required this.hint,
    required this.ready,
    required this.listen,
    required this.width,
    required this.child,
    this.sheet,
    this.nudge,
  });

  final VhStopHint? hint;
  final bool Function() ready;

  /// What [ready] follows, heard to ask it again.
  final Listenable listen;

  /// The card's width, which the bubble keeps inside, short of the add
  /// button.
  final double width;
  final VhPlayerSheetController? sheet;

  /// Moves the card as a pull would, where no [sheet] does it: on a
  /// tablet, whose card has no sheet to come out of.
  final VoidCallback? nudge;
  final Widget child;

  static const bubbleKey = ValueKey('dock-stop-hint');

  @override
  State<VhCardHint> createState() => _VhCardHintState();
}

class _VhCardHintState extends State<VhCardHint> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  Timer? _timer;
  bool _spent = false;
  bool _asking = false;

  /// Kept from the moment it shows: told it has been shown, the app stops
  /// giving the hint while the bubble is still up.
  String _text = '';

  @override
  void initState() {
    super.initState();
    widget.listen.addListener(_ask);
    _ask();
  }

  @override
  void didUpdateWidget(VhCardHint old) {
    super.didUpdateWidget(old);
    if (old.listen != widget.listen) {
      old.listen.removeListener(_ask);
      widget.listen.addListener(_ask);
    }
    _ask();
  }

  @override
  void dispose() {
    widget.listen.removeListener(_ask);
    _timer?.cancel();
    super.dispose();
  }

  /// Looks again after the frame: what [VhCardHint.listen] carries changes
  /// on every frame of the card's motion, and the bubble needs the card
  /// laid out where it now is.
  void _ask() {
    if (_asking) return;
    _asking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _asking = false;
      if (!mounted) return;
      if (!widget.ready()) return _hide();
      if (!_spent && widget.hint != null) _show(widget.hint!);
    });
  }

  void _show(VhStopHint hint) {
    _spent = true;
    _text = hint.text;
    hint.onShown();
    if (MediaQuery.accessibleNavigationOf(context)) {
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          hint.spoken,
          Directionality.of(context),
        ),
      );
      return;
    }
    _portal.show();
    _timer = Timer(VhMotion.hintTime, _hide);
    if (!MediaQuery.disableAnimationsOf(context)) {
      (widget.nudge ?? widget.sheet?.nudge)?.call();
    }
  }

  void _hide() {
    _timer?.cancel();
    if (_portal.isShowing) _portal.hide();
  }

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    return TapRegion(
      onTapOutside: (_) => _hide(),
      child: Listener(
        onPointerDown: (_) => _hide(),
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: (context) => CompositedTransformFollower(
            link: _link,
            showWhenUnlinked: false,
            targetAnchor: AlignmentDirectional.topStart.resolve(direction),
            followerAnchor: AlignmentDirectional.bottomStart.resolve(direction),
            offset: const Offset(0, -VhDock.bubbleGap),
            child: Align(
              alignment: AlignmentDirectional.bottomStart,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: widget.width - VhDock.add - VhSpace.md,
                ),
                child: _Bubble(text: _text, onTap: _hide),
              ),
            ),
          ),
          child: CompositedTransformTarget(link: _link, child: widget.child),
        ),
      ),
    );
  }
}

/// The calm bubble over the card: a downward mark and the words, with a
/// tail pointing at the card's cover.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final hairline = VhThemeX.of(context).hairline;
    final bubble = GestureDetector(
      key: VhCardHint.bubbleKey,
      onTap: onTap,
      child: CustomPaint(
        foregroundPainter: _Tail(
          fill: p.card,
          edge: p.line2,
          width: hairline,
          rtl: Directionality.of(context) == TextDirection.rtl,
        ),
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(
            VhSpace.sm + 2,
            VhSpace.sm,
            VhSpace.md,
            VhSpace.sm,
          ),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(VhRadius.card - 2),
            border: Border.all(color: p.line2, width: hairline),
            boxShadow: VhShadow.float,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              VhIcon(VhIcons.chevronDown, size: 18, color: p.accentInk),
              const SizedBox(width: VhSpace.xs + 2),
              Flexible(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.bodyMedium!
                      .copyWith(color: p.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    // Rises into place rather than appearing in one frame.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: vhMotionDuration(context, VhMotion.reveal),
      curve: VhMotion.entrance,
      child: bubble,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * VhSpace.sm),
          child: child,
        ),
      ),
    );
  }
}

/// A tail under the bubble's start, pointing down at the card's cover.
/// Painted over the bubble so its base hides the bubble's edge.
class _Tail extends CustomPainter {
  const _Tail({
    required this.fill,
    required this.edge,
    required this.width,
    required this.rtl,
  });

  final Color fill;
  final Color edge;
  final double width;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    const half = 6.0;
    // The bubble starts where the card does, so the cover's centre is its
    // inset and half its side in from that edge.
    const inset = VhDock.coverInset + VhDock.coverCard / 2;
    final x = rtl ? size.width - inset : inset;
    final y = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(x - half - width, y - width * 2)
        ..lineTo(x, y + half)
        ..lineTo(x + half + width, y - width * 2)
        ..close(),
      Paint()..color = fill,
    );
    canvas.drawPath(
      Path()
        ..moveTo(x - half, y - width / 2)
        ..lineTo(x, y + half)
        ..lineTo(x + half, y - width / 2),
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(_Tail old) =>
      old.fill != fill ||
      old.edge != edge ||
      old.width != width ||
      old.rtl != rtl;
}
