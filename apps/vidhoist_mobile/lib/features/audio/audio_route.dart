import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:vh_ui/vh_ui.dart';

import 'audio_screen.dart';

/// The phone's music player: one sheet that comes out of the floating card
/// and goes back into it (see [VhPlayerSheet]), mounted by the shell.
final playerSheet = VhPlayerSheetController();

/// Opens the music player from anywhere: on a phone the sheet comes out of
/// the card, so the player is the same object however it was reached; on
/// a tablet it is the `/audio` page.
///
/// [atOnce] when the player was already open in the other shape and the
/// window has just changed (an 8-inch tablet turned on its side): it is
/// there at once rather than rising again.
void openPlayer(BuildContext context, {bool atOnce = false}) {
  if (VhAdaptiveScaffold.hasRail(context)) {
    GoRouter.of(context).push('/audio', extra: atOnce ? _atOnce : null);
  } else if (atOnce) {
    playerSheet.snap(open: true);
  } else {
    playerSheet.open();
  }
}

/// Marks a push of the player's page that should not rise.
const _atOnce = 'player-at-once';

/// The tablet's player pages built so far, by their key. One of them built
/// again for a phone is the same open player after the window changed
/// shape, which then stays open as the sheet instead of rising out of the
/// card again.
final _tabletPages = <LocalKey>{};

/// The music player's page (`/audio`), for a tablet: it **rises like a
/// sheet**, non-opaque, so dragging it down shows the screen behind it
/// rather than a black ground.
///
/// On a phone the address only opens the sheet: the page lets go of itself
/// at once, so the player is never a second, separate screen there.
Page<void> audioPage(BuildContext context, GoRouterState state) {
  if (!VhAdaptiveScaffold.hasRail(context)) {
    return CustomTransitionPage<void>(
      key: state.pageKey,
      opaque: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      transitionsBuilder: (_, _, _, child) => child,
      child: _OpensSheet(atOnce: _tabletPages.remove(state.pageKey)),
    );
  }
  _tabletPages.add(state.pageKey);
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: const AudioScreen(),
    opaque: false,
    transitionDuration: state.extra == _atOnce
        ? Duration.zero
        : VhMotion.sheetPage,
    reverseTransitionDuration: VhMotion.leave,
    transitionsBuilder: vhSheetPageTransition,
  );
}

class _OpensSheet extends StatefulWidget {
  const _OpensSheet({required this.atOnce});

  final bool atOnce;

  @override
  State<_OpensSheet> createState() => _OpensSheetState();
}

class _OpensSheetState extends State<_OpensSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = GoRouter.of(context);
      // Reached with nothing beneath, as from a link: the library first.
      router.canPop() ? router.pop() : router.go('/');
      widget.atOnce ? playerSheet.snap(open: true) : playerSheet.open();
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
