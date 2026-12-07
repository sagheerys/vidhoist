import 'package:flutter/material.dart';

import '../icons/vh_icon.dart';
import '../icons/vh_icons.dart';
import '../theme/vh_theme.dart';
import '../tokens/tokens.dart';
import 'vh_polish.dart';

/// The mark a picker row ends with, in one of three states: an empty ring
/// to choose, the accent filled with the row's place in the order once
/// chosen, and a quiet check for what is already there and cannot be
/// chosen again.
///
/// **The number, not a plain tick**: what is chosen is added in the order
/// it was ticked, and a tick alone would hide that order until after the
/// add. Presentation only; the row's own semantics say whether it is
/// chosen, so this draws and says nothing.
class VhPickMark extends StatelessWidget {
  const VhPickMark({super.key, this.order, this.already = false});

  /// The row's place among the chosen, from 1; null when not chosen.
  final int? order;

  /// Already where the picker adds to: a check that cannot be taken off.
  final bool already;

  static const double size = VhSpace.xl + VhSpace.xxs;

  @override
  Widget build(BuildContext context) {
    final x = VhThemeX.of(context);
    final p = x.palette;
    final chosen = !already && order != null;
    return AnimatedContainer(
      duration: vhMotionDuration(context, VhMotion.tap),
      curve: VhMotion.entrance,
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: chosen ? p.accent : p.accent.withValues(alpha: 0),
        border: Border.all(
          color: chosen ? p.accent : (already ? p.line : p.ink3),
          width: x.hairline * 2,
        ),
      ),
      child: already
          ? VhIcon(VhIcons.check, size: VhSpace.md, color: p.ink3)
          : chosen
          ? Text(
              '$order',
              maxLines: 1,
              // The ring is a fixed size, so a large system font must not
              // push a two-digit place out of it.
              textScaler: TextScaler.noScaling,
              style: Theme.of(context).textTheme.labelSmall!.copyWith(
                color: p.onAccent,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            )
          : null,
    );
  }
}
