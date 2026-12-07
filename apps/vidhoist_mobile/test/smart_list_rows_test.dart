import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vidhoist_mobile/di.dart';
import 'package:vidhoist_mobile/features/downloads_library/library_providers.dart';
import 'package:vidhoist_mobile/features/downloads_library/local_item.dart';
import 'package:vidhoist_mobile/features/player/playback_providers.dart';
import 'package:vidhoist_mobile/features/playlists/playlists_screen.dart';
import 'package:vidhoist_mobile/features/playlists/widgets/smart_list_rows.dart';
import 'package:vidhoist_mobile/features/settings/settings_state.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';

import 'device_matrix.dart';

/// **Guard: the smart playlists are quiet rows, not cards** (favourites
/// and the latest additions were still three dark glowing cards), and
/// "Not finished" joins them only while it holds a clip.
void main() {
  final clip = LocalItem(
    key: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
    path: '/storage/emulated/0/Download/Vidhoist/clip.mp4',
    title: 'Trip to the Sarawat mountains',
    sizeBytes: 1,
    modified: DateTime(2026, 10, 31),
    favorite: true,
  );
  final talk = LocalItem(
    key: 'https://www.youtube.com/watch?v=talktalktal',
    path: '/storage/emulated/0/Download/Vidhoist/talk.mp4',
    title: 'A talk on desert wells',
    sizeBytes: 1,
    modified: DateTime(2026, 10, 30),
    duration: const Duration(minutes: 40),
  );

  late ProviderContainer container;

  /// [left] holds the clips already left partway, by key, in seconds.
  Widget host({
    Brightness brightness = Brightness.light,
    Map<String, int> left = const {},
  }) {
    final store = MemoryKeyValueStore();
    for (final MapEntry(:key, :value) in left.entries) {
      // A memory store writes before its first await: seeded at once.
      unawaited(
        store.setInt('${PlaybackPositionStore.prefix}$key', value * 1000),
      );
    }
    container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        secretStoreProvider.overrideWithValue(MemorySecretStore()),
        prefsMutexProvider.overrideWithValue(PrefsMutex()),
        initialSettingsProvider.overrideWithValue(const PhoneSettings()),
        localMediaProvider.overrideWith((ref) async => [clip, talk]),
      ],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const PlaylistsScreen()),
        GoRoute(path: '/player', builder: (_, _) => const Text('player')),
      ],
    );
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: vhTheme(VhVariant.phone, brightness),
        locale: const Locale('en'),
        localizationsDelegates: VhLocalizations.localizationsDelegates,
        supportedLocales: VhLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  PlaybackPositionStore positions() =>
      container.read(playbackPositionsProvider);

  testWidgets('**the guard**: favourites and the latest additions are rows '
      'in one group, each with its count', (tester) async {
    await tester.pumpWidget(host());
    await settle(tester);
    expect(find.byType(SmartListRows), findsOneWidget);
    expect(find.text('Favorites'), findsOneWidget);
    expect(find.text('Latest additions'), findsOneWidget);
  });

  testWidgets('"Not finished" is absent while nothing was left partway', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    await settle(tester);
    expect(find.text('Not finished'), findsNothing);
  });

  testWidgets('a clip played partway brings "Not finished" in, and finishing '
      'it takes the row away', (tester) async {
    await tester.pumpWidget(host());
    await settle(tester);
    await tester.runAsync(
      () => positions().save(talk.key, const Duration(minutes: 12)),
    );
    await settle(tester);
    expect(find.text('Not finished'), findsOneWidget);
    // Played to the end: the store clears the place, and the row goes.
    await tester.runAsync(
      () => positions().save(
        talk.key,
        const Duration(minutes: 39, seconds: 55),
        duration: talk.duration,
      ),
    );
    await settle(tester);
    expect(find.text('Not finished'), findsNothing);
  });

  testWidgets('a tap plays the unfinished clips, the latest played first', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    await settle(tester);
    await tester.runAsync(() async {
      await positions().save(clip.key, const Duration(seconds: 40));
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await positions().save(talk.key, const Duration(minutes: 12));
    });
    await settle(tester);
    await tester.tap(find.text('Not finished'));
    await settle(tester);
    final request = container.read(playbackRequestProvider);
    expect(request?.items.map((i) => i.canonicalUrl), [talk.key, clip.key]);
    expect(request?.startIndex, 0);
    expect(find.text('player'), findsOneWidget);
  });

  testWidgets('the tab fits every device and text size', (tester) async {
    await expectNoOverflow(tester, host);
  });

  testWidgets('with "Not finished" shown, it still fits', (tester) async {
    await expectNoOverflow(tester, () => host(left: {talk.key: 12 * 60}));
    expect(find.text('Not finished'), findsOneWidget);
  });
}
