import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:vh_ui/vh_ui.dart';

import '../playback/audio_handler.dart';
import 'vh_up_next_list.dart';

/// **The phone's floating bar with what plays inside it**: the tabs, and
/// while something plays, the player row on top of them in one card (see
/// [VhFloatingBar]). Folded, as in Settings, the player is a round cover
/// with a ring for its progress.
///
/// Visibility hangs on `mediaItem`, not on the processing state, or a
/// ghost survives the stop.
///
/// With a [sheet], the card is where the full player comes out of and
/// goes back into (see `VhPlayerSheet`).
class VhPlayerDock extends StatelessWidget {
  const VhPlayerDock({
    super.key,
    required this.handler,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.onOpen,
    this.artwork,
    this.folded = false,
    this.controller,
    this.sheet,
    this.stopHint,
  });

  final VhAudioHandler handler;
  final List<VhNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Opens the full player.
  final VoidCallback onOpen;
  final VhArtworkBuilder? artwork;
  final bool folded;
  final VhFloatingBarController? controller;
  final VhPlayerSheetController? sheet;

  /// How to stop playback, shown once over the card (see `VhCardHint`).
  final VhStopHint? stopHint;

  @override
  Widget build(BuildContext context) => StreamBuilder<MediaItem?>(
    stream: handler.mediaItem,
    initialData: handler.mediaItem.value,
    builder: (context, snapshot) => VhFloatingBar(
      items: items,
      selectedIndex: selectedIndex,
      onSelected: onSelected,
      folded: folded,
      controller: controller,
      sheet: sheet,
      stopHint: stopHint,
      player: _player(context, handler, snapshot.data, onOpen, artwork),
    ),
  );
}

/// **The tablet's floating player with what plays inside it** (see
/// [VhRailPlayer]): the same row, cover, progress and ring as the phone's
/// card, without the tabs, which the rail holds. Folded, as in Settings,
/// it is a round cover at the foot of the rail.
///
/// [onExpand], when given, puts a button on the card that unfolds the
/// player panel beside the content, on a tablet wide enough for one.
class VhRailPlayerDock extends StatelessWidget {
  const VhRailPlayerDock({
    super.key,
    required this.handler,
    required this.onOpen,
    this.onExpand,
    this.artwork,
    this.folded = false,
    this.hidden = false,
    this.controller,
    this.stopHint,
  });

  final VhAudioHandler handler;
  final VoidCallback onOpen;
  final VoidCallback? onExpand;
  final VhArtworkBuilder? artwork;
  final bool folded;

  /// While the player panel beside the content shows what plays.
  final bool hidden;
  final VhFloatingBarController? controller;
  final VhStopHint? stopHint;

  @override
  Widget build(BuildContext context) => StreamBuilder<MediaItem?>(
    stream: handler.mediaItem,
    initialData: handler.mediaItem.value,
    builder: (context, snapshot) => VhRailPlayer(
      folded: folded,
      hidden: hidden,
      controller: controller,
      stopHint: stopHint,
      player: _player(
        context,
        handler,
        snapshot.data,
        onOpen,
        artwork,
        onExpand: onExpand,
      ),
    ),
  );
}

/// What plays, in the pieces the floating card is made of, the same on a
/// phone and on a tablet; null when nothing does.
VhFloatingPlayer? _player(
  BuildContext context,
  VhAudioHandler handler,
  MediaItem? item,
  VoidCallback onOpen,
  VhArtworkBuilder? artwork, {
  VoidCallback? onExpand,
}) {
  if (item == null) return null;
  final l10n = context.vhl;
  return VhFloatingPlayer(
    row: _Row(
      handler: handler,
      title: item.title,
      subtitle: item.artist,
      onOpen: onOpen,
      onExpand: onExpand,
    ),
    progress: _Line(handler: handler),
    cover: VhPlayerCover(handler: handler, artwork: artwork),
    ring: _Ring(handler: handler),
    onOpen: onOpen,
    onStop: handler.stop,
    label: '${l10n.nowPlaying}: ${item.title}',
    peekHint: l10n.dockShowPlayer,
    stopHint: l10n.closePlayer,
  );
}

/// How far the clip has played, from 0 to 1.
double _played(VhAudioHandler handler, Duration? position) {
  final total = handler.mediaItem.value?.duration;
  if (total == null || total.inMilliseconds <= 0 || position == null) {
    return 0;
  }
  return (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
}

class _Row extends StatelessWidget {
  const _Row({
    required this.handler,
    required this.title,
    required this.onOpen,
    this.subtitle,
    this.onExpand,
  });

  final VhAudioHandler handler;
  final String title;
  final String? subtitle;
  final VoidCallback onOpen;
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final text = Theme.of(context).textTheme;
    final l10n = context.vhl;
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpen,
            // With the next clip, the title fades across rather than jumps.
            child: VhAnimatedSwap(
              alignment: AlignmentDirectional.centerStart,
              blur: true,
              child: Column(
                key: ValueKey(title),
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Glanced at while browsing: a title too long for the
                  // card makes one pass when it comes, then rests.
                  VhMarquee(
                    title,
                    style: text.bodyMedium!.copyWith(
                      color: p.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle case final artist? when artist.isNotEmpty)
                    VhMarquee(
                      artist,
                      style: text.bodySmall!.copyWith(color: p.ink2),
                    ),
                ],
              ),
            ),
          ),
        ),
        // Play, then next, left to right in every language, like the full
        // player's controls: mirrored, the next arrow pointed back at play.
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              StreamBuilder<PlaybackState>(
                stream: handler.playbackState,
                builder: (context, snapshot) {
                  final playing = snapshot.data?.playing ?? false;
                  return IconButton(
                    onPressed: playing ? handler.pause : handler.play,
                    tooltip: playing ? l10n.pause : l10n.play,
                    icon: VhIconSwap(
                      icon: playing ? VhIcons.pause : VhIcons.playFill,
                      size: 26,
                      color: p.accent,
                    ),
                  );
                },
              ),
              if (handler.items.length > 1)
                IconButton(
                  onPressed: handler.skipToNext,
                  tooltip: l10n.next,
                  visualDensity: VisualDensity.compact,
                  icon: VhIcon(VhIcons.next, size: 24, color: p.ink),
                ),
              if (onExpand case final expand?)
                IconButton(
                  onPressed: expand,
                  tooltip: l10n.nowPlayingExpand,
                  visualDensity: VisualDensity.compact,
                  icon: VhIcon(VhIcons.fullscreen, size: 18, color: p.ink2),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.handler});

  final VhAudioHandler handler;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    return StreamBuilder<Duration>(
      stream: handler.positionStream,
      builder: (context, snapshot) => Directionality(
        // Left to right like every media timeline.
        textDirection: TextDirection.ltr,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(VhDock.progress),
          child: LinearProgressIndicator(
            value: _played(handler, snapshot.data),
            minHeight: VhDock.progress,
            backgroundColor: p.line,
            valueColor: AlwaysStoppedAnimation(p.accent),
          ),
        ),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.handler});

  final VhAudioHandler handler;

  @override
  Widget build(BuildContext context) => StreamBuilder<Duration>(
    stream: handler.positionStream,
    builder: (context, snapshot) =>
        VhProgressRing(value: _played(handler, snapshot.data)),
  );
}

/// What plays, as a picture filling its box: the card's cover, and the
/// copy that flies from it to the full player's cover. One widget for both
/// asks the same image source, so the flight draws a picture already in
/// memory.
class VhPlayerCover extends StatelessWidget {
  const VhPlayerCover({super.key, required this.handler, this.artwork});

  final VhAudioHandler handler;
  final VhArtworkBuilder? artwork;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final current = handler.currentItem;
    final art = current == null ? null : artwork?.call(context, current);
    return ColoredBox(
      color: p.cardAlt,
      // The next clip's cover melts into this one's.
      child: VhAnimatedSwap(
        duration: VhMotion.page,
        child: SizedBox.expand(
          key: ValueKey(current?.canonicalUrl),
          child:
              art ??
              Center(child: VhIcon(VhIcons.music, size: 18, color: p.ink3)),
        ),
      ),
    );
  }
}
