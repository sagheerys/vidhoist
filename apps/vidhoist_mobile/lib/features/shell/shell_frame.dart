import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';

import '../../di.dart';
import '../audio/audio_route.dart';
import '../audio/audio_screen.dart';
import '../pc/pc_follow.dart';
import '../pc/pc_pairing_store.dart';
import '../player/playback_providers.dart';
import '../update/update_state.dart';
import 'shell_add_button.dart';
import 'shell_tabs.dart';
import 'stop_hint.dart';

/// **The frame around the shell's screens**: the tabs, the music player
/// and the round add button, in the phone's shape or the tablet's.
///
/// On a phone the tabs float over the content in a pill, the player rides
/// in it as a card that the full player comes out of as a sheet, and the
/// add button rides above it. On a tablet the rail holds the tabs, the
/// player floats as a card of its own in the content column with the add
/// button beside it, and opens as the `/audio` page or, on a tablet held
/// sideways, as the panel beside the content. In Settings the player folds
/// into a round cover with its progress ring in the navigation: at the
/// pill's start, or at the foot of the rail.
///
/// An 8-inch tablet changes from one shape to the other when it is turned,
/// so whatever the player was doing carries over: still playing, still
/// folded or peeking out (the peek is kept in [VhFloatingBarController],
/// above both shapes), and still open, as the sheet or as the page.
class ShellFrame extends ConsumerStatefulWidget {
  const ShellFrame({
    super.key,
    required this.branch,
    required this.onBranch,
    required this.child,
  });

  /// The [ShellBranch] showing.
  final int branch;
  final ValueChanged<int> onBranch;

  /// The screens.
  final Widget child;

  @override
  ConsumerState<ShellFrame> createState() => _ShellFrameState();
}

class _ShellFrameState extends ConsumerState<ShellFrame> {
  /// The player panel folded away by hand, for this run. The floating card
  /// stands in for it until it is unfolded.
  bool _panelFolded = false;

  /// Folds the player back when it peeks out in Settings and the list
  /// there is scrolled.
  final _dock = VhFloatingBarController();

  bool? _phone;

  @override
  void dispose() {
    _dock.dispose();
    super.dispose();
  }

  /// The window has just changed from the phone's shape to the tablet's
  /// with the player's sheet open: the tablet's player page takes its
  /// place at once. The other way is handled by the page itself (see
  /// `audioPage`).
  void _carryOpenPlayer(bool phone) {
    final was = _phone;
    _phone = phone;
    if (was != true || phone || !playerSheet.isOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      playerSheet.snap(open: false);
      openPlayer(context, atOnce: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.vhl;
    final handler = ref.watch(audioHandlerProvider);
    final tabs = shellTabs(paired: ref.watch(pcPairingProvider) != null);
    final roomForPanel = VhAdaptiveScaffold.hasEndPane(context);
    final phone = !VhAdaptiveScaffold.hasRail(context);
    _carryOpenPlayer(phone);
    final items = shellNavItems(
      l10n,
      tabs,
      pcRunning: ref.watch(pcRunningProvider),
      updatePending: ref.watch(updatePendingProvider),
    );
    final branch = widget.branch;
    final selected = tabs.contains(branch) ? tabs.indexOf(branch) : 0;
    void select(int i) => widget.onBranch(tabs[i]);
    final settings = branch == ShellBranch.settings;
    final page = NotificationListener<UserScrollNotification>(
      onNotification: (_) {
        _dock.fold();
        return false;
      },
      child: widget.child,
    );
    return StreamBuilder(
      stream: handler.mediaItem,
      initialData: handler.mediaItem.value,
      builder: (context, playing) {
        // **The player panel** takes the card's place beside the content on
        // a tablet held sideways; settings has neither.
        final panel =
            !settings && playing.data != null && !_panelFolded && roomForPanel;
        return VhAdaptiveScaffold(
          endPane: panel
              ? VhNowPlayingPanel(
                  handler: handler,
                  artwork: artworkBuilderFor(ref),
                  cover: coverBuilderFor(ref),
                  showSourceChip: false,
                  onOpen: () => openPlayer(context),
                  onCollapse: () => setState(() => _panelFolded = true),
                )
              : null,
          items: items,
          selectedIndex: selected,
          onSelected: select,
          // On a phone the music player is a sheet over the screens, which
          // comes out of the floating card and goes back into it.
          body: phone
              ? VhPlayerSheet(
                  controller: playerSheet,
                  active: playing.data != null,
                  page: page,
                  player: AudioScreen(sheet: playerSheet),
                  cover: VhSheetCover(
                    picture: VhPlayerCover(
                      handler: handler,
                      artwork: coverBuilderFor(ref),
                    ),
                    radius: VhTiltedArtwork.plateRadius,
                    angle: VhTiltedArtwork.tilt,
                  ),
                )
              : page,
          floatingActionButtonAnimator:
              FloatingActionButtonAnimator.noAnimation,
          // Always mounted and faded out rather than removed: Scaffold's own
          // animator turns a button on its way in, which looked strange.
          floatingActionButton: VhHiddenUnderRoutes(
            // It hides under any sheet or dialog: it used to cover the "about
            // this clip" link and crowd the bottom sheets' actions.
            visible: !settings,
            // The same button in both shapes, so a bubble already shown for
            // a link does not rise again when the tablet is turned. With no
            // sheet on a tablet, the rider stays still.
            child: VhSheetRider(
              sheet: playerSheet,
              child: ShellAddButton(bubbleAllowed: !settings),
            ),
          ),
          dock: phone
              ? VhPlayerDock(
                  handler: handler,
                  items: items,
                  selectedIndex: selected,
                  onSelected: select,
                  folded: settings,
                  controller: _dock,
                  sheet: playerSheet,
                  // Once, the first time the card comes: the card has no
                  // close button, so how to stop playing is shown.
                  stopHint: stopHintFor(ref, l10n),
                  // The square cover builder: it picks the wide YouTube
                  // picture, since the letterboxed one shows black bands
                  // when cropped to a square.
                  artwork: coverBuilderFor(ref),
                  onOpen: () => openPlayer(context),
                )
              : null,
          railDock: phone
              ? null
              : VhRailPlayerDock(
                  handler: handler,
                  folded: settings,
                  hidden: panel,
                  controller: _dock,
                  // Shown once, whichever card comes first: neither has a
                  // close button.
                  stopHint: stopHintFor(ref, l10n),
                  artwork: coverBuilderFor(ref),
                  onOpen: () => openPlayer(context),
                  onExpand: roomForPanel
                      ? () => setState(() => _panelFolded = false)
                      : null,
                ),
        );
      },
    );
  }
}
