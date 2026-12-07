import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';

import '../playback/fake_player_port.dart';

/// **Guard: a long title can be read whole on the phone's player.** In the
/// floating card it makes one pass when a clip starts and then rests,
/// keeps still while the card is pulled, and passes again for the next
/// clip. In the full player, where it was two lines cut short, it is one
/// line that scrolls pass after pass while the player is open and at rest,
/// and keeps still while the sheet moves. A title that fits never moves.
void main() {
  late VhAudioHandler handler;
  late VhPlayerSheetController sheet;

  const long =
      'An evening concert recorded live by the river, with the whole '
      'orchestra and the choir';
  const second =
      'The second half of the evening concert by the river, after the '
      'interval, with an encore';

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
    sheet = VhPlayerSheetController();
  });
  tearDown(() {
    sheet.dispose();
    handler.dispose();
  });

  Future<void> pump(WidgetTester tester, List<String> titles) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 914);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await handler.playItems([
        for (final (i, title) in titles.indexed)
          PlaylistItem(
            canonicalUrl: 'https://x/$i',
            title: title,
            serverFilename: '$i.mp3',
            isAudio: true,
          ),
      ]);
      await handler.pause();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: vhTheme(VhVariant.phone, Brightness.dark),
        localizationsDelegates: VhLocalizations.localizationsDelegates,
        supportedLocales: VhLocalizations.supportedLocales,
        home: VhAdaptiveScaffold(
          items: _items,
          selectedIndex: 0,
          onSelected: (_) {},
          body: VhPlayerSheet(
            controller: sheet,
            page: const Center(child: Text('library')),
            player: VhAudioScreen(handler: handler, sheet: sheet),
          ),
          dock: VhPlayerDock(
            handler: handler,
            items: _items,
            selectedIndex: 0,
            onSelected: (_) {},
            sheet: sheet,
            onOpen: sheet.open,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Finder inCard() => find.descendant(
    of: find.byType(VhFloatingCard),
    matching: find.byKey(VhMarquee.movingKey),
  );
  Finder inPlayer() => find.descendant(
    of: find.byType(VhAudioTitles),
    matching: find.byKey(VhMarquee.movingKey),
  );
  double offset(WidgetTester tester, Finder line) =>
      tester.widget<Transform>(line).transform.getTranslation().x;

  testWidgets('in the card: one pass, held while the card is pulled, and a '
      'pass again for the next clip', (tester) async {
    await pump(tester, [long, second]);
    await _frames(tester, 1400);
    expect(inCard(), findsNothing, reason: 'waits for the eye first');
    await _frames(tester, 600);
    expect(offset(tester, inCard()), lessThan(0));

    // Pulled down a little mid-pass: back to its start and still.
    final card = tester.getRect(find.byKey(VhFloatingBar.cardKey));
    final finger = await tester.startGesture(card.center);
    await finger.moveBy(const Offset(0, 20));
    await tester.pump();
    await finger.moveBy(const Offset(0, 10));
    await tester.pump();
    await tester.pump();
    expect(inCard(), findsNothing, reason: 'held while pulled');
    await _frames(tester, 2000);
    expect(inCard(), findsNothing);
    await finger.up();
    await tester.pumpAndSettle();
    expect(inCard(), findsNothing, reason: 'its pass is over');
    expect(handler.mediaItem.value, isNotNull, reason: 'not pulled far');

    // The next clip earns a pass of its own.
    await tester.runAsync(handler.skipToNext);
    await tester.pump();
    await _frames(tester, 16);
    await _frames(tester, 2000);
    expect(find.text(second), findsWidgets);
    expect(inCard(), findsOneWidget);
    await tester.pumpAndSettle();
    expect(inCard(), findsNothing);
  });

  testWidgets('in the player: pass after pass while open and at rest, still '
      'while the sheet moves', (tester) async {
    await pump(tester, [long]);
    await tester.pumpAndSettle();
    sheet.jumpTo(1);
    await tester.pump();
    expect(inPlayer(), findsOneWidget, reason: 'one line, soft edges');
    await _frames(tester, 100);
    await _frames(tester, 2500);
    expect(offset(tester, inPlayer()), lessThan(0));
    await _frames(tester, 8000);
    await _frames(tester, 3000);
    expect(offset(tester, inPlayer()), lessThan(0), reason: 'and again');

    // On its way back into the card it keeps still.
    sheet.jumpTo(0.9);
    await tester.pump();
    await tester.pump();
    expect(offset(tester, inPlayer()), 0);
    await _frames(tester, 3000);
    expect(offset(tester, inPlayer()), 0);
    sheet.jumpTo(0);
    await tester.pumpAndSettle();
  });

  testWidgets('a title that fits never moves', (tester) async {
    await pump(tester, ['Short song']);
    await tester.pumpAndSettle();
    sheet.jumpTo(1);
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await _frames(tester, 1000);
      expect(inCard(), findsNothing);
      expect(inPlayer(), findsNothing);
    }
    sheet.jumpTo(0);
    await tester.pumpAndSettle();
  });
}

const _items = [
  VhNavItem(icon: VhIcons.queue, selectedIcon: VhIcons.queueFill, label: 'A'),
  VhNavItem(
    icon: VhIcons.settings,
    selectedIcon: VhIcons.settingsFill,
    label: 'B',
  ),
];

/// Lets [ms] go by a frame at a time, as a screen draws them.
Future<void> _frames(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}
