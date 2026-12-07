import 'package:flutter/material.dart';
import 'package:vh_ui/vh_ui.dart';

import 'context_menu.dart';

/// The sidebar's add button: the accent, with the label when wide.
class SidebarAddButton extends StatelessWidget {
  const SidebarAddButton({
    super.key,
    required this.narrow,
    required this.label,
    required this.onTap,
    this.paste = false,
  });

  final bool narrow;
  final String label;
  final VoidCallback? onTap;

  /// A copied link is waiting: the glyph is "paste" instead of the plus,
  /// as on the phone's button, so the narrow sidebar says it too. The
  /// caller gives the matching [label].
  final bool paste;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final ink = onTap == null ? p.ink3 : p.onAccent;
    // The two glyphs trade places rather than jump when a link is copied.
    final plus = VhIconSwap(
      icon: paste ? VhIcons.paste : VhIcons.plus,
      size: VhDensity.desktop.icon,
      color: ink,
    );
    return VhShortcutTooltip(
      message: label,
      shortcut: 'Ctrl+V',
      // Its own name when narrow, where only the glyph shows: the tooltip
      // says nothing to a screen reader.
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: narrow ? label : null,
        child: _face(context, ink, plus),
      ),
    );
  }

  Widget _face(BuildContext context, Color ink, Widget plus) {
    final p = VhThemeX.of(context).palette;
    final corners = VhCorners.desktop;
    return Material(
      color: onTap == null ? p.cardAlt : p.accent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(corners.field),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        // Not the theme's opaque hover fill, which would hide the accent.
        hoverColor: p.onAccent.withValues(alpha: 0.12),
        child: SizedBox(
          height: VhDensity.desktop.row + VhSpace.xxs,
          child: narrow
              ? Center(child: plus)
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    plus,
                    const SizedBox(width: VhSpace.xs),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(color: ink),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// One place in the sidebar: its icon, and its label when wide (in a
/// tooltip when narrow).
class SidebarItem extends StatelessWidget {
  const SidebarItem({
    super.key,
    required this.icon,
    required this.label,
    required this.narrow,
    required this.selected,
    required this.onTap,
    this.indent = false,
    this.depth = 0,
    this.trailing,
    this.onMenu,
    this.dot,
    this.selectedIcon,
  });

  /// The icon filled, shown while the place is chosen: the outline the
  /// rest of the time, as the phone's bar does.
  final VhIconData? selectedIcon;

  /// A right click, at where it landed; null when the place has no menu.
  final ValueChanged<Offset>? onMenu;

  /// A pinned list, set in under "Playlists".
  final bool indent;

  /// A folder's level in the tree, each one set in further.
  final int depth;

  /// A count at the line's end.
  final String? trailing;

  /// A dot on the icon, for something waiting there that has no count,
  /// such as an update; this text says what, to a screen reader.
  final String? dot;

  final VhIconData icon;
  final String label;
  final bool narrow;
  final bool selected;
  final VoidCallback onTap;

  /// The least width the full line (icon, label, count) is laid out in.
  static const double _fullLine = VhSpace.xxl * 5;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final ink = selected ? p.ink : p.ink2;
    // The fill comes in softly, without the phone's pulse: a click needs
    // less telling than a thumb.
    final icon = VhIconSwap(
      icon: selected ? selectedIcon ?? this.icon : this.icon,
      size: VhDensity.desktop.icon,
      color: ink,
    );
    // On the icon, so it shows in the narrow sidebar too.
    final glyph = dot == null
        ? icon
        : Badge(backgroundColor: p.accent, child: icon);
    final row = AnimatedContainer(
      // The fill eases from one choice to the next, as the border does.
      duration: vhMotionDuration(context, VhMotion.fast),
      decoration: ShapeDecoration(
        color: selected ? vhSelectedFill(p) : p.ink.withValues(alpha: 0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VhCorners.desktop.chip),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VhCorners.desktop.chip),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onSecondaryTapUp: onMenu == null
              ? null
              : (d) => onMenu!(d.globalPosition),
          child: SizedBox(
            height: VhDensity.desktop.row,
            // The icon alone too while the sidebar widens or narrows: its
            // width passes through sizes the full line does not fit in,
            // which overflowed for a few frames each time (logged).
            child: LayoutBuilder(
              builder: (context, box) => narrow || box.maxWidth < _fullLine
                  ? Center(child: glyph)
                  : Row(
                      children: [
                        SizedBox(
                          width: indent
                              ? VhSpace.xl
                              : VhSpace.sm + VhSpace.md * depth,
                        ),
                        glyph,
                        const SizedBox(width: VhSpace.sm),
                        Expanded(
                          // The label fades in as the sidebar widens past it,
                          // rather than popping in at the width it first fits.
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: vhMotionDuration(context, VhMotion.fast),
                            builder: (context, shown, child) =>
                                Opacity(opacity: shown, child: child),
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: p.ink,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : null,
                                  ),
                            ),
                          ),
                        ),
                        if (trailing case final count?)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: VhSpace.xs,
                              end: VhSpace.sm,
                            ),
                            child: Text(
                              count,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.tabular
                                  .copyWith(color: p.ink3),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      selected: selected,
      button: true,
      label: narrow ? label : null,
      value: dot,
      child: MenuKey(
        onMenu: onMenu,
        // A hair of space above and below: the chosen place and the one
        // under the mouse are two marks, not one block.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: VhSpace.xxs / 2),
          child: narrow ? VhShortcutTooltip(message: label, child: row) : row,
        ),
      ),
    );
  }
}

/// Narrows or widens the sidebar, from the title bar above it: a panel
/// with an arrow, pointing the way the sidebar will go, toward its edge in
/// either language.
class SidebarToggle extends StatelessWidget {
  const SidebarToggle({super.key, required this.narrow, required this.onTap});

  final bool narrow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final l = context.vhl;
    final label = narrow ? l.desktopWidenSidebar : l.desktopNarrowSidebar;
    final glyph = Transform.flip(
      flipX: Directionality.of(context) == TextDirection.rtl,
      child: VhIcon(
        narrow ? VhIcons.sidebarOpen : VhIcons.sidebarClose,
        size: VhDensity.desktop.icon,
        color: p.ink2,
      ),
    );
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: VhShortcutTooltip(
        message: label,
        child: Material(
          color: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(VhCorners.desktop.chip),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox.square(
              dimension: VhDensity.desktop.row,
              child: Center(child: glyph),
            ),
          ),
        ),
      ),
    );
  }
}
