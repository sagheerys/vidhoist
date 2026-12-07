import 'package:flutter/material.dart';

import '../theme/vh_theme.dart';
import '../tokens/tokens.dart';
import 'vh_polish.dart';
import 'vh_desktop_app.dart';
import 'vh_bottom_bar.dart';
import 'vh_fab.dart' show VhBesideCardFabLocation;
import 'vh_rail_layout.dart';

import '../icons/vh_icon.dart';
import '../icons/vh_icon_data.dart';

/// Window size classes, after Material 3's own breakpoints.
///
/// **Measured on the window, not the device**: a tablet in split screen
/// gives the app a phone's width, and must get the phone layout with it.
enum VhWindowClass {
  /// Under 600 points: every phone. The layout every screen was built for.
  compact,

  /// 600 to 839: a small tablet upright, an open foldable, a large tablet
  /// in split screen.
  medium,

  /// 840 and wider: a tablet on its side, a large tablet.
  expanded,

  /// 960 and wider **in the Windows app only** (see [VhDesktopApp]). A
  /// phone app never reaches it however wide its window, so nothing built
  /// for this class can leak into the phone app.
  desktop,
}

abstract final class VhBreakpoint {
  static const double medium = 600;
  static const double expanded = 840;

  /// The narrowest the Windows app lays out for; its window cannot be made
  /// smaller (measured after the interface zoom).
  static const double desktop = 960;

  /// The shorter side from which a window is a tablet's rather than a
  /// phone's. Well below Android's 600 on purpose: a common 8-inch tablet
  /// (800x1280 pixels at 216 dpi) is 593 points across, and on its side
  /// the three-button bar leaves the app a window only 544 points high
  /// (measured 2026-10-10). The largest phones stop near 480, so the line
  /// still never reaches a phone.
  static const double tabletSide = 520;

  /// The widest a column of rows or settings may grow. Past it a row's
  /// title sits far from its trailing button and lines get too long to
  /// scan.
  static const double readable = 720;

  /// The widest the audio player's cover, slider and buttons may spread.
  static const double player = 560;

  /// The widest a tile in a two-up grid may grow. Every phone, down to 320
  /// points, still fits exactly two; a wider window gains columns.
  static const double gridTile = 240;

  /// A panel beside wide content, such as a clip's details beside its
  /// video on a tablet held sideways.
  static const double sidePanel = 400;

  /// The narrowest a column of large cards may get on a tablet. A wider
  /// library gains columns rather than wider cards, so a cover never fills
  /// the screen on its own.
  static const double cardColumn = 300;

  /// The same for compact rows, which need a little more room for a title.
  static const double compactColumn = 320;

  static VhWindowClass classOf(double width, {bool desktopApp = false}) =>
      desktopApp && width >= desktop
      ? VhWindowClass.desktop
      : width >= expanded
      ? VhWindowClass.expanded
      : width >= medium
      ? VhWindowClass.medium
      : VhWindowClass.compact;
}

extension VhWindowClassOf on BuildContext {
  VhWindowClass get windowClass => VhBreakpoint.classOf(
    MediaQuery.sizeOf(this).width,
    desktopApp: VhDesktopApp.isDesktop(this),
  );
}

/// Centres [child] in at most [maxWidth] points.
///
/// On a phone the window is narrower than [maxWidth] and this is a no-op,
/// which is the point: phones keep exactly the layout they had.
class VhReadableWidth extends StatelessWidget {
  const VhReadableWidth({
    super.key,
    required this.child,
    this.maxWidth = VhBreakpoint.readable,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    // As tall as the child, never taller: in the bottom bar's slot an
    // `Align` would otherwise take the whole screen's height.
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// One destination of the shell, drawn as a bottom bar item on a phone and
/// as a rail item from medium width.
class VhNavItem {
  const VhNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.shortLabel,
    this.badge = 0,
    this.dot,
  });

  final VhIconData icon;
  final VhIconData selectedIcon;
  final String label;

  /// The name the phone's floating bar shows beside the chosen icon, where
  /// [label] is too long for its narrow capsule in some languages; the
  /// full [label] stays in the tooltip and for a screen reader.
  final String? shortLabel;

  /// A count on the icon, such as the downloads running on the paired
  /// computer; none at zero.
  final int badge;

  /// A dot on the icon, for something waiting there that has no count,
  /// such as an update; this text says what, to a screen reader.
  final String? dot;
}

/// [icon] with [item]'s count over its corner, in the accent: a queue is
/// news, not an alarm, so not Material's red.
Widget vhNavBadge(BuildContext context, VhNavItem item, Widget icon) {
  final p = VhThemeX.of(context).palette;
  if (item.badge <= 0) {
    final dot = item.dot;
    if (dot == null) return icon;
    return Semantics(
      label: dot,
      child: Badge(backgroundColor: p.accent, child: icon),
    );
  }
  return Badge(
    label: Text(
      item.badge > 99 ? '99+' : '${item.badge}',
      textDirection: TextDirection.ltr,
    ),
    backgroundColor: p.accent,
    textColor: p.onAccent,
    child: icon,
  );
}

/// The shell's frame: **a bar on a phone, a side rail from medium width**.
/// The app gives the phone the floating [dock]; the plain bottom bar is
/// what is drawn without one.
///
/// A bar stretched across a tablet puts three icons a hand apart,
/// and its height comes out of a screen that is short when held sideways.
/// The rail sits on the reading side (the right in Arabic, since `Row`
/// follows the text direction) and gives the height back to the content.
///
/// [bottomAccessories] stay at the bottom in both shapes, under the content
/// and not under the rail, where neither [dock] nor [railDock] is given.
///
/// [dock], when given, replaces the bar and the accessories on a phone: a
/// floating bar the content scrolls under. Its height, the system's inset
/// included, becomes the content's bottom padding, so every list that
/// keeps its last row clear of [MediaQuery.paddingOf] (see
/// [vhFabClearance]) keeps it clear of the bar, and the floating button
/// rides above it as it grows and shrinks.
/// [endPane] (the player panel) stands on the far side of the content on a
/// tablet held sideways; the app passes it only when it should show.
///
/// [railDock], when given, replaces the accessories beside the rail: the
/// tablet's floating player card (`VhRailPlayer`), laid over the whole
/// body so it can stand in the content column and fold to the foot of the
/// rail, told where the content is by a [VhRailLayout]. Nothing then sits
/// under the content, which runs to the screen's edge with the system's
/// inset as its bottom padding, as on the phone; the floating button
/// stands beside the card at the content's end corner
/// ([VhBesideCardFabLocation]), and every list keeps clear of both by
/// [vhFabClearance].
class VhAdaptiveScaffold extends StatelessWidget {
  const VhAdaptiveScaffold({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.body,
    this.floatingActionButton,
    this.floatingActionButtonAnimator,
    this.bottomAccessories = const [],
    this.endPane,
    this.dock,
    this.railDock,
  });

  final List<VhNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget body;
  final Widget? floatingActionButton;
  final FloatingActionButtonAnimator? floatingActionButtonAnimator;
  final List<Widget> bottomAccessories;
  final Widget? endPane;
  final Widget? dock;
  final Widget? railDock;

  /// The room kept at the rail's foot for the folded player: its ring,
  /// lifted off the system's strip as the phone's bar is.
  static const double railFoot = VhDock.ring + VhDock.lift;
  static const railFootKey = ValueKey('rail-foot');

  /// Whether the rail replaces the bar. **The shorter side decides too**: a
  /// phone turned sideways inside the video player is wider than 600 but
  /// still a phone, and the shell under the player must not switch shape.
  static bool hasRail(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width >= VhBreakpoint.medium &&
        size.shortestSide >= VhBreakpoint.tabletSide;
  }

  /// Whether there is room for [endPane] beside the content.
  static bool hasEndPane(BuildContext context) =>
      hasRail(context) &&
      MediaQuery.sizeOf(context).width >= VhBreakpoint.expanded;

  @override
  Widget build(BuildContext context) {
    if (!hasRail(context) && dock != null) {
      return Scaffold(
        body: body,
        extendBody: true,
        floatingActionButton: floatingActionButton,
        floatingActionButtonAnimator: floatingActionButtonAnimator,
        bottomNavigationBar: dock,
      );
    }
    if (!hasRail(context)) {
      return Scaffold(
        body: body,
        floatingActionButton: floatingActionButton,
        floatingActionButtonAnimator: floatingActionButtonAnimator,
        // The accessories sit **above** the bar inside the same slot, so
        // Scaffold counts their height and lifts the add button over them.
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [...bottomAccessories, _bar()],
        ),
      );
    }
    final palette = VhThemeX.of(context).palette;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final pane = hasEndPane(context) ? endPane : null;
    Widget railSide(Widget child) => SafeArea(
      top: false,
      bottom: false,
      right: rtl,
      left: !rtl,
      child: child,
    );
    final shift = pane == null ? 0.0 : VhBreakpoint.sidePanel + 1;
    final row = Row(
      children: [
        railSide(_rail(footer: railDock != null)),
        VerticalDivider(width: 1, thickness: 1, color: palette.line),
        Expanded(child: body),
        if (pane != null) ...[
          VerticalDivider(width: 1, thickness: 1, color: palette.line),
          SizedBox(
            width: VhBreakpoint.sidePanel,
            // Clear of the system's strip, as the content's own lists are.
            child: railDock == null
                ? pane
                : SafeArea(top: false, left: false, right: false, child: pane),
          ),
        ],
      ],
    );
    if (railDock case final dock?) {
      final padding = MediaQuery.paddingOf(context);
      final inset = rtl ? padding.right : padding.left;
      return Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: row),
            Positioned.fill(
              child: VhRailLayout(
                railInset: inset,
                rail: inset + VhRail.width + 1,
                pane: shift,
                child: dock,
              ),
            ),
          ],
        ),
        floatingActionButton: floatingActionButton,
        floatingActionButtonAnimator: floatingActionButtonAnimator,
        floatingActionButtonLocation: VhBesideCardFabLocation(shift),
      );
    }
    return Scaffold(
      body: row,
      floatingActionButton: floatingActionButton,
      floatingActionButtonAnimator: floatingActionButtonAnimator,
      // The add button belongs to the content: with the panel showing it
      // moves off the panel, to the content's own corner.
      floatingActionButtonLocation: pane == null ? null : _BesidePaneFab(shift),
      // Without the bottom bar nothing else keeps the content clear of the
      // system's gesture area, so this slot does it even when empty.
      bottomNavigationBar: SafeArea(
        top: false,
        child: Row(
          children: [
            railSide(const SizedBox(width: VhRail.width + 1)),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: bottomAccessories,
              ),
            ),
            if (pane != null) const SizedBox(width: VhBreakpoint.sidePanel + 1),
          ],
        ),
      ),
    );
  }

  Widget _bar() => VhBottomBar(
    items: items,
    selectedIndex: selectedIndex,
    onSelected: onSelected,
  );

  /// The rail's tabs, from the top. With [footer], room is kept at its foot
  /// for the round cover the floating player folds into (see
  /// [VhRailLayout]), and the tabs scroll when they need more than is left:
  /// drawn over the rail, the cover ran over the last tab on a short tablet
  /// held sideways with the text enlarged, and took its taps.
  NavigationRail _rail({bool footer = false}) => NavigationRail(
    selectedIndex: selectedIndex,
    onDestinationSelected: onSelected,
    labelType: NavigationRailLabelType.all,
    groupAlignment: -1,
    scrollable: footer,
    trailingAtBottom: footer,
    trailing: footer
        ? const SizedBox(key: railFootKey, height: railFoot)
        : null,
    minWidth: VhRail.width,
    destinations: [
      for (final item in items)
        NavigationRailDestination(
          icon: Builder(
            builder: (context) => vhNavBadge(context, item, VhIcon(item.icon)),
          ),
          // Built afresh each time it is chosen, so it pulses as it comes.
          selectedIcon: Builder(
            builder: (context) => VhChosenPulse(
              active: true,
              onMount: true,
              child: vhNavBadge(context, item, VhIcon(item.selectedIcon)),
            ),
          ),
          label: Text(item.label),
          padding: const EdgeInsets.symmetric(vertical: VhSpace.xs),
        ),
    ],
  );
}

/// The end corner of the content rather than of the screen: shifted past a
/// pane standing at the end edge.
class _BesidePaneFab extends FloatingActionButtonLocation {
  const _BesidePaneFab(this.shift);

  final double shift;

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final base = FloatingActionButtonLocation.endFloat.getOffset(
      scaffoldGeometry,
    );
    final rtl = scaffoldGeometry.textDirection == TextDirection.rtl;
    return base.translate(rtl ? shift : -shift, 0);
  }
}
