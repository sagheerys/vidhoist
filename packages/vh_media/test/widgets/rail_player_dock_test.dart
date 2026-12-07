import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';

import '../playback/fake_player_port.dart';

/// **Guard: the tablet's floating card carries what plays**, from the same
/// pieces as the phone's: the title, play and next, the progress line and
/// the cover; no close button, since it is pulled down to stop. Next sits
/// to the right of play in every language, as on the full player. With the
/// player panel folded on a wide tablet, a button on the card unfolds it.
void main() {
  late VhAudioHandler handler;

  setUp(() {
    final store = MemoryKeyValueStore();
    final mutex = PrefsMutex();
    handler = VhAudioHandler(
      player: FakePlayerPort(),
      resolver: PlaybackSourceResolver(
        endpoint: ServerStreamEndpoint(
          buildUrl: (name) => 'https://srv/download/$name',
          headers: const {},
        ),
        fileExists: (_) => false,
      ),
      positions: PlaybackPositionStore(store: store, mutex: mutex),
      prefs: PlaybackPrefs(store: store, mutex: mutex),
      stateStore: AudioStateStore(store: store, mutex: mutex),
      saveInterval: const Duration(hours: 1),
    );
  });
  tearDown(() => handler.dispose());

  const items = [
    VhNavItem(
      icon: VhIcons.downloadOutline,
      selectedIcon: VhIcons.download,
      label: 'Downloads',
    ),
    VhNavItem(
      icon: VhIcons.settings,
      selectedIcon: VhIcons.settingsFill,
      label: 'Settings',
    ),
  ];

  final log = <String>[];

  Future<void> pump(
    WidgetTester tester, {
    bool expand = false,
    String lang = 'en',
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);
    log.clear();
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(lang),
        theme: vhTheme(VhVariant.phone, Brightness.dark),
        localizationsDelegates: VhLocalizations.localizationsDelegates,
        supportedLocales: VhLocalizations.supportedLocales,
        home: VhAdaptiveScaffold(
          items: items,
          selectedIndex: 0,
          onSelected: (_) {},
          body: const SizedBox.expand(),
          railDock: VhRailPlayerDock(
            handler: handler,
            onOpen: () => log.add('open'),
            onExpand: expand ? () => log.add('expand') : null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> play(WidgetTester tester) => tester.runAsync(
    () => handler.playItems([
      for (var i = 0; i < 2; i++)
        PlaylistItem(
          canonicalUrl: 'https://x/$i',
          title: 'Song $i',
          uploader: 'Band',
          serverFilename: '$i.mp3',
          isAudio: true,
        ),
    ]),
  );

  testWidgets('comes with playback and goes with it, with no close button', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byKey(VhRailPlayer.cardKey), findsNothing);
    await play(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(VhRailPlayer.cardKey), findsOneWidget);
    expect(find.text('Song 0'), findsOneWidget);
    expect(find.byTooltip('Next'), findsOneWidget);
    expect(find.byTooltip('Close player'), findsNothing);
    expect(find.byKey(VhRailPlayer.coverKey), findsOneWidget);
    await tester.tap(find.text('Song 0'));
    expect(log, ['open']);

    await tester.runAsync(handler.stop);
    await tester.pumpAndSettle();
    expect(find.byKey(VhRailPlayer.cardKey), findsNothing);
  });

  testWidgets('a button unfolds the player panel, only where one can '
      'show', (tester) async {
    await play(tester);
    await pump(tester);
    expect(find.byTooltip('Show the player panel'), findsNothing);
    await pump(tester, expand: true);
    await tester.tap(find.byTooltip('Show the player panel'));
    expect(log, ['expand']);
  });

  testWidgets('next sits to the right of play in Arabic too, and skips', (
    tester,
  ) async {
    await play(tester);
    await pump(tester, lang: 'ar', expand: true);
    final l10n = tester.element(find.byType(VhRailPlayer)).vhl;
    final playing = find.byTooltip(l10n.pause);
    final playAt = tester.getCenter(
      playing.evaluate().isEmpty ? find.byTooltip(l10n.play) : playing,
    );
    final next = tester.getCenter(find.byTooltip(l10n.next));
    final expand = tester.getCenter(find.byTooltip(l10n.nowPlayingExpand));
    expect(next.dx, greaterThan(playAt.dx));
    expect(expand.dx, greaterThan(next.dx));
    // The card itself still reads right to left: the title at its start.
    expect(tester.getCenter(find.text('Song 0')).dx, greaterThan(expand.dx));
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip(l10n.next));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    expect(handler.currentItem!.title, 'Song 1');
  });
}
