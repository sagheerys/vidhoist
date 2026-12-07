import 'playback_position_store.dart';

/// Whether a clip saved at [position] was left partway, by the thresholds
/// the store already saves with rather than a second set of its own.
///
/// [PlaybackPositionStore.save] keeps no place in the first
/// [PlaybackPositionStore.minimumToSave] and clears the position within
/// [PlaybackPositionStore.endThreshold] of the end, so a saved position
/// already means "started and not finished". The same two thresholds are
/// checked again here against [length] as the library knows it now: a
/// position written while the length was still unknown (the store's end
/// rule is off then) must not keep a clip that was in fact played to its
/// end.
///
/// - An unknown [length] counts as partway: nothing says the clip ended,
///   and the players take the saved place when they cannot tell.
/// - A clip shorter than [shortestResumed] does not count: the player opens
///   it from the top (a song, a short clip), so offering to carry on would
///   only start it over.
bool isLeftPartway(
  Duration position, {
  Duration? length,
  Duration shortestResumed = Duration.zero,
}) {
  if (position < PlaybackPositionStore.minimumToSave) return false;
  if (length == null || length <= Duration.zero) return true;
  if (position >= length - PlaybackPositionStore.endThreshold) return false;
  return length >= shortestResumed;
}

/// **The "Not finished" list**: the clips of [library] left partway (see
/// [isLeftPartway]), the latest played first, so the user can carry on.
///
/// Only [library] items are looked at, so a deleted clip never appears even
/// when its position outlives it. The order is the stamp the store writes
/// beside each position; positions saved before stamps existed come after
/// the stamped ones, in the library's own order.
List<T> notFinishedOf<T>(
  Iterable<T> library,
  Map<String, ResumePoint> points, {
  required String Function(T item) keyOf,
  required Duration? Function(T item) lengthOf,
  Duration Function(T item)? shortestResumed,
}) {
  final found = <(int, int, T)>[];
  var index = 0;
  for (final item in library) {
    final order = index++;
    final point = points[keyOf(item)];
    if (point == null) continue;
    final partway = isLeftPartway(
      point.position,
      length: lengthOf(item),
      shortestResumed: shortestResumed?.call(item) ?? Duration.zero,
    );
    if (!partway) continue;
    found.add((point.stamp?.millisecondsSinceEpoch ?? -1, order, item));
  }
  // Newest stamp first; the library order breaks ties, since a plain sort
  // is not guaranteed to keep it.
  found.sort((a, b) {
    final byStamp = b.$1.compareTo(a.$1);
    return byStamp != 0 ? byStamp : a.$2.compareTo(b.$2);
  });
  return [for (final (_, _, item) in found) item];
}
