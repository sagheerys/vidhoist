import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/vh_theme.dart';
import '../tokens/tokens.dart';
import 'vh_motion.dart';
import 'vh_polish.dart';
import 'vh_adaptive.dart' show VhAdaptiveScaffold;

import '../icons/vh_icon_data.dart';
import '../icons/vh_icons.dart';

/// The room a scrolling list keeps under its last row on a screen with a
/// floating button, so that row can be scrolled clear of the button and
/// still be tapped.
///
/// The button stands its margin above the bottom padding and is at most
/// Material's 56 high, so the list ends a margin above its top. On a phone
/// the bottom padding is the floating bar's whole height, the system's
/// inset included ([VhAdaptiveScaffold.dock]), so this grows by the
/// player's row while something plays and shrinks back when it stops.
///
/// Beside the tablet's rail the button stands beside the floating player
/// card, at its height, so the list keeps clear of the card's band and a
/// margin: the same room whether anything plays or not, so the last row
/// never jumps when playback starts.
double vhFabClearance(BuildContext context) {
  final inset = MediaQuery.paddingOf(context).bottom;
  if (VhAdaptiveScaffold.hasRail(context)) {
    return VhDock.lift + VhDock.bar + VhDock.side + inset;
  }
  return VhDock.add + 2 * kFloatingActionButtonMargin + inset;
}

/// The room under the last row on a screen with no floating button, such
/// as Settings: a margin above the floating bar, or above the system's
/// inset where there is none.
double vhBarClearance(BuildContext context) =>
    VhSpace.xl + MediaQuery.paddingOf(context).bottom;

/// **Where a screen's own floating button stands inside the phone's
/// shell**: the end corner, [VhDock.addGap] above the floating bar, as the
/// shell's add button stands. [clearance] is the screen's bottom padding,
/// `MediaQuery.paddingOf(context).bottom`, which inside the shell is the
/// bar's whole height and grows with the player card.
///
/// Scaffold's own corner leaves the bottom padding out when it places the
/// button (it keeps only the system's inset), so a button on a screen
/// under the shell stood behind the bar. Never lower than that corner,
/// which still rises over a snack bar.
class VhAboveBarFabLocation extends FloatingActionButtonLocation {
  const VhAboveBarFabLocation(this.clearance);

  final double clearance;

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final corner = FloatingActionButtonLocation.endFloat.getOffset(
      scaffoldGeometry,
    );
    final above =
        scaffoldGeometry.scaffoldSize.height -
        clearance -
        VhDock.addGap -
        scaffoldGeometry.floatingActionButtonSize.height;
    return Offset(corner.dx, above < corner.dy ? above : corner.dy);
  }

  @override
  bool operator ==(Object other) =>
      other is VhAboveBarFabLocation && other.clearance == clearance;

  @override
  int get hashCode => clearance.hashCode;
}

/// **Where a floating button stands beside the tablet's rail**: the
/// content's end corner, centred on the band the floating player card
/// takes, so it stands beside the card rather than above it and does not
/// move when playback starts or stops. [shift] moves it past a pane
/// standing at the end edge, so it stays on the content's own corner.
///
/// Its lower edge is what stays put: the add button grows upward when its
/// clipboard bubble rises over it. Over a snack bar it rises with
/// Scaffold's own corner.
class VhBesideCardFabLocation extends FloatingActionButtonLocation {
  const VhBesideCardFabLocation([this.shift = 0]);

  final double shift;

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final corner = FloatingActionButtonLocation.endFloat.getOffset(
      scaffoldGeometry,
    );
    final rtl = scaffoldGeometry.textDirection == TextDirection.rtl;
    // Above the keyboard when it is up, else above the system's own strip,
    // as Scaffold's corner reckons both.
    final content = scaffoldGeometry.contentBottom;
    final below = scaffoldGeometry.scaffoldSize.height - content;
    final strip = math.max(0.0, scaffoldGeometry.minViewPadding.bottom - below);
    final bottom =
        content - strip - VhDock.lift - (VhDock.bar - VhDock.add) / 2;
    var top = bottom - scaffoldGeometry.floatingActionButtonSize.height;
    if (scaffoldGeometry.snackBarSize.height > 0 && corner.dy < top) {
      top = corner.dy;
    }
    return Offset(corner.dx + (rtl ? shift : -shift), top);
  }

  @override
  bool operator ==(Object other) =>
      other is VhBesideCardFabLocation && other.shift == shift;

  @override
  int get hashCode => shift.hashCode;
}

/// The approved "add link" button: a rounded rectangular FAB in the accent
/// colour with a translucent icon box. Its label and icon change when a
/// link is waiting in the clipboard.
class VhFab extends StatelessWidget {
  const VhFab({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = VhIcons.plus,
    this.highlighted = false,
  });

  final String label;
  final VoidCallback onPressed;
  final VhIconData icon;

  /// The "link ready to paste" state: a paste icon and a colour pulse.
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final duration = vhMotionDuration(context, VhMotion.tap);
    // The theme's text font, which follows the language.
    final labelStyle = Theme.of(context).textTheme.labelLarge!.copyWith(
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
      color: p.onAccent,
    );
    // **The swap between "add link" and "link ready" is animated** (polish
    // 2026-09-04): the colour dissolves, the icons trade places and the
    // width stretches with the label. All three used to jump at once the
    // moment something was copied.
    // **A bound on the width, because nothing else gives it one.** The
    // Scaffold's floating slot lets this button grow as wide as its label
    // wants, so a long label at a large text scale walks off the right of
    // a narrow screen: "Follow a channel" at ×1.3 on 320dp overflowed by
    // 35 pixels (device matrix, 2026-09-20). Today's shipped labels are
    // short enough, but more languages are planned whose words are not.
    final media = MediaQuery.of(context);
    final maxWidth = media.size.width - VhSpace.pagePad * 2;

    return VhPressable(
      child: AnimatedContainer(
        duration: duration,
        curve: VhMotion.entrance,
        decoration: BoxDecoration(
          color: highlighted ? p.accentDeep : p.accent,
          borderRadius: BorderRadius.circular(VhRadius.fab),
          boxShadow: VhShadow.float,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(VhRadius.fab),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(VhRadius.fab),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                VhSpace.md + 1,
                VhSpace.md + 1,
                VhSpace.xl,
                VhSpace.md + 1,
              ),
              child: AnimatedSize(
                duration: duration,
                curve: VhMotion.entrance,
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // The glyph alone: a tinted square inside the button
                      // was a box within a box.
                      VhIconSwap(
                        icon: highlighted ? VhIcons.paste : icon,
                        size: 20,
                        color: p.onAccent,
                      ),
                      const SizedBox(width: VhSpace.sm),
                      // **Flexible, so the label yields before the row
                      // does.** The icon keeps its size; only the words
                      // are shortened, and only on the screens where they
                      // would not have fitted at all.
                      Flexible(
                        child: VhAnimatedSwap(
                          child: Text(
                            label,
                            key: ValueKey(label),
                            style: labelStyle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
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
