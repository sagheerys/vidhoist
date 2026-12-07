import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:vh_ui/vh_ui.dart';

import '../models/playlist_item.dart';
import '../playback/audio_handler.dart';
import '../widgets/vh_extra_button.dart';
import '../widgets/vh_breathing_glow.dart';
import '../widgets/vh_player_controls_row.dart';
import '../widgets/vh_queue_panel.dart';
import '../widgets/vh_tilted_artwork.dart';
import '../widgets/vh_drag_to_dismiss.dart';
import '../video/video_side_panel.dart';
import '../widgets/vh_audio_parts.dart';
import '../widgets/vh_now_playing_tabs.dart';
import '../widgets/vh_up_next_list.dart';

/// The full audio screen: a tilted cover, a draggable progress bar,
/// previous and next, the modes and shuffle, and a queue button.
class VhAudioScreen extends StatelessWidget {
  const VhAudioScreen({
    super.key,
    required this.handler,
    this.artwork,
    this.cover,
    this.onShowPlaylist,
    this.onDetails,
    this.playlistName,
    this.showSourceChip = true,
    this.extra,
    this.companion,
    this.isFavorite,
    this.onFavorite,
    this.peek,
    this.sheet,
  });

  final VhAudioHandler handler;
  final VhArtworkBuilder? artwork;

  /// The picture for the big square cover, which may want a better one
  /// than a list row; [artwork] when null.
  final VhArtworkBuilder? cover;
  final VoidCallback? onShowPlaylist;

  /// **Clip details**, which replaced the queue button in the header: the
  /// queue already has its visible button at the
  /// bottom of the screen, and a second one at the top repeats it without
  /// adding anything.
  final VoidCallback? onDetails;
  final String? playlistName;

  /// **The source chip, streamed or "playing from your device"**:
  /// information that matters only where both sources coexist. The phone
  /// app turns it off, since everything in its library is already on the
  /// device.
  final bool showSourceChip;

  /// Asked again for each item as the queue moves: an app feature this
  /// package does not know, such as a transcript, that only some items
  /// have. Null, or a null answer, shows nothing.
  final VhExtraAction? Function(PlaylistItem item)? extra;

  /// Read along beside the player on a tablet, as a tab next to the queue
  /// (a transcript, in the apps). On a phone it is reached through [extra].
  final VhVideoPanel? Function(PlaylistItem item)? companion;

  /// The heart beside the title: whether the clip is a favourite, and the
  /// toggle. Both or neither.
  final bool Function(PlaylistItem item)? isFavorite;
  final void Function(PlaylistItem item)? onFavorite;

  /// **A glimpse under the controls on a tall phone**: the transcript's
  /// current lines, in place of [extra]'s button. Null for a clip with
  /// nothing to show, and left out on a short screen or at a large text
  /// size, where the button comes back.
  final Widget? Function(PlaylistItem item)? peek;

  /// The phone's player sheet this screen lives in, which it closes
  /// rather than a page, and by whose progress its parts come in from the
  /// bottom up as it opens; null for a page of its own.
  final VhPlayerSheetController? sheet;

  /// The height a phone needs before [peek] shows, in logical points: the
  /// Galaxy S22 (823) and taller.
  static const peekMinHeight = 780.0;

  @override
  Widget build(BuildContext context) => StreamBuilder<MediaItem?>(
    stream: handler.mediaItem,
    // What plays is known at once: waiting a frame for the stream drew the
    // empty screen first, and a cover flying in found no cover to land on.
    initialData: handler.mediaItem.value,
    builder: (context, snapshot) {
      final media = snapshot.data;
      final item = handler.currentItem;
      if (media == null || item == null) {
        return const _EmptyPlayer();
      }
      final size = MediaQuery.sizeOf(context);
      final tablet = size.shortestSide >= VhBreakpoint.tabletSide;
      final sideways = size.width > size.height;
      final screen = Scaffold(
        // In the sheet, the sheet draws the ground as it takes over from
        // the card's surface.
        backgroundColor: sheet == null ? null : Colors.transparent,
        body: SafeArea(
          child: !tablet
              ? sideways
                    ? _sideways(context, item, media)
                    : _player(context, item, media)
              // **A tablet keeps the queue and the transcript in view**:
              // beside the player when held sideways, under it when
              // upright, instead of a sheet over it.
              : sideways
              ? Row(
                  children: [
                    Expanded(child: _player(context, item, media)),
                    VerticalDivider(
                      width: 1,
                      color: VhThemeX.of(context).palette.line,
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(VhSpace.xl),
                        child: _tabs(),
                      ),
                    ),
                  ],
                )
              : _player(context, item, media, below: _tabs()),
        ),
      );
      // In the sheet, the sheet follows the finger. On a page of its own
      // (a tablet), **dragging down closes it**: the page rose like a
      // sheet, so it is natural to drag it back. The scrubber and the
      // buttons are unaffected, since the gesture is vertical. **The whole
      // Scaffold moves, not its content**: moving the content alone left
      // the screen background in place, showing a dark void above it,
      // whereas what is wanted is the screen behind showing through, like
      // a sheet being dragged away. That is why the page is non-opaque.
      return sheet == null ? VhDragToDismiss(child: screen) : screen;
    },
  );

  /// One part of the player coming in over its [slice] of the sheet's way.
  Widget _part(VhSheetSlice slice, Widget child, {bool rise = true}) =>
      VhSheetSection(
        progress: sheet?.progress,
        slice: slice,
        rise: rise,
        child: child,
      );

  /// The big cover. In the sheet it fades its frame and glow in without
  /// moving, since a copy of the picture flies onto exactly this place.
  Widget _cover(PlaylistItem item, double size) => _part(
    VhSheetSlice.frame,
    rise: false,
    VhBreathingGlow(
      playing: handler.playingNotifier,
      size: size,
      child: VhTiltedArtwork(
        key: sheet?.coverKey,
        item: item,
        artwork: cover ?? artwork,
        size: size,
        flight: sheet?.progress,
        // The glow behind is the light; a deep shadow under the plate as
        // well read as two.
        shadow: false,
      ),
    ),
  );

  Widget _tabs() => VhNowPlayingTabs(
    handler: handler,
    artwork: artwork,
    companion: companion,
  );

  /// The player column. With [below], a tablet held upright, the cover
  /// gives up part of its height to the tabs, and the pills drop the queue
  /// and the extra, which the tabs already show.
  Widget _player(
    BuildContext context,
    PlaylistItem item,
    MediaItem media, {
    Widget? below,
  }) {
    final size = MediaQuery.sizeOf(context);
    final roomy =
        below == null &&
        size.height >= peekMinHeight &&
        MediaQuery.textScalerOf(context).scale(1) <= 1.3;
    final shownPeek = roomy ? peek?.call(item) : null;
    return VhReadableWidth(
      maxWidth: below == null ? VhBreakpoint.player : VhBreakpoint.readable,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: VhSpace.xl),
        child: Column(
          children: [
            _part(VhSheetSlice.top, _header()),
            // The cover takes what the rest leaves, up to its usual size: at
            // Android's largest text on a small phone the fixed-size cover
            // pushed the controls past the bottom. The spare room stays two
            // parts above to one below.
            Expanded(
              flex: 5,
              child: LayoutBuilder(
                builder: (context, box) {
                  final size = math.min(
                    _artSize(context),
                    box.maxHeight - VhSpace.lg * 2,
                  );
                  if (size < _smallestArt) return const SizedBox();
                  return Align(
                    alignment: const Alignment(0, 1 / 3),
                    child: _cover(item, size),
                  );
                },
              ),
            ),
            _part(VhSheetSlice.info, _titles(item, media)),
            const SizedBox(height: VhSpace.xl),
            _part(
              VhSheetSlice.seek,
              VhAudioSlider(handler: handler, media: media),
            ),
            const SizedBox(height: VhSpace.md),
            _part(
              VhSheetSlice.transport,
              VhPlayerControlsRow(handler: handler),
            ),
            const SizedBox(height: VhSpace.lg),
            _part(
              VhSheetSlice.utility,
              VhAudioSubControls(
                handler: handler,
                onQueue: _onTablet(context) ? null : () => _openQueue(context),
                extra: _onTablet(context) || shownPeek != null
                    ? null
                    : extra?.call(item),
              ),
            ),
            const SizedBox(height: VhSpace.lg),
            if (below != null) Expanded(flex: 4, child: below),
            if (shownPeek != null) ...[
              _part(VhSheetSlice.peek, shownPeek),
              const SizedBox(height: VhSpace.lg),
            ],
          ],
        ),
      ),
    );
  }

  /// **A phone held sideways**, which used to show no cover at all.
  /// Stacked in a column, the controls left the cover less height than its
  /// smallest size, so it was dropped. Beside the controls it gets the
  /// screen's full height. The controls scroll rather than overflow at the
  /// largest text.
  Widget _sideways(BuildContext context, PlaylistItem item, MediaItem media) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: VhSpace.xl),
        child: Column(
          children: [
            _part(VhSheetSlice.top, _header()),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final size =
                            math.min(box.maxWidth, box.maxHeight) -
                            VhSpace.lg * 2;
                        if (size < _smallestArt) return const SizedBox();
                        return Center(child: _cover(item, size));
                      },
                    ),
                  ),
                  const SizedBox(width: VhSpace.xl),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: box.maxHeight),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _part(VhSheetSlice.info, _titles(item, media)),
                              const SizedBox(height: VhSpace.md),
                              _part(
                                VhSheetSlice.seek,
                                VhAudioSlider(handler: handler, media: media),
                              ),
                              _part(
                                VhSheetSlice.transport,
                                VhPlayerControlsRow(handler: handler),
                              ),
                              const SizedBox(height: VhSpace.sm),
                              _part(
                                VhSheetSlice.utility,
                                VhAudioSubControls(
                                  handler: handler,
                                  onQueue: () => _openQueue(context),
                                  extra: extra?.call(item),
                                ),
                              ),
                              const SizedBox(height: VhSpace.sm),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _header() =>
      _Header(handler: handler, onDetails: onDetails, onClose: sheet?.close);

  Widget _titles(PlaylistItem item, MediaItem media) {
    final sheet = this.sheet;
    final titles = VhAudioTitles(
      item: item,
      media: media,
      playlistName: playlistName,
      index: handler.currentIndex,
      total: handler.items.length,
      showSourceChip: showSourceChip,
      favorite: isFavorite?.call(item) ?? false,
      onFavorite: onFavorite == null ? null : () => onFavorite!(item),
      marquee: sheet != null,
    );
    if (sheet == null) return titles;
    // A long title keeps still while the sheet moves, and scrolls once the
    // player is open and at rest.
    return ValueListenableBuilder<double>(
      valueListenable: sheet.position,
      child: titles,
      builder: (context, r, titles) =>
          VhMarqueeHold(held: r != 1, child: titles!),
    );
  }

  static bool _onTablet(BuildContext context) =>
      MediaQuery.sizeOf(context).shortestSide >= VhBreakpoint.tabletSide;

  /// Below this a cover says nothing; the controls get the room instead.
  static const _smallestArt = 64.0;

  double _artSize(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return (size.width - VhSpace.xl * 2).clamp(120.0, size.height * 0.38);
  }

  void _openQueue(BuildContext context) {
    final ordered = handler.orderedItems;
    final currentUrl = handler.currentItem?.canonicalUrl;
    showVhQueueSheet(
      context,
      items: ordered,
      currentIndex: ordered.indexWhere((i) => i.canonicalUrl == currentUrl),
      artwork: artwork,
      playlistName: playlistName,
      liveness: handler.playingNotifier,
      paused: () => !handler.playingNotifier.value,
      onShowAll: onShowPlaylist,
      onSelect: (index) =>
          handler.skipToQueueItem(handler.items.indexOf(ordered[index])),
    );
  }
}

class _EmptyPlayer extends StatelessWidget {
  const _EmptyPlayer();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: VhEmptyState(
      title: context.vhl.nowPlaying,
      message: context.vhl.nothingHereYet,
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.handler, this.onDetails, this.onClose});

  final VhAudioHandler handler;
  final VoidCallback? onDetails;

  /// Folds the sheet the screen lives in; null pops the screen's page.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final l10n = context.vhl;
    return Row(
      children: [
        IconButton(
          onPressed: onClose ?? () => Navigator.of(context).maybePop(),
          tooltip: l10n.dismiss,
          icon: VhIcon(VhIcons.chevronDown, color: p.ink2),
        ),
        Expanded(
          child: Text(
            l10n.nowPlaying,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall!.copyWith(
              color: p.ink3,
              letterSpacing: vhLabelTracking(context, 1.6),
            ),
          ),
        ),
        if (onDetails case final VoidCallback show)
          IconButton(
            onPressed: show,
            tooltip: l10n.details,
            icon: VhIcon(VhIcons.info, color: p.ink2),
          )
        else
          const SizedBox(width: 48),
      ],
    );
  }
}
