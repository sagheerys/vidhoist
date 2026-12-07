import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';

import '../../di.dart';
import '../downloads_library/library_providers.dart';
import '../downloads_library/local_item.dart';
import '../player/playback_providers.dart';

/// The pinned smart playlists. There is no "offline" one, since
/// everything is local.
enum SmartListKind { favorites, latest, notFinished }

class SmartList {
  const SmartList({required this.kind, required this.items});

  final SmartListKind kind;
  final List<LocalItem> items;

  int get count => items.length;
}

/// The last 30 additions; a fixed count stated in the design reference.
const int latestSmartListSize = 30;

/// The order: pinned first, then **by last played** rather than by creation
/// date. Pure, testable logic.
List<SavedPlaylist> sortPlaylists(List<SavedPlaylist> input) {
  final all = [...input];
  all.sort((a, b) {
    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
    final left = a.lastPlayedAt ?? a.createdAt;
    final right = b.lastPlayedAt ?? b.createdAt;
    return right.compareTo(left);
  });
  return all;
}

/// The smart playlists derived from the library items and the saved
/// resume [points]: pure logic.
///
/// "Not finished" is left out while it is empty, where the other two always
/// show: an empty row the app fills only by playing would be noise.
List<SmartList> buildSmartLists(
  List<LocalItem> items, {
  Map<String, ResumePoint> points = const {},
}) {
  final byNewest = [...items]..sort((a, b) => b.modified.compareTo(a.modified));
  final unfinished = notFinishedOf<LocalItem>(
    // A short has no resume point: the players never save one for it, so a
    // stale one written before that rule must not make it look unfinished.
    byNewest.where((item) => !item.isShortForm),
    points,
    keyOf: (item) => item.key,
    lengthOf: (item) => item.duration,
    // The video player resumes any clip; the audio player only long ones
    // (songs start from the top), so a short song is not offered.
    shortestResumed: (item) =>
        item.isAudio ? VhAudioHandler.resumeMinimumLength : Duration.zero,
  );
  return [
    SmartList(
      kind: SmartListKind.favorites,
      items: [
        for (final item in byNewest)
          if (item.favorite) item,
      ],
    ),
    SmartList(
      kind: SmartListKind.latest,
      items: byNewest.take(latestSmartListSize).toList(),
    ),
    if (unfinished.isNotEmpty)
      SmartList(kind: SmartListKind.notFinished, items: unfinished),
  ];
}

final playlistsProvider = FutureProvider<List<SavedPlaylist>>((ref) async {
  // The three smart playlists from the current library.
  ref.watch(playlistsRevisionProvider);
  return sortPlaylists(await ref.watch(playlistsStoreProvider).readAll());
});

/// Every saved resume position, read again whenever any player writes or
/// clears one, so "Not finished" follows playback as it happens. A deleted
/// clip leaves through the library instead, which every delete refreshes.
final resumePointsProvider = FutureProvider<Map<String, ResumePoint>>((ref) {
  final changes = PlaybackPositionStore.changes.listen(
    (_) => ref.invalidateSelf(),
  );
  ref.onDispose(changes.cancel);
  return ref.watch(playbackPositionsProvider).readAll();
});

final smartListsProvider = Provider<List<SmartList>>(
  (ref) => buildSmartLists(
    ref.watch(localMediaProvider).valueOrNull ?? const [],
    points: ref.watch(resumePointsProvider).valueOrNull ?? const {},
  ),
);

/// A saved playlist's items after they are matched to the library,
/// **together with the keys of anything that no longer exists**.
///
/// An entry is matched by its key, or by its path for a file that has no
/// link. What does not match is built from its cached data so it does
/// not vanish silently.
///
/// A removed video used to stay in the playlist and not play, or play a
/// different clip. An
/// unmatched entry was shown like any other and entered the play queue, so
/// its source failed and the player jumped to the next one, making the tap
/// look as though it had played something else.
///
/// **Nothing is deleted here:** an item's absence may be temporary, a
/// folder not yet rescanned. What is
/// missing is only marked, and the screen takes care of keeping it out of
/// playback and offering its removal to the user.
class PlaylistView {
  const PlaylistView({required this.items, required this.missing});

  final List<PlaylistItem> items;

  /// The keys of entries with no counterpart, in [items] order.
  final Set<String> missing;

  bool isMissing(PlaylistItem item) => missing.contains(item.canonicalUrl);

  /// What is genuinely playable; only this enters the queue.
  List<PlaylistItem> get playable => [
    for (final item in items)
      if (!isMissing(item)) item,
  ];
}

final playlistItemsProvider = FutureProvider.family<List<PlaylistItem>, String>(
  (ref, id) async => (await ref.watch(playlistViewProvider(id).future)).items,
);

final playlistViewProvider = FutureProvider.family<PlaylistView, String>((
  ref,
  id,
) async {
  // **Read through [playlistsProvider], not from the store directly**
  // (a clip added to a playlist, or removed from it, used to show only
  // after the app was closed). Every add, remove, rename
  // and reorder already refreshes that list; reading the store here gave
  // this view no reason to be rebuilt, so it kept its first answer for the
  // whole run.
  final playlist = (await ref.watch(playlistsProvider.future))
      .where((p) => p.id == id)
      .firstOrNull;
  if (playlist == null) {
    return const PlaylistView(items: [], missing: {});
  }
  final library = await ref.watch(localMediaProvider.future);
  final byKey = {for (final item in library) item.key: item};
  final byPath = {for (final item in library) item.path: item};

  LocalItem? match(PlaylistEntry entry) =>
      byKey[entry.canonicalUrl] ?? byPath[entry.canonicalUrl];

  final items = <PlaylistItem>[];
  final missing = <String>{};
  for (final entry in playlist.items) {
    if (match(entry) case final LocalItem found) {
      items.add(toPlaylistItem(found));
      continue;
    }
    final key = entry.canonicalUrl;
    missing.add(key);
    items.add(
      PlaylistItem(
        canonicalUrl: key,
        title:
            entry.cachedTitle ??
            LocalItem.titleFromFilename(entry.canonicalUrl.split('/').last),
        artworkUrl: entry.cachedThumb,
      ),
    );
  }
  return PlaylistView(items: items, missing: missing);
});

/// A playlist entry from a library item; it caches the title and cover so
/// the card stays alive.
PlaylistEntry toPlaylistEntry(LocalItem item) => PlaylistEntry(
  canonicalUrl: item.key,
  cachedTitle: item.title,
  cachedThumb: item.thumbnail,
);

/// Playing a playlist: the tap is "smart". All audio means
/// background playback; anything with video opens the visual player.
/// [audioOnly] is the headphones button, which forces the background.
final playlistPlayerProvider = Provider((ref) => PlaylistPlayer(ref));

class PlaylistPlayer {
  const PlaylistPlayer(this._ref);

  final Ref _ref;

  /// Returns true when playback is visual, and the caller then navigates to
  /// `/player`.
  Future<bool> play(
    List<PlaylistItem> items, {
    String? playlistId,
    String? playlistName,
    int startIndex = 0,
    bool audioOnly = false,
    bool shuffle = false,
  }) async {
    if (items.isEmpty) return false;
    if (playlistId != null) {
      await _ref.read(playlistsStoreProvider).touchLastPlayed(playlistId);
      _ref.invalidate(playlistsProvider);
    }
    if (shuffle) {
      await _ref.read(playbackPrefsProvider).setShuffle(true);
    }
    final visual = !audioOnly && items.any((item) => !item.isAudio);
    if (!visual) {
      await _ref
          .read(audioHandlerProvider)
          .playItems(
            items,
            startIndex: startIndex,
            playlistId: playlistId,
            playlistName: playlistName,
          );
      return false;
    }
    _ref.read(playbackRequestProvider.notifier).state = PlaybackRequest(
      items: items,
      startIndex: startIndex,
      playlistId: playlistId,
      playlistName: playlistName,
    );
    return true;
  }
}
