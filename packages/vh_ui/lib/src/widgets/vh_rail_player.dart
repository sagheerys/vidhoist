import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';

import '../tokens/tokens.dart';
import 'vh_card_hint.dart';
import 'vh_floating_card.dart';
import 'vh_peek.dart';
import 'vh_rail_layout.dart';
import 'vh_polish.dart';
import 'vh_sheet_motion.dart';

/// **The tablet's floating player**: the phone's card without its tabs,
/// since the rail holds them, floating over the content column.
///
/// The card is the player row alone, [VhDock.bar] high, centred in the
/// content and never wider than [VhBreakpoint.player], with
/// [VhDock.beside] kept free at each side so the add button stands beside
/// it at its height. It shares the phone's row, cover, scrolling title,
/// progress and its translucent surface ([VhDock.surface]).
///
/// It has no close button: pulled down it sinks, held back as under a real
/// pull, and far or fast enough it stops playback, as the phone's card
/// does. [stopHint] shows how, once.
///
/// [folded] (Settings) folds it into a round cover with a progress ring at
/// the foot of the rail, which is the tablet's navigation as the pill is
/// the phone's; the cover travels between the two. A tap on the round
/// cover lets the card peek out in its place for [VhDock.peekTime] after
/// the last touch, under the same rules as the phone's (see
/// [VhFloatingBarController]); a long press stops playback.
///
/// [hidden] while the end pane shows the player itself.
class VhRailPlayer extends StatefulWidget {
  const VhRailPlayer({
    super.key,
    this.player,
    this.folded = false,
    this.hidden = false,
    this.controller,
    this.stopHint,
  });

  /// What plays; null when nothing does.
  final VhFloatingPlayer? player;
  final bool folded;
  final bool hidden;
  final VhFloatingBarController? controller;
  final VhStopHint? stopHint;

  static const cardKey = ValueKey('rail-card');
  static const roundKey = ValueKey('rail-round');
  static const coverKey = ValueKey('rail-cover');
  static const ringKey = ValueKey('rail-ring');

  @override
  State<VhRailPlayer> createState() => _VhRailPlayerState();
}

class _VhRailPlayerState extends State<VhRailPlayer>
    with TickerProviderStateMixin {
  late final AnimationController _play = AnimationController(
    vsync: this,
    value: _shown ? 1 : 0,
  );
  late final AnimationController _fold = AnimationController(
    vsync: this,
    value: widget.folded && !_peeks.peeking ? 1 : 0,
  );

  /// How far the card is pulled down, in points, after the pull's
  /// resistance.
  late final AnimationController _sink = AnimationController.unbounded(
    vsync: this,
  );

  /// Kept while the card fades away after playback stops.
  late VhFloatingPlayer? _last = widget.player;
  VhFloatingBarController? _own;
  double _pull = 0;
  double _sinkMax = 1;

  VhFloatingBarController get _peeks =>
      widget.controller ?? (_own ??= VhFloatingBarController());
  bool get _shown => widget.player != null && !widget.hidden;
  bool get _hold => MediaQuery.accessibleNavigationOf(context);

  @override
  void initState() {
    super.initState();
    if (!widget.folded || widget.player == null) _peeks.drop();
    _peeks.addListener(_onPeek);
  }

  void _onPeek() {
    if (!mounted) return;
    setState(() {});
    _animate(_fold, widget.folded && !_peeks.peeking ? 1 : 0);
  }

  @override
  void didUpdateWidget(VhRailPlayer old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      (old.controller ?? _own)?.removeListener(_onPeek);
      _peeks.addListener(_onPeek);
    }
    if (widget.player != null) _last = widget.player;
    _animate(_play, _shown ? 1 : 0);
    if (!widget.folded || widget.player == null) _peeks.drop();
    _animate(_fold, widget.folded && !_peeks.peeking ? 1 : 0);
  }

  @override
  void dispose() {
    _peeks.removeListener(_onPeek);
    _own?.dispose();
    _play.dispose();
    _fold.dispose();
    _sink.dispose();
    super.dispose();
  }

  void _animate(AnimationController c, double target) {
    if (c.value == target) return;
    c.animateTo(
      target,
      duration: vhMotionDuration(context, VhMotion.medium),
      curve: VhMotion.entrance,
    );
  }

  void _peek() => _peeks.peek(hold: _hold);

  void _settle() => _sink.animateTo(
    0,
    duration: vhMotionDuration(context, VhMotion.medium),
    curve: VhMotion.entrance,
  );

  void _dragUpdate(DragUpdateDetails details) {
    _sink.stop();
    _pull = math.max(0, _pull + details.delta.dy);
    _sink.value = vhRubberBand(_pull, _sinkMax);
  }

  void _dragEnd(DragEndDetails details) {
    final flung =
        (details.primaryVelocity ?? 0) > VhMotion.dismissFlingVelocity;
    if (_pull > VhMotion.sheetStopDistance || (flung && _pull > 0)) {
      _last?.onStop();
    }
    _pull = 0;
    _settle();
  }

  /// What a pull would do, shown once with the stop hint: the card sinks a
  /// little and springs back.
  void _nudge() {
    if (_sink.isAnimating || _sink.value != 0) return;
    _sink
        .animateTo(
          VhMotion.hintNudge,
          duration: VhMotion.hintNudgeDown,
          curve: VhMotion.entrance,
        )
        .then((_) {
          if (mounted) _settle();
        });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final spots = VhRailSpots.of(context, box.biggest);
      _sinkMax = box.maxHeight - spots.card.top + VhSpace.xxl;
      final card = _card(spots.card.width);
      return AnimatedBuilder(
        animation: Listenable.merge([_play, _fold, _sink]),
        builder: (context, _) => _frame(spots, card),
      );
    },
  );

  /// The card at rest, built once per layout rather than on every frame of
  /// its motion: only the wrappers around it follow the motion.
  Widget _card(double width) {
    final solid = MediaQuery.highContrastOf(context);
    Widget card = AnimatedBuilder(
      animation: _sink,
      builder: (context, _) => VhFloatingCard(
        key: VhRailPlayer.cardKey,
        width: width,
        play: 1,
        fold: 0,
        player: _last,
        tabs: null,
        cover: false,
        onPeek: _peek,
        held: _sink.value != 0,
      ),
    );
    card = ClipRRect(
      borderRadius: BorderRadius.circular(VhDock.bar / 2),
      child: solid
          ? card
          : BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: VhDock.blur,
                sigmaY: VhDock.blur,
              ),
              child: card,
            ),
    );
    card = GestureDetector(
      onVerticalDragUpdate: _dragUpdate,
      onVerticalDragEnd: _dragEnd,
      onVerticalDragCancel: () {
        _pull = 0;
        _settle();
      },
      child: card,
    );
    return VhCardHint(
      hint: widget.stopHint,
      listen: Listenable.merge([_play, _fold]),
      ready: () =>
          widget.player != null &&
          !widget.hidden &&
          _play.value == 1 &&
          _fold.value == 0,
      width: width,
      nudge: _nudge,
      child: card,
    );
  }

  Widget _frame(VhRailSpots spots, Widget card) {
    final player = _last;
    final play = _play.value;
    // Gone at once when the pane takes over: the pane stands there in the
    // same frame, and a card fading out in the narrower column left to it
    // would be squeezed past its controls.
    if (player == null || play <= 0.01 || widget.hidden) {
      return const SizedBox.shrink();
    }
    final fold = _fold.value;
    final sink = _sink.value;
    final cardFade = play * (1 - fold * 2).clamp(0.0, 1.0);
    final ringFade = play * ((fold - 0.55) / 0.45).clamp(0.0, 1.0);
    final cover = Rect.lerp(spots.cover, spots.round, fold)!;
    final side = cover.width;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: VhDock.maxTextScale,
      child: VhPeekGuard(
        peeking: _peeks.peeking,
        onFold: _peeks.fold,
        onTouch: () => _peeks.arm(hold: _hold),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Each piece keyed, as the ones before it come and go: the
            // cover, unkeyed, was built afresh and loaded its picture again.
            if (cardFade > 0.01)
              Positioned.fromRect(
                key: _slot,
                rect: spots.card.translate(0, sink),
                child: IgnorePointer(
                  ignoring: fold > 0.5,
                  child: Opacity(
                    opacity: cardFade,
                    child: Transform.scale(scale: 1 - 0.08 * fold, child: card),
                  ),
                ),
              ),
            if (ringFade > 0.01)
              Positioned.fromRect(
                key: VhRailPlayer.ringKey,
                rect: spots.ring,
                child: IgnorePointer(
                  child: Opacity(opacity: ringFade, child: player.ring),
                ),
              ),
            Positioned.fromRect(
              key: VhRailPlayer.coverKey,
              rect: cover.translate(0, sink * (1 - fold)),
              child: IgnorePointer(
                child: Opacity(
                  opacity: play,
                  child: Transform.scale(
                    scale: 0.6 + 0.4 * play,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        lerpDouble(VhRadius.thumb, side / 2, fold)!,
                      ),
                      child: player.cover,
                    ),
                  ),
                ),
              ),
            ),
            if (fold > 0.5 && play > 0.5)
              Positioned.fromRect(
                key: VhRailPlayer.roundKey,
                rect: spots.ring,
                child: VhRoundTarget(player: player, onPeek: _peek),
              ),
          ],
        ),
      ),
    );
  }
}

const _slot = ValueKey('rail-card-slot');
