import 'dart:io';
import 'dart:math' show max;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:vh_core/vh_core.dart' show youtubeWideCover;
import 'package:vh_ui/vh_ui.dart';

/// An artwork index value may be a **generated local file path**, a
/// frame capture or an embedded audio cover (see `MediaProbe.kt`), or a
/// platform URL saved at download time. Which one it is can be read from
/// the value itself rather than from an extra column.
///
/// It returns **null** rather than a `SizedBox` when there is no cover: the
/// card then draws its own fallback icon, and returning an empty widget
/// left a blank square with nothing in it.
///
/// [decodeWidth] is **in physical pixels**: a 1280x720 YouTube thumbnail
/// occupies about 3.5MB in the image cache however small the box it is
/// drawn in, and forty visible cards mean tens of megabytes for nothing.
/// Decoding at display size cuts that to a fraction. Compute it with
/// [vhDecodeWidth] rather than by hand.
Widget? artworkFor(
  String? value, {
  BoxFit fit = BoxFit.cover,
  int? decodeWidth,
}) {
  if (value == null || value.isEmpty) return null;
  if (value.startsWith('http')) {
    return CachedNetworkImage(
      // At the app's pace, not the package's half second in and a whole
      // one out; and at once when the system asks for no motion.
      fadeInDuration: VhMotion.page,
      fadeOutDuration: VhMotion.fast,
      imageUrl: value,
      fit: fit,
      memCacheWidth: decodeWidth,
      errorWidget: (_, _, _) => const SizedBox.shrink(),
    );
  }
  return Image.file(
    File(value),
    fit: fit,
    cacheWidth: decodeWidth,
    // A cover read from the device fades in as one from the network does,
    // rather than appearing in a single frame once decoded.
    frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
        wasSynchronouslyLoaded
        ? child
        : AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: vhMotionDuration(context, VhMotion.page),
            curve: VhMotion.entrance,
            child: child,
          ),
    // The cache was cleared or the file deleted, so the card shows no cover
    // rather than a red error box.
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
  );
}

/// The audio player's square cover, wanting a wider picture than a card.
///
/// YouTube's `hqdefault` is 4:3 with the 16:9 picture between black bands.
/// A card's 16:9 box crops them away, but a square one shows them, so the
/// player asks for the wide thumbnail, which has none. Where an upload has
/// no wide one, the 4:3 picture is enlarged by 4/3 so the bands fall
/// outside the square. Anything that is not a YouTube thumbnail is drawn
/// as [artworkFor] draws it. A cover kept on this device takes the wide
/// one from [canonicalUrl] (see `youtubeWideCover`).
Widget? coverArtworkFor(String? value, {String? canonicalUrl}) {
  final wide = youtubeWideCover(value, canonicalUrl);
  if (wide == null) return artworkFor(value);
  Widget narrow() => Transform.scale(
    scale: 4 / 3,
    child: artworkFor(value) ?? const SizedBox.shrink(),
  );
  if (_missingWide.contains(wide)) return narrow();
  return CachedNetworkImage(
    imageUrl: wide,
    fit: BoxFit.cover,
    errorWidget: (_, _, _) {
      _missingWide.add(wide);
      return narrow();
    },
  );
}

/// The wide pictures found missing this run: many uploads have none,
/// music most often. The image cache forgets an address that failed, so
/// every new view of the cover (the floating card, its round form, the
/// full player, the flight between them) asked the network again and
/// stayed blank until the refusal came back. Remembered, the narrow
/// picture, which the cache does hold, shows at once.
final _missingWide = <String>{};

/// Forgets [_missingWide], for a test that starts afresh.
@visibleForTesting
void forgetMissingCovers() => _missingWide.clear();

/// The decode width in physical pixels for a [width] by [height] box under
/// `cover`.
///
/// **The box width alone is not enough**: `BoxFit.cover` enlarges the
/// image until both dimensions are filled, so a 16:9 thumbnail in a
/// proportionally wider box (98x62) takes its scale from the height, not
/// the width. Decoding at 98 gave an image 55 tall which was then
/// stretched to 62: blur we added ourselves. The safe bound is the larger
/// of the width and `height x 16/9`.
int vhDecodeWidth(BuildContext context, double width, [double? height]) {
  final needed = height == null ? width : max(width, height * 16 / 9);
  return (needed * MediaQuery.devicePixelRatioOf(context)).ceil();
}
