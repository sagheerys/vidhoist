import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../tokens/tokens.dart';
import 'vh_sheet_motion.dart';

/// **One music player that the floating card opens into**: its position,
/// what moves it, and where it comes from.
///
/// The position is a single number, 0 with the player folded into the
/// card and 1 with it open (see `vh_sheet_motion.dart`). A drag moves it
/// one to one with the finger and a spring settles it, carrying the
/// finger's speed, so there is no fixed duration: the sheet may start
/// anywhere, under a finger, from a stretch, or caught on the way.
///
/// The card tells it where it is ([attachCard]); [VhPlayerSheet] lends it
/// the clock and the screen. Everything that follows the position listens
/// to [progress] (or [position], with the overshoot) through thin
/// builders, so nothing else is built again on each frame.
class VhPlayerSheetController {
  final _position = ValueNotifier<double>(0);
  final _progress = ValueNotifier<double>(0);
  final _opened = ValueNotifier<bool>(false);

  /// On the full player's cover, which the flying cover lands on.
  final GlobalKey coverKey = GlobalKey(debugLabel: 'sheet-cover');

  /// The position with the finger's overshoot past either end.
  ValueListenable<double> get position => _position;

  /// The position from 0 to 1, as far as the eye goes.
  ValueListenable<double> get progress => _progress;

  /// Whether the player is out of the card at all.
  ValueListenable<bool> get opened => _opened;
  bool get isOpen => _opened.value;

  /// Whether a spring is moving the sheet now.
  bool get isMoving => _motion?.isAnimating ?? false;

  AnimationController? _motion;
  _Stage? _stage;
  Object? _owner;
  VhSheetAnchor? Function()? _locate;
  VoidCallback? _stop;
  double _travel = 1;
  double _backFrom = 1;

  /// The floating card: [locate] answers where it is, in global
  /// coordinates, and [stop] ends playback when it is pulled down off its
  /// place.
  void attachCard(VhSheetAnchor? Function() locate, {VoidCallback? stop}) {
    _locate = locate;
    _stop = stop;
  }

  void detachCard(VhSheetAnchor? Function() locate) {
    if (_locate != locate) return;
    _locate = null;
    _stop = null;
  }

  /// Where the card is, in the sheet's own coordinates.
  VhSheetAnchor? get anchor {
    final found = _locate?.call();
    final origin = _stage?.origin() ?? Offset.zero;
    if (found == null) return null;
    return VhSheetAnchor(
      card: found.card.shift(-origin),
      cover: found.cover.shift(-origin),
      coverRadius: found.coverRadius,
    );
  }

  /// The sheet's shape now, or null while no sheet is on screen.
  VhSheetGeometry? get geometry {
    final stage = _stage;
    if (stage == null) return null;
    final screen = stage.size();
    // With no card to measure, roughly where one would stand.
    final card =
        anchor?.card ??
        Rect.fromLTWH(
          VhDock.side,
          screen.height - VhDock.card - VhDock.lift,
          screen.width - 2 * VhDock.side,
          VhDock.card,
        );
    return VhSheetGeometry(screen: screen, card: card);
  }

  void dispose() {
    detachStage();
    _position.dispose();
    _progress.dispose();
    _opened.dispose();
  }

  /// Lent by the sheet that draws this player.
  void attachStage(
    TickerProvider vsync, {
    required Size Function() size,
    required Offset Function() origin,
    required bool Function() reduced,
  }) {
    _motion?.dispose();
    _owner = vsync;
    _stage = _Stage(size, origin, reduced);
    _motion = AnimationController.unbounded(
      vsync: vsync,
      value: _position.value,
    )..addListener(_tick);
  }

  /// Gives the clock back; nothing if another sheet has taken it since.
  void detachStage([TickerProvider? vsync]) {
    if (vsync != null && vsync != _owner) return;
    _owner = null;
    _motion?.dispose();
    _motion = null;
    _stage = null;
  }

  void _tick() => _set(_motion!.value);

  void _set(double r) {
    _position.value = r;
    _progress.value = r.clamp(0.0, 1.0);
    _opened.value = r > 0;
  }

  /// Opens the player, as a tap on the card does.
  void open() => _settle(1, VhMotion.sheetTapOpen);

  /// Folds the player back into the card.
  void close() => _settle(0, VhMotion.sheetClose);

  /// Puts the player open or folded at once, without motion: when the
  /// window changes shape under it, the player stays as it was rather than
  /// travelling there again from the card.
  void snap({required bool open}) {
    _motion?.stop();
    final r = open ? 1.0 : 0.0;
    final motion = _motion;
    motion == null ? _set(r) : motion.value = r;
  }

  /// Puts the sheet at [r] at once, as a test does to look at one frame.
  @visibleForTesting
  void jumpTo(double r) {
    final motion = _motion;
    motion == null ? _set(r) : motion.value = r;
  }

  void _settle(double target, SpringDescription spring, [double v = 0]) {
    final motion = _motion;
    if (motion == null) return;
    final r = motion.value;
    // Out of a stretch, or with motion reduced, it lands dead.
    final calm = r < 0 || r > 1 || _stage!.reduced();
    motion.animateWith(
      SpringSimulation(
        calm ? VhMotion.sheetSettle : spring,
        r,
        target,
        v.clamp(-8.0, 8.0),
        snapToEnd: true,
      ),
    );
  }

  /// Shows once what pulling the card down does: it sinks a little, held
  /// back as under a real pull, and springs back to its place. Nothing
  /// while the player is out or anything else moves the sheet; a finger
  /// that catches the card meanwhile stops it where it is.
  void nudge() {
    final motion = _motion;
    if (motion == null || motion.isAnimating || motion.value != 0) return;
    final travel = geometry?.travel ?? 1;
    unawaited(
      motion
          .animateTo(
            -VhMotion.hintNudge / travel,
            duration: VhMotion.hintNudgeDown,
            curve: VhMotion.entrance,
          )
          .then((_) => _settle(0, VhMotion.sheetSettle)),
    );
  }

  /// Holds the sheet where it is, as a finger landing on it does.
  void stop() => _motion?.stop();

  /// Lets go of a sheet that was held without being dragged: to the nearer
  /// end, without carry.
  void settleNearer() {
    final motion = _motion;
    if (motion == null) return;
    _settle(vhSheetReleaseTarget(motion.value, 0), VhMotion.sheetSettle);
  }

  void dragStart() {
    _motion?.stop();
    _travel = geometry?.travel ?? 1;
  }

  /// A finger moved [dy] points down.
  void dragUpdate(double dy) {
    final motion = _motion;
    if (motion != null) motion.value -= dy / _travel;
  }

  /// Let go, moving [velocityY] points per second down. Pulled far or fast
  /// enough below the card's place, playback stops and the card rises
  /// back as it folds away.
  void dragEnd(double velocityY) {
    final motion = _motion;
    if (motion == null) return;
    final r = motion.value;
    final far = -r * _travel > VhMotion.sheetStopDistance;
    final flung = velocityY > VhMotion.dismissFlingVelocity;
    if (r < 0 && (far || flung) && _stop != null) {
      _stop!();
      _settle(0, VhMotion.sheetSettle);
      return;
    }
    final target = vhSheetReleaseTarget(r, velocityY);
    _settle(
      target,
      target == 1 ? VhMotion.sheetReleaseOpen : VhMotion.sheetClose,
      -velocityY / _travel,
    );
  }

  void dragCancel() => settleNearer();

  /// Android's back swipe began over the open player: it shrinks toward
  /// the card under the finger, as far as the swipe has gone.
  void backStart() {
    _motion?.stop();
    _backFrom = _progress.value;
  }

  void backUpdate(double swiped) =>
      _motion?.value = _backFrom * (1 - swiped.clamp(0.0, 1.0));

  void backCommit() => close();

  void backCancel() => _settle(1, VhMotion.sheetReleaseOpen);
}

class _Stage {
  const _Stage(this.size, this.origin, this.reduced);

  final Size Function() size;
  final Offset Function() origin;
  final bool Function() reduced;
}
