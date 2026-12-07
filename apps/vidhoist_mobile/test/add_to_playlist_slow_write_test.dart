import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vidhoist_mobile/di.dart';
import 'package:vidhoist_mobile/features/downloads_library/local_item.dart';
import 'package:vidhoist_mobile/features/playlists/add_to_playlist_sheet.dart';
import 'package:vidhoist_mobile/features/playlists/playlists_providers.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_ui/vh_ui.dart';

/// A store whose writes take as long as [delay]: a busy phone, or another
/// write holding the lock.
class _SlowStore extends MemoryKeyValueStore {
  Duration delay = Duration.zero;

  @override
  Future<void> setString(String key, String value) async {
    // No timer at all when not slowed: the test's fake clock only moves
    // when pumped, and setting up happens before anything is pumped.
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return super.setString(key, value);
  }
}

/// **The sheet closes before the clip is written.** Its `ref` and context
/// die with it, so a write slower than the closing animation used to end
/// in a `StateError`: the playlist kept showing its old contents and the
/// confirmation never came.
void main() {
  testWidgets('**the guard**: a write that outlasts the sheet still '
      'refreshes the playlists and says so', (tester) async {
    final kv = _SlowStore();
    final store = PlaylistsStore(store: kv, mutex: PrefsMutex());
    await store.create('Road trip');
    final container = ProviderContainer(
      overrides: [playlistsStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    // Watched as the playlists tab watches it, so a missed refresh shows.
    container.listen(playlistsProvider, (_, _) {});
    final clip = LocalItem(
      key: 'https://v/a',
      path: '/storage/emulated/0/Download/VidHoist/a.mp4',
      title: 'Amber Skies',
      sizeBytes: 1000000,
      modified: DateTime(2026, 12, 7),
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: vhTheme(VhVariant.phone, Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: VhLocalizations.localizationsDelegates,
          supportedLocales: VhLocalizations.supportedLocales,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => showAddToPlaylistSheet(context, ref, [clip]),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    kv.delay = const Duration(seconds: 5);
    await tester.tap(find.text('Road trip'));
    // The sheet is closed and gone while the write is still on its way.
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();

    expect(
      find.text(lookupVhLocalizations(const Locale('en')).videoAdded),
      findsOneWidget,
    );
    final lists = container.read(playlistsProvider).valueOrNull;
    expect(lists!.single.items.single.canonicalUrl, 'https://v/a');
    // The notice runs out on its own.
    await tester.pump(const Duration(seconds: 10));
  });
}
