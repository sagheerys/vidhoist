import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:vidhoist_mobile/di.dart';
import 'package:vidhoist_mobile/features/audio/audio_route.dart';
import 'package:vidhoist_mobile/features/settings/settings_state.dart';
import 'package:vidhoist_mobile/features/shell/stop_hint.dart';

import 'fake_audio_port.dart';

/// **Guard: the phone shows how to stop playback once per install.** The
/// first playback brings the hint over the floating card; it is written
/// down the moment it shows, so the next run of the app shows nothing,
/// and a backup does not carry it to another phone, which has not shown
/// it. A tablet's floating card has no close button either, so it shows
/// the same hint, once for the install.
void main() {
  late VhAudioHandler handler;

  tearDown(() => playerSheet.jumpTo(0));

  Future<ProviderContainer> pump(
    WidgetTester tester,
    KeyValueStore store, {
    bool tablet = false,
    String lang = 'en',
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = tablet
        ? const Size(1280, 800)
        : const Size(411, 914);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      handler = fakeAudioHandler(FakeAudioPort());
      await handler.playItems([
        const PlaylistItem(
          canonicalUrl: 'https://vimeo.com/1',
          title: 'Evening tunes',
          localPath: '/media/evening.m4a',
          isAudio: true,
        ),
      ]);
      await handler.pause();
    });
    final c = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        prefsMutexProvider.overrideWithValue(PrefsMutex()),
        initialSettingsProvider.overrideWithValue(const PhoneSettings()),
        audioHandlerProvider.overrideWithValue(handler),
      ],
    );
    addTearDown(c.dispose);
    addTearDown(() => handler.dispose());
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          locale: Locale(lang),
          theme: vhTheme(VhVariant.phone, Brightness.dark),
          localizationsDelegates: VhLocalizations.localizationsDelegates,
          supportedLocales: VhLocalizations.supportedLocales,
          home: const _Shell(),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.pump();
    return c;
  }

  Finder bubble() => find.byKey(VhCardHint.bubbleKey);

  testWidgets('shown on the first playback, written down, and not shown on '
      'the next run', (tester) async {
    final store = MemoryKeyValueStore();
    await pump(tester, store, lang: 'ar');
    expect(bubble(), findsOneWidget);
    expect(find.text('اسحب البطاقة إلى الأسفل لإيقاف التشغيل'), findsOneWidget);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    expect(await store.getBool(stopHintShownKey), isTrue);
    await tester.pump(VhMotion.hintTime);
    await tester.pumpAndSettle();
    expect(bubble(), findsNothing);

    // The app opened again over the same storage.
    await tester.pumpWidget(const SizedBox());
    await pump(tester, store);
    await tester.pump(const Duration(seconds: 1));
    expect(bubble(), findsNothing);
    expect(find.text('Pull the card down to stop playing'), findsNothing);
  });

  testWidgets('on a tablet too, whose card has no close button either', (
    tester,
  ) async {
    final store = MemoryKeyValueStore();
    await pump(tester, store, tablet: true);
    expect(bubble(), findsOneWidget);
    expect(find.text('Pull the card down to stop playing'), findsOneWidget);
    expect(find.byTooltip('Close player'), findsNothing);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    expect(await store.getBool(stopHintShownKey), isTrue);
    await tester.pump(VhMotion.hintTime);
    await tester.pumpAndSettle();
  });

  test('left out of backups', () async {
    final store = MemoryKeyValueStore();
    await store.setBool(stopHintShownKey, true);
    await store.setString('video_quality', 'best');
    final c = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(c.dispose);
    final backup = await c.read(backupServiceProvider).exportToString();
    expect(backup, contains('video_quality'));
    expect(backup, isNot(contains(stopHintShownKey)));
  });
}

/// The shell as far as the card goes, the phone's or the tablet's, with the
/// hint wired as the app's shell wires it.
class _Shell extends ConsumerWidget {
  const _Shell();

  static const _items = [
    VhNavItem(
      icon: VhIcons.queue,
      selectedIcon: VhIcons.queueFill,
      label: 'Library',
    ),
    VhNavItem(
      icon: VhIcons.settings,
      selectedIcon: VhIcons.settingsFill,
      label: 'Settings',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handler = ref.watch(audioHandlerProvider);
    final phone = !VhAdaptiveScaffold.hasRail(context);
    return VhAdaptiveScaffold(
      items: _items,
      selectedIndex: 0,
      onSelected: (_) {},
      body: phone
          ? VhPlayerSheet(
              controller: playerSheet,
              page: const Center(child: Text('library')),
              player: const SizedBox.expand(),
            )
          : const SizedBox.expand(),
      dock: phone
          ? VhPlayerDock(
              handler: handler,
              items: _items,
              selectedIndex: 0,
              onSelected: (_) {},
              sheet: playerSheet,
              stopHint: stopHintFor(ref, context.vhl),
              onOpen: () => openPlayer(context),
            )
          : null,
      railDock: VhRailPlayerDock(
        handler: handler,
        stopHint: stopHintFor(ref, context.vhl),
        onOpen: () => openPlayer(context),
      ),
    );
  }
}
