import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';

import '../tokens/tokens.dart';
import 'vh_adaptive.dart';
import 'vh_card_hint.dart';
import 'vh_floating_card.dart';
import 'vh_floating_tabs.dart';
import 'vh_peek.dart';
import 'vh_player_sheet_controller.dart';
import 'vh_polish.dart';
import 'vh_sheet_motion.dart';

/// **The phone's floating bar**: a pill of tabs inset from the edges and
/// lifted off the system's bar, over the content rather than under it.
///
/// While something plays, the pill grows upward into one card with the
/// player on top of the tabs: one floating object rather than a bar
/// stacked on a bar. Where the player has no room ([folded], as in
/// Settings) the player row shrinks into a round cover at the pill's start
/// with a progress ring. A tap on it lets the card peek out in place;
/// [VhDock.peekTime] after the last touch it folds again by itself (not
/// while a screen reader is on, which needs the time), and at once on a
/// tap outside it, on Back, or when [controller] is told so. A long press
/// on it stops playback.
///
/// The surface is translucent with a blur behind it, at an opacity chosen
/// so its quieter text stays readable over any content ([VhDock.surface]),
/// and solid when the system asks for higher contrast. Its height, the
/// system's inset included, is what the floating add button and every
/// list's last row stay clear of.
///
/// With a [sheet], the card is where the full player comes out of (see
/// `VhPlayerSheet`): it tells the sheet where it is, and a vertical drag
/// anywhere on the card moves the sheet with the finger, so pulling it up
/// opens the player and pulling it down below its place sinks it, past a
/// point stopping playback. A tap on the cover or the title opens the
/// player. Folded in Settings the round cover still only peeks and stops;
/// peeking, the card is the card again. While the player is out a peeking
/// card stays out, so the player goes back into the shape it left and Back
/// closes the player rather than folding a card nobody sees.
///
/// Without a sheet, a swipe down on the player row stops playback.
class VhFloatingBar extends StatefulWidget {
  const VhFloatingBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.player,
    this.folded = false,
    this.controller,
    this.sheet,
    this.stopHint,
  });

  final List<VhNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// What plays; null when nothing does.
  final VhFloatingPlayer? player;

  /// Whether the player folds into the round cover.
  final bool folded;
  final VhFloatingBarController? controller;
  final VhPlayerSheetController? sheet;

  /// Shown once over the card when it is first out in full (see
  /// [VhCardHint]); null once it has been.
  final VhStopHint? stopHint;

  static const cardKey = VhFloatingCard.cardKey;
  static const roundKey = VhFloatingCard.roundKey;
  static const bandKey = VhFloatingCard.bandKey;

  @override
  State<VhFloatingBar> createState() => _VhFloatingBarState();
}

class _VhFloatingBarState extends State<VhFloatingBar>
    with TickerProviderStateMixin {
  late final AnimationController _play = AnimationController(
    vsync: this,
    value: widget.player == null ? 0 : 1,
  );
  late final AnimationController _fold = AnimationController(
    vsync: this,
    value: widget.folded && !_peeks.peeking ? 1 : 0,
  );

  /// Kept while the card shrinks away after playback stops.
  late VhFloatingPlayer? _last = widget.player;
  double _drag = 0;
  final _box = GlobalKey();
  VhFloatingBarController? _own;

  VhFloatingBarController get _peeks =>
      widget.controller ?? (_own ??= VhFloatingBarController());
  bool get _peeking => _peeks.peeking;
  bool get _held => widget.sheet?.isOpen ?? false;

  @override
  void initState() {
    super.initState();
    if (!widget.folded || widget.player == null) _peeks.drop();
    _peeks.addListener(_onPeek);
    _join(widget.sheet);
  }

  /// The peek began or ended, here or from the screen around the bar.
  void _onPeek() {
    if (!mounted) return;
    setState(() {});
    _animate(_fold, widget.folded && !_peeking ? 1 : 0);
  }

  void _join(VhPlayerSheetController? sheet) {
    sheet?.attachCard(_anchor, stop: () => _last?.onStop());
    sheet?.opened.addListener(_onSheet);
  }

  void _leave(VhPlayerSheetController? sheet) {
    sheet?.detachCard(_anchor);
    sheet?.opened.removeListener(_onSheet);
  }

  /// Where the card is, or where it will stand when nothing plays yet, and
  /// its cover in whatever shape the card has now.
  VhSheetAnchor? _anchor() {
    final box = _box.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final fold = widget.player == null ? 0.0 : _fold.value;
    final height = VhDock.bar + VhDock.bar * (1 - fold);
    final card = Rect.fromLTWH(
      0,
      box.size.height - height,
      box.size.width,
      height,
    ).shift(box.localToGlobal(Offset.zero));
    final side = lerpDouble(VhDock.coverCard, VhDock.coverRound, fold)!;
    final top = lerpDouble(
      height - VhDock.card + VhDock.coverInset,
      height - VhDock.bar / 2 - side / 2,
      fold,
    )!;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final left = rtl
        ? card.width - VhDock.coverInset - side
        : VhDock.coverInset;
    return VhSheetAnchor(
      card: card,
      cover: Rect.fromLTWH(card.left + left, card.top + top, side, side),
      coverRadius: lerpDouble(VhRadius.thumb, side / 2, fold)!,
    );
  }

  /// The player came out of the card, or went back into it: a peek waits
  /// meanwhile, then takes its full time again.
  void _onSheet() {
    if (!mounted) return;
    setState(() {});
    _held ? _peeks.pause() : _arm();
  }

  @override
  void didUpdateWidget(VhFloatingBar old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      (old.controller ?? _own)?.removeListener(_onPeek);
      _peeks.addListener(_onPeek);
    }
    if (old.sheet != widget.sheet) {
      _leave(old.sheet);
      _join(widget.sheet);
    }
    if (widget.player != null) _last = widget.player;
    if ((old.player == null) != (widget.player == null)) {
      _animate(_play, widget.player == null ? 0 : 1);
    }
    // A tab tap goes to that tab, and the player takes the shape that tab
    // gives it.
    if (old.selectedIndex != widget.selectedIndex ||
        !widget.folded ||
        widget.player == null) {
      _peeks.drop();
    }
    _animate(_fold, widget.folded && !_peeking ? 1 : 0);
  }

  @override
  void dispose() {
    _peeks.removeListener(_onPeek);
    _own?.dispose();
    _leave(widget.sheet);
    _play.dispose();
    _fold.dispose();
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

  bool get _hold => _held || MediaQuery.accessibleNavigationOf(context);

  void _peek() => _peeks.peek(hold: _hold);

  /// Starts the wait before the card folds again, from the beginning.
  void _arm() => _peeks.arm(hold: _hold);

  void _endPeek() => _peeks.fold();

  void _dragEnd(DragEndDetails details) {
    final fling =
        (details.primaryVelocity ?? 0) > VhMotion.dismissFlingVelocity;
    if (_drag > VhDock.bar / 2 || fling) _last?.onStop();
    _drag = 0;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final solid = MediaQuery.highContrastOf(context);
    final width = math.min(
      VhDock.maxWidth,
      media.size.width -
          2 * VhDock.side -
          media.padding.left -
          media.padding.right,
    );
    final sheet = widget.sheet;
    // Built once here rather than on every frame of a motion.
    final tabs = VhFloatingTabs(
      items: widget.items,
      selectedIndex: widget.selectedIndex,
      onSelected: (i) {
        // The tab already chosen folds a peeking player back.
        if (i == widget.selectedIndex) _endPeek();
        widget.onSelected(i);
      },
    );
    Widget card = AnimatedBuilder(
      animation: Listenable.merge([_play, _fold, ?sheet?.position]),
      builder: (context, _) {
        final r = sheet?.position.value ?? 0;
        final open = r.clamp(0.0, 1.0);
        final shape = r == 0 ? null : sheet!.geometry;
        Widget face = VhFloatingCard(
          width: width,
          play: _play.value,
          fold: _fold.value,
          player: _last,
          onPeek: _peek,
          onDrag: sheet == null ? (d) => _drag += d.delta.dy : null,
          onDragEnd: sheet == null ? _dragEnd : null,
          open: open,
          held: r != 0,
          rise: shape == null || open == 0
              ? 0
              : shape.card.top - shape.panel(r).top,
          tabs: tabs,
        );
        // Once the player is out its panel carries the blurred surface, and
        // the card's row and tabs move past the card's own edges.
        face = ClipRRect(
          borderRadius: BorderRadius.circular(VhDock.bar / 2),
          clipBehavior: open > 0 ? Clip.none : Clip.antiAlias,
          child: solid
              ? face
              : BackdropFilter(
                  enabled: open == 0,
                  filter: ImageFilter.blur(
                    sigmaX: VhDock.blur,
                    sigmaY: VhDock.blur,
                  ),
                  child: face,
                ),
        );
        return IgnorePointer(
          ignoring: open > 0,
          child: ExcludeSemantics(
            excluding: open > 0,
            child: Transform.translate(
              offset: Offset(0, shape?.sink(r) ?? 0),
              child: face,
            ),
          ),
        );
      },
    );
    // One drag for the whole card; the taps inside it keep theirs.
    final drags =
        sheet != null && widget.player != null && !(widget.folded && !_peeking);
    card = GestureDetector(
      onVerticalDragStart: drags ? (_) => sheet.dragStart() : null,
      onVerticalDragUpdate: drags ? (d) => sheet.dragUpdate(d.delta.dy) : null,
      onVerticalDragEnd: drags
          ? (d) => sheet.dragEnd(d.velocity.pixelsPerSecond.dy)
          : null,
      child: card,
    );
    card = VhCardHint(
      hint: widget.stopHint,
      listen: Listenable.merge([_play, _fold, ?sheet?.opened]),
      ready: () =>
          widget.player != null &&
          _play.value == 1 &&
          _fold.value == 0 &&
          !_held,
      width: width,
      sheet: sheet,
      child: card,
    );
    card = VhPeekGuard(
      peeking: _peeking && !_held,
      onFold: _endPeek,
      onTouch: _arm,
      child: card,
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: VhDock.maxTextScale,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          VhDock.side + media.padding.left,
          0,
          VhDock.side + media.padding.right,
          VhDock.lift + media.padding.bottom,
        ),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: SizedBox(key: _box, width: width, child: card),
        ),
      ),
    );
  }
}
