import 'dart:async';

import 'package:flutter/material.dart';

import '../icons/vh_icon.dart';
import '../icons/vh_icon_data.dart';
import '../icons/vh_icons.dart';
import '../theme/vh_theme_x.dart';
import '../tokens/tokens.dart';
import 'vh_polish.dart';

/// **The round add button** that floats above the phone's bar, and beside
/// the tablet's player card: a "+" without words, which keeps the bar wide
/// enough for four tabs and covers less of the content than a labelled
/// button did. Its name is in its tooltip and for a screen reader.
///
/// When a link waits on the clipboard ([pasteUrl]) the "+" turns into the
/// paste glyph on a deeper fill, and a bubble rises from the button for
/// [VhDock.bubbleTime] saying so, with the link under it, then fades by
/// itself; a tap on it is a tap on the button. It rises once for each
/// link, and only while [bubbleAllowed]: a link found while it may not
/// show waits until it may. A bubble with no close button, because a full
/// bar with the link and two actions was a lot of chrome for a hint that
/// most people act on with one tap.
///
/// A screen's own action that adds something else (following a channel)
/// takes the same round button with its own [icon], so the app has one
/// shape of floating button; it never waits on the clipboard, and needs no
/// [pasteLabel] or [bubbleTitle].
class VhAddButton extends StatefulWidget {
  const VhAddButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.pasteLabel = '',
    this.bubbleTitle = '',
    this.pasteUrl,
    this.bubbleAllowed = true,
    this.icon = VhIcons.plus,
    this.iconSize = 26,
  });

  /// The button's name as [icon], and in the paste state.
  final String label;
  final String pasteLabel;

  /// The bubble's line, over the link.
  final String bubbleTitle;
  final VoidCallback onPressed;

  /// The glyph, and its size: the plain plus is drawn small inside its box,
  /// so it is set larger than a glyph that fills its box.
  final VhIconData icon;
  final double iconSize;
  final String? pasteUrl;
  final bool bubbleAllowed;

  static const buttonKey = ValueKey('dock-add');
  static const bubbleKey = ValueKey('dock-bubble');

  /// The link as the bubble shows it: without the scheme and `www.`, which
  /// every link shares, so more of what tells one from another fits.
  static String shortLink(String url) =>
      url.replaceFirst(RegExp(r'^[a-zA-Z]+://'), '').replaceFirst('www.', '');

  @override
  State<VhAddButton> createState() => _VhAddButtonState();
}

class _VhAddButtonState extends State<VhAddButton> {
  String? _bubbled;
  var _bubble = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _maybeBubble();
  }

  @override
  void didUpdateWidget(VhAddButton old) {
    super.didUpdateWidget(old);
    if (widget.pasteUrl == null || !widget.bubbleAllowed) _hide();
    _maybeBubble();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _maybeBubble() {
    final url = widget.pasteUrl;
    if (url == null || !widget.bubbleAllowed || url == _bubbled) return;
    _bubbled = url;
    _bubble = true;
    _timer?.cancel();
    _timer = Timer(VhDock.bubbleTime, () {
      if (mounted) setState(_hide);
    });
  }

  void _hide() {
    _timer?.cancel();
    _bubble = false;
  }

  void _press() {
    setState(_hide);
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final paste = widget.pasteUrl != null;
    final tap = vhMotionDuration(context, VhMotion.tap);
    final url = widget.pasteUrl;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        AnimatedSwitcher(
          duration: vhMotionDuration(context, VhMotion.reveal),
          switchInCurve: VhMotion.entrance,
          switchOutCurve: VhMotion.exit,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 0.1),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: _bubble && url != null
              ? Padding(
                  key: VhAddButton.bubbleKey,
                  padding: const EdgeInsets.only(bottom: VhDock.bubbleGap),
                  child: _Bubble(
                    title: widget.bubbleTitle,
                    link: VhAddButton.shortLink(url),
                    onTap: _press,
                  ),
                )
              : const SizedBox.shrink(),
        ),
        Tooltip(
          message: paste ? widget.pasteLabel : widget.label,
          excludeFromSemantics: true,
          child: Semantics(
            button: true,
            label: paste ? widget.pasteLabel : widget.label,
            child: VhPressable(
              child: AnimatedContainer(
                key: VhAddButton.buttonKey,
                duration: tap,
                curve: VhMotion.entrance,
                width: VhDock.add,
                height: VhDock.add,
                decoration: BoxDecoration(
                  color: paste ? p.accentDeep : p.accent,
                  shape: BoxShape.circle,
                  boxShadow: VhShadow.float,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _press,
                    child: Center(
                      child: VhIconSwap(
                        icon: paste ? VhIcons.paste : widget.icon,
                        size: paste ? 24 : widget.iconSize,
                        color: p.onAccent,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The bubble over the button: what waits and which link, with a tail
/// pointing down at the button.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.title, required this.link, required this.onTap});

  final String title;
  final String link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final text = Theme.of(context).textTheme;
    final hairline = VhThemeX.of(context).hairline;
    final radius = BorderRadius.circular(VhRadius.card - 2);
    return Semantics(
      liveRegion: true,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: _Tail(
            fill: p.card,
            edge: p.line2,
            width: hairline,
            rtl: Directionality.of(context) == TextDirection.rtl,
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: VhDock.bubbleMax),
            padding: const EdgeInsetsDirectional.fromSTEB(
              VhSpace.md + 1,
              VhSpace.sm - 1,
              VhSpace.md - 1,
              VhSpace.sm - 1,
            ),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: radius,
              border: Border.all(color: p.line2, width: hairline),
              boxShadow: VhShadow.float,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VhIcon(VhIcons.link, size: 18, color: p.accentInk),
                    const SizedBox(width: VhSpace.xs + 1),
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelLarge!.copyWith(
                          fontSize: VhDock.labelSize,
                          color: p.accentInk,
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 18 + VhSpace.xs + 1,
                    top: 2,
                  ),
                  // A link reads left to right in every language.
                  child: Text(
                    link,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.ltr,
                    style: text.bodySmall!.copyWith(color: p.ink3),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A tail under the bubble's end edge, pointing down at the button's
/// centre. Painted over the bubble so its base hides the bubble's edge.
class _Tail extends CustomPainter {
  const _Tail({
    required this.fill,
    required this.edge,
    required this.width,
    required this.rtl,
  });

  final Color fill;
  final Color edge;
  final double width;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    // The button is flush with the bubble's end, so its centre is half its
    // width in from that edge.
    const half = 6.0;
    final x = rtl ? VhDock.add / 2 : size.width - VhDock.add / 2;
    final y = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(x - half - width, y - width * 2)
        ..lineTo(x, y + half)
        ..lineTo(x + half + width, y - width * 2)
        ..close(),
      Paint()..color = fill,
    );
    canvas.drawPath(
      Path()
        ..moveTo(x - half, y - width / 2)
        ..lineTo(x, y + half)
        ..lineTo(x + half, y - width / 2),
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(_Tail old) =>
      old.fill != fill ||
      old.edge != edge ||
      old.width != width ||
      old.rtl != rtl;
}
