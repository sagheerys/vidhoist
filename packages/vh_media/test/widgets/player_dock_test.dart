import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';

import '../playback/fake_player_port.dart';

/// **Guard: the player rides in the phone's floating bar**, and what floats
/// stays clear of the content: the card comes with playback and goes with
/// it, the round add button rides above it in the same motion, and a list
/// scrolled to its end shows its last row above both.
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
      icon: VhIcons.queue,
      selectedIcon: VhIcons.queueFill,
      label: 'Lists',
    ),
    VhNavItem(
      icon: VhIcons.settings,
      selectedIcon: VhIcons.settingsFill,
      label: 'Settings',
    ),
  ];

  var opened = 0;

  Future<void> pump(WidgetTester tester, {bool folded = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    tester.view.padding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: vhTheme(VhVariant.phone, Brightness.dark),
        localizationsDelegates: VhLocalizations.localizationsDelegates,
        supportedLocales: VhLocalizations.supportedLocales,
        home: VhAdaptiveScaffold(
          items: items,
          selectedIndex: folded ? 2 : 0,
          onSelected: (_) {},
          floatingActionButtonAnimator:
              FloatingActionButtonAnimator.noAnimation,
          floatingActionButton: VhAddButton(
            label: 'Add link',
            pasteLabel: 'Paste link',
            bubbleTitle: 'Ready',
            onPressed: () {},
          ),
          dock: VhPlayerDock(
            handler: handler,
            items: items,
            selectedIndex: folded ? 2 : 0,
            onSelected: (_) {},
            folded: folded,
            onOpen: () => opened++,
          ),
          body: Builder(
            builder: (context) => ListView(
              padding: EdgeInsets.only(bottom: vhFabClearance(context)),
              children: [
                for (var i = 0; i < 30; i++)
                  SizedBox(height: 60, child: Text('row $i')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> play(WidgetTester tester, {int count = 2}) async {
    await tester.runAsync(
      () => handler.playItems([
        for (var i = 0; i < count; i++)
          PlaylistItem(
            canonicalUrl: 'https://x/$i',
            title: 'Song $i',
            uploader: 'Band',
            serverFilename: '$i.mp3',
            isAudio: true,
          ),
      ]),
    );
  }

  Rect card(WidgetTester tester) =>
      tester.getRect(find.byKey(VhFloatingBar.cardKey));
  Rect add(WidgetTester tester) =>
      tester.getRect(find.byKey(VhAddButton.buttonKey));
  double clearance(WidgetTester tester) =>
      vhFabClearance(tester.element(find.text('row 0')));

  testWidgets('the card comes with playback, and the "+" rides 16 above it '
      'in the same motion', (tester) async {
    await pump(tester);
    expect(card(tester).height, VhDock.bar);
    expect(card(tester).top - add(tester).bottom, VhDock.addGap);
    expect(add(tester).right, 360 - 16);
    final idleTop = add(tester).top;

    await play(tester);
    await tester.pump();
    await tester.pump(VhMotion.medium ~/ 2);
    final midway = add(tester).top;
    expect(midway, inExclusiveRange(idleTop - VhDock.bar, idleTop));
    expect(card(tester).top - add(tester).bottom, closeTo(VhDock.addGap, 0.5));
    await tester.pumpAndSettle();
    expect(card(tester).height, VhDock.card);
    expect(add(tester).top, idleTop - VhDock.bar);
    expect(find.text('Song 0'), findsOneWidget);
    expect(find.text('Band'), findsOneWidget);

    await tester.runAsync(handler.stop);
    await tester.pumpAndSettle();
    expect(card(tester).height, VhDock.bar);
    expect(add(tester).top, idleTop);
    expect(find.text('Song 0'), findsNothing);
  });

  testWidgets('a list keeps its last row above the button and the card: '
      '184 idle, 248 playing on a phone with a 24 point gesture bar', (
    tester,
  ) async {
    await pump(tester);
    expect(clearance(tester), 24 + 8 + 64 + 16 + 56 + 16);
    await play(tester);
    await tester.pumpAndSettle();
    expect(clearance(tester), 24 + 8 + 128 + 16 + 56 + 16);

    await tester.dragUntilVisible(
      find.text('row 29'),
      find.byType(ListView),
      const Offset(0, -300),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    final last = tester.getRect(find.text('row 29'));
    expect(last.bottom, lessThanOrEqualTo(add(tester).top));
    expect(last.bottom, lessThanOrEqualTo(card(tester).top));
  });

  testWidgets('the card offers the next clip and opens the player', (
    tester,
  ) async {
    await pump(tester);
    await play(tester);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Next'), findsOneWidget);
    await tester.tap(find.text('Song 0'));
    expect(opened, 1);
  });

  testWidgets('one clip alone has no next button', (tester) async {
    await pump(tester);
    await play(tester, count: 1);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Next'), findsNothing);
  });

  testWidgets('folded: a round cover with its ring; a long press stops '
      'playback and the pill is a pill again', (tester) async {
    await pump(tester, folded: true);
    await play(tester);
    await tester.pumpAndSettle();
    expect(card(tester).height, VhDock.bar);
    expect(find.byType(VhProgressRing), findsOneWidget);
    expect(find.text('Song 0'), findsNothing);
    final round = find.byKey(VhFloatingBar.roundKey);
    expect(tester.getSemantics(round).label, contains('Song 0'));
    await tester.longPress(round);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(handler.mediaItem.value, isNull);
    expect(find.byType(VhProgressRing), findsNothing);
  });

  testWidgets('a swipe down on the card stops playback', (tester) async {
    await pump(tester);
    await play(tester);
    await tester.pumpAndSettle();
    await tester.drag(find.text('Song 0'), const Offset(0, 80));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(handler.mediaItem.value, isNull);
    expect(card(tester).height, VhDock.bar);
  });
}
