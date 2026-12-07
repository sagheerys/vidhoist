import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/vh_theme_x.dart';
import '../tokens/tokens.dart';
import 'vh_adaptive.dart';
import 'vh_polish.dart';

/// The floating bar's tabs. **The chosen tab shows its name beside its
/// icon inside a tinted capsule; the others show their icon alone.** Four
/// names under four icons do not fit a pill inset from both edges of a
/// narrow phone, while one name says where you are and the outlines say
/// where else you can go. Each tab keeps its full name in a tooltip and
/// for a screen reader.
///
/// Every tab starts as wide as its icon's touch target; the chosen one adds
/// its name, and what is left is shared equally. On a change of tab the
/// old capsule narrows as the new one widens, so the icons glide aside
/// rather than jump.
class VhFloatingTabs extends StatefulWidget {
  const VhFloatingTabs({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<VhNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// The key on the chosen tab's name, which tests measure.
  static const labelKey = ValueKey('dock-tab-label');

  /// The style of the chosen tab's name.
  static TextStyle labelStyle(BuildContext context) =>
      Theme.of(context).textTheme.labelLarge!.copyWith(
        fontSize: VhDock.labelSize,
        fontWeight: FontWeight.w700,
        color: VhThemeX.of(context).palette.accentInk,
      );

  @override
  State<VhFloatingTabs> createState() => _VhFloatingTabsState();
}

class _VhFloatingTabsState extends State<VhFloatingTabs>
    with SingleTickerProviderStateMixin {
  late final AnimationController _move = AnimationController(
    vsync: this,
    value: 1,
  );
  late int _from = widget.selectedIndex;

  @override
  void didUpdateWidget(VhFloatingTabs old) {
    super.didUpdateWidget(old);
    if (old.selectedIndex == widget.selectedIndex) return;
    _from = old.selectedIndex;
    _move.duration = vhMotionDuration(context, VhMotion.medium);
    _move.forward(from: 0);
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  /// How much of tab [i]'s capsule shows, from 0 (icon alone) to 1.
  double _share(int i, double t) {
    final to = widget.selectedIndex;
    if (i == to) return _from == to ? 1 : t;
    return i == _from ? 1 - t : 0;
  }

  @override
  Widget build(BuildContext context) {
    final style = VhFloatingTabs.labelStyle(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final names = [
      for (final item in widget.items) item.shortLabel ?? item.label,
    ];
    final natural = [
      for (final name in names) _measure(name, style, scaler, direction),
    ];
    final tabs = MaterialLocalizations.of(context);
    final n = widget.items.length;
    return LayoutBuilder(
      builder: (context, box) => AnimatedBuilder(
        animation: _move,
        builder: (context, _) {
          final t = VhMotion.entrance.transform(_move.value);
          // Room for one name once every tab has its touch target.
          final room = math.max(
            0.0,
            box.maxWidth - n * VhDock.tabMin - VhDock.labelGap,
          );
          final shares = [for (var i = 0; i < n; i++) _share(i, t)];
          final shown = [for (final w in natural) math.min(w, room)];
          final content = [
            for (var i = 0; i < n; i++)
              VhDock.tabMin + shares[i] * (VhDock.labelGap + shown[i]),
          ];
          final extra = math.max(
            0.0,
            (box.maxWidth - content.fold(0.0, (a, b) => a + b)) / n,
          );
          Widget tab(int i) => _Tab(
            item: widget.items[i],
            name: names[i],
            share: shares[i],
            nameWidth: shown[i],
            style: style,
            selected: i == widget.selectedIndex,
            hint: tabs.tabLabel(tabIndex: i + 1, tabCount: n),
            onTap: () => widget.onSelected(i),
          );
          return Row(
            children: [
              for (var i = 0; i < n - 1; i++)
                SizedBox(width: content[i] + extra, child: tab(i)),
              // The last one takes what is left, so rounding never makes
              // the row a fraction wider than the pill.
              if (n > 0) Expanded(child: tab(n - 1)),
            ],
          );
        },
      ),
    );
  }

  static double _measure(
    String text,
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.item,
    required this.name,
    required this.share,
    required this.nameWidth,
    required this.style,
    required this.selected,
    required this.hint,
    required this.onTap,
  });

  final VhNavItem item;
  final String name;
  final double share;
  final double nameWidth;
  final TextStyle style;
  final bool selected;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final on = share > 0.5;
    // Each tab's two faces are one shape, outlined and filled, so a plain
    // cross-fade shows the outline filling in as the tab is chosen.
    final icon = VhIconSwap(
      icon: on ? item.selectedIcon : item.icon,
      size: 24,
      color: on ? p.accentInk : p.ink3,
      grow: false,
    );
    return Semantics(
      container: true,
      selected: selected,
      button: true,
      label: [
        item.label,
        if (item.badge > 0) '${item.badge}',
        ?item.dot,
      ].join(', '),
      hint: hint,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // The label above says it all; the name shown is a shorter form.
        child: ExcludeSemantics(
          child: Tooltip(
            message: item.label,
            excludeFromSemantics: true,
            child: Center(
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  color: p.accentSoft.withValues(alpha: p.accentSoft.a * share),
                ),
                child: SizedBox(
                  height: VhDock.capsule,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: VhDock.capsulePad,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        vhNavBadge(context, item, icon),
                        if (share > 0) ...[
                          SizedBox(width: VhDock.labelGap * share),
                          _name(),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The name, uncovered from its start edge as the capsule widens.
  Widget _name() => SizedBox(
    width: nameWidth * share,
    child: ClipRect(
      child: OverflowBox(
        alignment: AlignmentDirectional.centerStart,
        minWidth: 0,
        maxWidth: nameWidth,
        child: Opacity(
          opacity: share,
          child: Text(
            name,
            key: selected ? VhFloatingTabs.labelKey : null,
            style: style,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    ),
  );
}
