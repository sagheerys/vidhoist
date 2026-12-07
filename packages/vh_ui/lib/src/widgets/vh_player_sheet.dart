import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent;

import '../theme/vh_theme_x.dart';
import '../tokens/tokens.dart';
import 'vh_page_motion.dart';
import 'vh_player_sheet_controller.dart';
import 'vh_sheet_panel.dart';
import 'vh_sheet_parts.dart';

/// **The phone's music player as one object that comes out of the
/// floating card**: not a page pushed over the screen but a layer that is
/// always there while the app runs, so opening never builds the player or
/// loads its pictures in the middle of the motion.
///
/// [page] is the screen behind, which steps back as the player opens and
/// is held still meanwhile. The panel grows from the card's rectangle to
/// the whole screen, keeping the card's corners until the very end; the
/// card's blurred surface gives way early to the player's opaque ground.
/// [player] stays pinned to the screen and is uncovered by the growing
/// panel like a window, its parts coming in from the bottom up (see
/// [VhSheetSection]), while [cover] flies from the card's cover to the
/// big one. The card itself lets its row ride the panel's top edge and its
/// tabs drop away (see `VhFloatingBar`).
///
/// A finger moves the panel one to one: a drag down anywhere on the open
/// player takes it back toward the card, and a finger landing on it while
/// it moves holds it there. Back, Android's back swipe included, folds it
/// into the card. When [active] turns false (playback ended) it folds.
class VhPlayerSheet extends StatefulWidget {
  const VhPlayerSheet({
    super.key,
    required this.controller,
    required this.page,
    required this.player,
    this.cover,
    this.active = true,
  });

  final VhPlayerSheetController controller;
  final Widget page;
  final Widget player;
  final VhSheetCover? cover;
  final bool active;

  static const panelKey = VhSheetPanel.panelKey;
  static const flightKey = VhSheetPanel.flightKey;
  static const behindKey = ValueKey('sheet-behind');

  @override
  State<VhPlayerSheet> createState() => _VhPlayerSheetState();
}

class _VhPlayerSheetState extends State<VhPlayerSheet>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  ModalRoute<dynamic>? _route;
  bool _reduced = false;

  VhPlayerSheetController get _sheet => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _attach();
  }

  void _attach() => _sheet.attachStage(
    this,
    size: () => _box?.size ?? MediaQuery.sizeOf(context),
    origin: () => _box?.localToGlobal(Offset.zero) ?? Offset.zero,
    reduced: () => _reduced,
  );

  RenderBox? get _box {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize ? box : null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    _reduced = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(VhPlayerSheet old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.detachStage(this);
      _attach();
    }
    if (!widget.active && _sheet.isOpen) _sheet.close();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sheet.detachStage(this);
    super.dispose();
  }

  /// Only while nothing is open over the screen this sheet is on: a sheet
  /// or a dialog opened from the player takes Back first.
  bool get _inFront => _sheet.isOpen && (_route?.isCurrent ?? true);

  Future<bool> _back() async {
    if (!_inFront) return false;
    _sheet.close();
    return true;
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_inFront) return false;
    _sheet.backStart();
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      _sheet.backUpdate(backEvent.progress);

  @override
  void handleCancelBackGesture() => _sheet.backCancel();

  @override
  void handleCommitBackGesture() => _sheet.backCommit();

  @override
  Widget build(BuildContext context) {
    // The player covers the whole screen, the floating bar's room
    // included, which the screen around it adds to the bottom padding.
    final media = MediaQuery.of(context);
    final player = MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(bottom: media.viewPadding.bottom),
      ),
      child: widget.player,
    );
    Widget stage = Stack(
      fit: StackFit.expand,
      children: [
        _Behind(sheet: _sheet, child: widget.page),
        VhSheetPanel(sheet: _sheet, player: player, cover: widget.cover),
      ],
    );
    // Telling the system that Back is the app's to handle while the player
    // is out, so it is not taken as leaving the app.
    stage = ValueListenableBuilder<bool>(
      valueListenable: _sheet.opened,
      child: stage,
      builder: (context, open, child) => PopScope(
        canPop: !open,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: child!,
      ),
    );
    // Under the app's router, Back reaches listeners before any page is
    // popped, so a page open behind the player stays where it is.
    return Router.maybeOf(context) == null
        ? stage
        : BackButtonListener(onBackButtonPressed: _back, child: stage);
  }
}

/// The screen behind the player: stepping back and dimming as the player
/// opens, held as a still picture meanwhile, and out of reach of touch and
/// of screen readers while the player is out.
class _Behind extends StatelessWidget {
  const _Behind({required this.sheet, required this.child});

  final VhPlayerSheetController sheet;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ground = VhThemeX.of(context).palette.bg;
    return ValueListenableBuilder<bool>(
      key: VhPlayerSheet.behindKey,
      valueListenable: sheet.opened,
      child: RepaintBoundary(child: child),
      builder: (context, open, page) => IgnorePointer(
        ignoring: open,
        child: ExcludeSemantics(
          excluding: open,
          child: TickerMode(
            enabled: !open,
            child: ValueListenableBuilder<double>(
              valueListenable: sheet.progress,
              child: page,
              builder: (context, p, page) => Transform.scale(
                scale: 1 - (1 - VhMotion.recede) * p,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    VhCorners.mobile.sheet * p,
                  ),
                  clipBehavior: p > 0 ? Clip.antiAlias : Clip.none,
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      color: ground.withValues(
                        alpha: VhSlidePageTransition.dim * p,
                      ),
                    ),
                    child: page,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
