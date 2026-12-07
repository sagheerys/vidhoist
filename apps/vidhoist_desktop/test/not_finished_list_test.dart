import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vidhoist_desktop/features/library/library_page.dart';
import 'package:vidhoist_desktop/router.dart';
import 'package:vidhoist_desktop/shell/sidebar.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/library.dart';
import 'package:vh_media/vh_media.dart';

import 'desktop_matrix.dart';
import 'support/shell_harness.dart';

/// **"Not finished" among the lists that make themselves**: shown only
/// while a clip was left partway, the latest played first, and a click
/// plays them from there.
const _talk = 'https://youtu.be/ttttttttttt';
const _lecture = 'https://youtu.be/lllllllllll';
const _song = 'https://youtu.be/sssssssssss';
const _gone = 'https://youtu.be/ggggggggggg';
const _clip = 'https://youtu.be/ccccccccccc';
const _reel = 'https://youtu.be/rrrrrrrrrrr';

LibraryItem _item(
  String url,
  String title,
  Duration length,
  int day, {
  bool audio = true,
  double? aspectRatio,
}) => LibraryItem(
  canonicalUrl: url,
  title: title,
  isAudio: audio,
  timestamp: DateTime(2026, 11, day),
  duration: length,
  aspectRatio: aspectRatio,
);

final _library = [
  _item(_song, 'Short Song', const Duration(minutes: 4), 25),
  _item(_talk, 'Long Talk', const Duration(minutes: 40), 24),
  _item(_lecture, 'Old Lecture', const Duration(minutes: 55), 23),
  _item(
    _clip,
    'Short Video',
    const Duration(minutes: 3),
    22,
    audio: false,
    aspectRatio: 16 / 9,
  ),
  _item(
    _reel,
    'Portrait Short',
    const Duration(minutes: 1),
    21,
    audio: false,
    aspectRatio: 9 / 16,
  ),
];

void main() {
  /// Saves [at] for [url] as the player does, stamped at [stamp].
  Future<void> leave(
    MemoryKeyValueStore store,
    String url,
    Duration at, {
    DateTime? stamp,
    Duration? length,
  }) => PlaybackPositionStore(
    store: store,
    mutex: PrefsMutex(),
    clock: () => stamp ?? DateTime.now(),
  ).save(url, at, duration: length);

  Future<ShellHarness> open(
    WidgetTester tester, {
    Future<void> Function(MemoryKeyValueStore store)? seed,
  }) async {
    ShellHarness.useWindow(tester, const Size(1440, 900));
    final h = ShellHarness(library: _library, withEngine: true);
    await seed?.call(h.store);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    GoRouter.of(tester.element(find.byType(DesktopSidebar)))
        .go(DesktopRoutes.playlists);
    await tester.pumpAndSettle();
    return h;
  }

  testWidgets('absent while nothing was left partway', (tester) async {
    await open(
      tester,
      // A place kept for a clip no longer in the library does not count.
      seed: (store) => leave(store, _gone, const Duration(minutes: 3)),
    );
    expect(find.text('Latest additions'), findsOneWidget);
    expect(find.text('Not finished'), findsNothing);
  });

  testWidgets('a click plays the unfinished clips, the latest played first, '
      'and leaves out what this player starts from the top', (tester) async {
    final h = await open(
      tester,
      seed: (store) async {
        final monday = DateTime(2026, 11, 30, 9);
        await leave(
          store,
          _lecture,
          const Duration(minutes: 20),
          stamp: monday.add(const Duration(hours: 1)),
        );
        await leave(store, _talk, const Duration(minutes: 9), stamp: monday);
        await leave(store, _song, const Duration(minutes: 2), stamp: monday);
      },
    );
    expect(find.text('Not finished'), findsOneWidget);
    await tester.tap(find.text('Not finished'));
    await tester.pumpAndSettle();
    expect(h.player.played.map((i) => i.canonicalUrl), [_lecture, _talk]);
    expect(h.player.playedFrom, 0);
  });

  testWidgets('a short video left partway is offered, since the player '
      'resumes video at any length; a short song and a short are not', (
    tester,
  ) async {
    final h = await open(
      tester,
      seed: (store) async {
        final monday = DateTime(2026, 11, 30, 9);
        await leave(
          store,
          _lecture,
          const Duration(minutes: 20),
          stamp: monday.add(const Duration(hours: 1)),
        );
        await leave(store, _clip, const Duration(minutes: 1), stamp: monday);
        await leave(store, _song, const Duration(minutes: 2), stamp: monday);
        await leave(store, _reel, const Duration(seconds: 30), stamp: monday);
      },
    );
    await tester.tap(find.text('Not finished'));
    await tester.pumpAndSettle();
    expect(h.player.played.map((i) => i.canonicalUrl), [_lecture, _clip]);
  });

  testWidgets('it follows playback: in when a clip is left partway, out '
      'when it is finished', (tester) async {
    final h = await open(tester);
    expect(find.text('Not finished'), findsNothing);
    await tester.runAsync(
      () => leave(h.store, _talk, const Duration(minutes: 12)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Not finished'), findsOneWidget);
    await tester.runAsync(
      () => leave(
        h.store,
        _talk,
        const Duration(minutes: 39, seconds: 55),
        length: const Duration(minutes: 40),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Not finished'), findsNothing);
  });

  testWidgets('the lists page with it fits every window, language and size', (
    tester,
  ) async {
    await expectNoOverflow(
      tester,
      () {
        final h = ShellHarness(library: _library, withEngine: true);
        // A memory store writes before its first await: seeded at once.
        unawaited(
          h.store.setInt(
            '${PlaybackPositionStore.prefix}$_talk',
            const Duration(minutes: 12).inMilliseconds,
          ),
        );
        return h.app();
      },
      then: (tester) async {
        GoRouter.of(tester.element(find.byType(LibraryPage)))
            .go(DesktopRoutes.playlists);
      },
    );
    // The last pass is in Arabic.
    expect(find.textContaining(RegExp('Not finished|لم تُكمَل')), findsWidgets);
  });
}
