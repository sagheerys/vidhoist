import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:vh_ui/vh_ui.dart';

import '../models/playlist_item.dart';
import 'vh_up_next_list.dart';

/// The audio screen cover: a plate tilted **-1.5°** inside a frame tilted
/// **+1°**, an element of the app's identity.
///
/// **The plate is always square**, the shape of an album cover. A YouTube
/// thumbnail is 16:9, and the plate used to take the image's own shape, a
/// wide strip in a square frame, where a music app shows the square middle
/// of the same picture. The picture now fills the plate from its centre.
class VhTiltedArtwork extends StatelessWidget {
  const VhTiltedArtwork({
    super.key,
    required this.item,
    this.artwork,
    this.size = 296,
    this.shadow = true,
    this.flight,
  });

  final PlaylistItem item;
  final VhArtworkBuilder? artwork;
  final double size;

  /// The deep shadow under the plate. Off where a glow already moves behind
  /// the cover (the computer's listening room): the two together read as
  /// a light that glows and a plate that floats, where one is enough.
  final bool shadow;

  /// The phone player sheet's progress, when a copy of the picture flies
  /// here from the floating card: the plate shows only once the copy has
  /// landed on it, so the two are never seen at once.
  final ValueListenable<double>? flight;

  /// The plate's turn, in radians, and its corners, which the flying copy
  /// takes on as it lands.
  static const double tilt = -1.5 * math.pi / 180;
  static const double plateRadius = 24;
  static const double _frameTilt = 1 * math.pi / 180;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final picture =
        artwork?.call(context, item) ??
        Center(
          child: VhIcon(
            item.isAudio ? VhIcons.music : VhIcons.video,
            size: size * 0.22,
            color: p.ink3,
          ),
        );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          _landed(
            Transform.rotate(
              angle: tilt,
              child: Container(
                width: size,
                height: size,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: p.cardAlt,
                  borderRadius: BorderRadius.circular(plateRadius),
                  boxShadow: shadow
                      ? [
                          BoxShadow(
                            color: p.accentDeep.withValues(alpha: 0.4),
                            blurRadius: 60,
                            offset: const Offset(0, 30),
                            spreadRadius: -18,
                          ),
                        ]
                      : null,
                ),
                child: picture,
              ),
            ),
          ),
          Positioned(
            left: -9,
            right: -9,
            top: -9,
            bottom: -9,
            child: IgnorePointer(
              child: Transform.rotate(
                angle: _frameTilt,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: p.line2),
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _landed(Widget plate) {
    final flight = this.flight;
    if (flight == null) return plate;
    return ValueListenableBuilder<double>(
      valueListenable: flight,
      child: plate,
      builder: (context, p, plate) =>
          Opacity(opacity: p >= VhMotion.sheetHandoff ? 1 : 0, child: plate),
    );
  }
}

/// Where the sound comes from, streamed or "playing from your device":
/// the golden rule made visible, as a quiet grey line
/// rather than a tinted pill over the title.
class VhSourceChip extends StatelessWidget {
  const VhSourceChip({super.key, required this.local});

  final bool local;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final l10n = context.vhl;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        VhIcon(
          local ? VhIcons.offline : VhIcons.subscriptions,
          size: 13,
          color: p.ink3,
        ),
        const SizedBox(width: VhSpace.xxs + 2),
        // Cut short rather than run past the screen, on a narrow phone
        // with large text.
        Flexible(
          child: Text(
            local ? l10n.playingFromDevice : l10n.streamingOnline,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall!
                .copyWith(color: p.ink3),
          ),
        ),
      ],
    );
  }
}
