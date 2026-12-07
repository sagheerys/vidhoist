import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../theme/vh_theme_x.dart';
import '../tokens/tokens.dart';
import 'vh_marquee.dart';
import 'vh_sheet_motion.dart';

/// What plays, as the floating bar shows it. The bar knows nothing of
/// audio; the player package builds these pieces from its handler.
class VhFloatingPlayer {
  const VhFloatingPlayer({
    required this.row,
    required this.progress,
    required this.cover,
    required this.ring,
    required this.onOpen,
    required this.onStop,
    required this.label,
    required this.peekHint,
    required this.stopHint,
  });

  /// The title and the controls, beside the cover in the card's top row.
  final Widget row;

  /// The thin progress line under that row.
  final Widget progress;

  /// The cover: a rounded square in the card, a circle once folded.
  final Widget cover;

  /// The progress ring around the folded cover.
  final Widget ring;

  /// Opens the full player: a tap on the cover (and, inside [row], on the
  /// title).
  final VoidCallback onOpen;

  /// Stops playback: the card pulled down off its place, a long press on
  /// the folded cover.
  final VoidCallback onStop;

  /// What plays, read out on the folded cover.
  final String label;

  /// What a tap on the folded cover does, and what a long press does.
  final String peekHint;
  final String stopHint;
}

/// The floating bar's surface at one moment of its motion: [play] is how
/// far the player has come in (0 nothing plays, 1 it does) and [fold] how
/// far it has folded into the round cover. The card's height, the cover's
/// size and place, and what fades in or out all follow from the two, so
/// one motion carries the cover from the card's corner into the pill.
///
/// [open] is how far the full player has come out of the card. The
/// player's panel then draws the card's surface, its edge and its cover,
/// so the card shows none of them; its row rides the panel's top edge,
/// [rise] points above its place, fading as it goes, and its tabs fade
/// faster and drop out of the way.
///
/// Without [tabs] it is the tablet's card: the player row alone, since the
/// rail holds the tabs there, and [fold] stays 0 because that card folds
/// into the rail rather than into itself (see `VhRailPlayer`), which then
/// draws the cover itself ([cover] false) so one picture can travel
/// between the two.
class VhFloatingCard extends StatelessWidget {
  const VhFloatingCard({
    super.key,
    required this.width,
    required this.play,
    required this.fold,
    required this.player,
    required this.tabs,
    required this.onPeek,
    this.cover = true,
    this.onDrag,
    this.onDragEnd,
    this.open = 0,
    this.rise = 0,
    this.held = false,
  });

  final double width;
  final double play;
  final double fold;
  final VhFloatingPlayer? player;
  final Widget? tabs;

  /// Whether the card draws the cover, or leaves its place empty for one
  /// drawn over it.
  final bool cover;

  /// A tap on the folded cover.
  final VoidCallback onPeek;

  /// A drag on the player row, which a long enough swipe down ends by
  /// stopping playback; null where the card as a whole is dragged instead.
  final GestureDragUpdateCallback? onDrag;
  final GestureDragEndCallback? onDragEnd;

  final double open;
  final double rise;

  /// The card is being moved, by a finger or by the sheet: a title that
  /// scrolls waits at its start meanwhile (see `VhMarquee`).
  final bool held;

  static const cardKey = ValueKey('dock-card');
  static const roundKey = ValueKey('dock-round');
  static const bandKey = ValueKey('dock-band');

  // The cover and the ring are keyed because the pieces before them come
  // and go as the card folds: unkeyed, the cover's place in the list
  // shifted and it was built afresh, its picture loading again from blank
  // on every fold and every peek.
  static const coverKey = ValueKey('dock-cover');
  static const ringKey = ValueKey('dock-ring');

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final player = this.player;
    final round = play * fold;
    final tabs = this.tabs;
    final height = tabs == null
        ? VhDock.bar
        : VhDock.bar + VhDock.bar * play * (1 - fold);
    final bandTop = height - VhDock.bar - (tabs == null ? 0 : VhDock.bar);
    final fade = play * (1 - fold * 2.5).clamp(0.0, 1.0);
    final ringFade = play * ((fold - 0.55) / 0.45).clamp(0.0, 1.0);
    final rowMid = height - VhDock.bar / 2;
    final side = lerpDouble(VhDock.coverCard, VhDock.coverRound, fold)!;
    final hairline = VhThemeX.of(context).hairline;
    final out = open > 0;
    final rowFade = fade * vhSheetRowOpacity(open);
    return Container(
      key: cardKey,
      width: width,
      height: height,
      color: out
          ? Colors.transparent
          : VhDock.surface(p, solid: MediaQuery.highContrastOf(context)),
      // The hairline over the content rather than around it, so it does not
      // push everything a pixel inward. At night it is the bar's only edge:
      // a shadow does not show on black.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(VhDock.bar / 2),
        border: Border.all(
          color: out ? Colors.transparent : p.line2,
          width: hairline,
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (tabs != null)
            PositionedDirectional(
              // Folded, the first tab starts where the ring ends: its icon
              // sits centred in its touch target, clear of the ring, and the
              // chosen tab's name keeps room for its longest language.
              start: VhDock.rowPad + VhDock.ring * round,
              end: VhDock.rowPad,
              bottom: 0,
              height: VhDock.bar,
              child: Transform.translate(
                offset: Offset(0, vhSheetRiderDrop(open)),
                child: Opacity(opacity: vhSheetRiderOpacity(open), child: tabs),
              ),
            ),
          if (player != null && fade > 0.01) ...[
            PositionedDirectional(
              key: bandKey,
              start: 0,
              end: 0,
              top: bandTop - rise,
              height: VhDock.bar,
              child: Opacity(
                opacity: rowFade,
                child: VhMarqueeHold(held: held, child: _band(player)),
              ),
            ),
            PositionedDirectional(
              start: VhDock.coverInset + 2,
              end: VhDock.coverInset + 2,
              top: bandTop - rise + VhDock.bar - VhDock.progress - 4,
              height: VhDock.progress,
              child: IgnorePointer(
                child: Opacity(opacity: rowFade, child: player.progress),
              ),
            ),
          ],
          if (player != null && ringFade > 0.01)
            PositionedDirectional(
              key: ringKey,
              start: VhDock.ringInset,
              top: rowMid - VhDock.ring / 2,
              width: VhDock.ring,
              height: VhDock.ring,
              child: IgnorePointer(
                child: Opacity(opacity: ringFade, child: player.ring),
              ),
            ),
          if (player != null && play > 0.01 && cover)
            PositionedDirectional(
              key: coverKey,
              start: VhDock.coverInset,
              top: lerpDouble(
                bandTop + VhDock.coverInset,
                rowMid - side / 2,
                fold,
              ),
              width: side,
              height: side,
              child: Opacity(
                // Out of the card, the cover is the one in flight.
                opacity: out ? 0 : play,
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
          if (player != null && play > 0.5)
            _hit(player, round > 0.5, bandTop, rowMid),
        ],
      ),
    );
  }

  /// The player row, which a swipe down dismisses.
  Widget _band(VhFloatingPlayer player) => GestureDetector(
    onVerticalDragUpdate: onDrag,
    onVerticalDragEnd: onDragEnd,
    child: Padding(
      padding: const EdgeInsetsDirectional.only(
        start: VhDock.coverInset + VhDock.coverCard + VhSpace.sm,
        end: VhSpace.xxs,
        bottom: VhSpace.xxs,
      ),
      child: player.row,
    ),
  );

  /// Where the cover takes touches: opens the player in the card; peeks
  /// out, or stops on a long press, once folded.
  Widget _hit(
    VhFloatingPlayer player,
    bool folded,
    double bandTop,
    double rowMid,
  ) {
    if (!folded) {
      return PositionedDirectional(
        start: 0,
        top: bandTop,
        width: VhDock.coverInset + VhDock.coverCard + VhSpace.sm,
        height: VhDock.bar,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: player.onOpen,
          onVerticalDragUpdate: onDrag,
          onVerticalDragEnd: onDragEnd,
          child: Semantics(
            button: true,
            label: player.label,
            // The card stops playback when pulled down, which a screen
            // reader cannot do: the same as an action of its own.
            customSemanticsActions: {
              CustomSemanticsAction(label: player.stopHint): player.onStop,
            },
            child: const SizedBox.expand(),
          ),
        ),
      );
    }
    return PositionedDirectional(
      key: roundKey,
      start: 0,
      top: rowMid - VhDock.bar / 2,
      width: VhDock.ringInset + VhDock.ring,
      height: VhDock.bar,
      child: VhRoundTarget(player: player, onPeek: onPeek),
    );
  }
}

/// Where the folded round cover takes touches, on the phone's pill and at
/// the foot of the tablet's rail alike: a tap lets the card peek out, a
/// long press stops playback, and a screen reader is told both.
class VhRoundTarget extends StatelessWidget {
  const VhRoundTarget({super.key, required this.player, required this.onPeek});

  final VhFloatingPlayer player;
  final VoidCallback onPeek;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: player.label,
    onTap: onPeek,
    onTapHint: player.peekHint,
    onLongPress: player.onStop,
    onLongPressHint: player.stopHint,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onPeek,
      onLongPress: player.onStop,
      child: const SizedBox.expand(),
    ),
  );
}
