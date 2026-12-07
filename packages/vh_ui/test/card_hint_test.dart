import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_ui/vh_ui.dart';

/// **Guard: the floating card says once how to stop playback.** The card
/// lost its close button for a pull down, which nothing on screen taught.
/// Here, the first time the card is out in full, a bubble over it says so
/// while the card sinks a little and springs back, as the pull would move
/// it; it goes at a touch anywhere, at a touch or pull on the card, or by
/// itself after six seconds, and it does not come again. Less motion keeps
/// the card still. A screen reader hears it instead, and finds the stop
/// among the card's own actions.
void main() {
  late VhPlayerSheetController sheet;
  late List<String> log;

  setUp(() {
    sheet = VhPlayerSheetController();
    log = [];
  });
  tearDown(() => sheet.dispose());

  VhStopHint hint() => VhStopHint(
    text: 'Pull the card down to stop playing',
    spoken: 'To stop playing, choose Close player',
    onShown: () => log.add('shown'),
  );

  Future<void> pump(
    WidgetTester tester, {
    VhStopHint? stopHint,
    bool reduced = false,
    bool reader = false,
    bool folded = false,
    bool playing = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    final player = VhFloatingPlayer(
      row: const Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text('Song'),
      ),
      progress: const SizedBox(),
      cover: const ColoredBox(color: Color(0xFF808080)),
      ring: const SizedBox(),
      onOpen: sheet.open,
      onStop: () => log.add('stop'),
      label: 'Song',
      peekHint: 'Show the player',
      stopHint: 'Close player',
    );
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: const Size(400, 800),
          disableAnimations: reduced,
          accessibleNavigation: reader,
        ),
        child: MaterialApp(
          theme: vhTheme(VhVariant.phone, Brightness.dark),
          home: Scaffold(
            extendBody: true,
            body: VhPlayerSheet(
              controller: sheet,
              page: const Center(child: Text('library')),
              player: const SizedBox.expand(),
            ),
            bottomNavigationBar: VhFloatingBar(
              items: _items,
              selectedIndex: folded ? 1 : 0,
              onSelected: (_) {},
              player: playing ? player : null,
              folded: folded,
              sheet: sheet,
              stopHint: stopHint,
            ),
          ),
        ),
      ),
    );
  }

  Finder bubble() => find.byKey(VhCardHint.bubbleKey);
  double top(WidgetTester tester) =>
      tester.getRect(find.byKey(VhFloatingBar.cardKey)).top;

  testWidgets('shows over the card once, with one nudge down and back', (
    tester,
  ) async {
    final once = hint();
    await pump(tester, stopHint: once);
    final rest = top(tester);
    final card = tester.getRect(find.byKey(VhFloatingBar.cardKey));
    await tester.pump();
    expect(bubble(), findsOneWidget);
    expect(find.text('Pull the card down to stop playing'), findsOneWidget);
    expect(log, ['shown'], reason: 'told at once, kept from then on');
    // Above the card, starting at its start, clear of the add button.
    await tester.pump(VhMotion.reveal);
    final shown = tester.getRect(bubble());
    expect(shown.bottom, lessThan(card.top));
    expect(shown.left, moreOrLessEquals(card.left, epsilon: 1));
    expect(shown.right, lessThanOrEqualTo(card.right - VhDock.add));
    // The card sinks a few points and springs back, once.
    var lowest = rest;
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      lowest = lowest > top(tester) ? lowest : top(tester);
    }
    expect(lowest - rest, inInclusiveRange(4, 14), reason: 'a small sink');
    expect(top(tester), rest, reason: 'back in its place');
    expect(log, isNot(contains('stop')));

    await tester.pump(VhMotion.hintTime);
    await tester.pump();
    expect(bubble(), findsNothing, reason: 'gone by itself');
    // The same card built again, the hint still given: not again.
    await pump(tester, stopHint: once);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(bubble(), findsNothing);
    expect(log, ['shown']);
  });

  testWidgets('a tap anywhere lets it go', (tester) async {
    await pump(tester, stopHint: hint());
    await tester.pump();
    expect(bubble(), findsOneWidget);
    await tester.tapAt(const Offset(200, 200));
    await tester.pump();
    expect(bubble(), findsNothing);
  });

  testWidgets('a tap on the bubble lets it go', (tester) async {
    await pump(tester, stopHint: hint());
    await tester.pump();
    await tester.tap(bubble());
    await tester.pump();
    expect(bubble(), findsNothing);
  });

  testWidgets('pulling the card, as it says, lets it go', (tester) async {
    await pump(tester, stopHint: hint());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(bubble(), findsOneWidget);
    final card = tester.getRect(find.byKey(VhFloatingBar.cardKey));
    final finger = await tester.startGesture(card.center);
    await tester.pump();
    expect(bubble(), findsNothing);
    await finger.moveBy(const Offset(0, 40));
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('with less motion the card keeps still', (tester) async {
    await pump(tester, stopHint: hint(), reduced: true);
    final rest = top(tester);
    await tester.pump();
    expect(bubble(), findsOneWidget);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(top(tester), rest);
    }
    expect(sheet.position.value, 0);
    await tester.pump(VhMotion.hintTime);
  });

  testWidgets('with a screen reader it is read out instead, and the card '
      'offers its stop as an action', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, stopHint: hint(), reader: true);
    final rest = top(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(bubble(), findsNothing);
    expect(top(tester), rest, reason: 'no nudge');
    expect(log, ['shown']);
    expect(
      tester.takeAnnouncements(),
      contains(isAccessibilityAnnouncement(hint().spoken)),
    );

    final cover = find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.customSemanticsActions != null,
    );
    expect(
      tester.getSemantics(cover),
      isSemantics(
        customActions: [const CustomSemanticsAction(label: 'Close player')],
      ),
    );
    final node = tester.getSemantics(cover);
    node.owner!.performAction(
      node.id,
      SemanticsAction.customAction,
      CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Close player'),
      ),
    );
    expect(log, ['shown', 'stop']);
    semantics.dispose();
  });

  testWidgets('not while the card is folded, nor with nothing playing; then '
      'when it comes out', (tester) async {
    await pump(tester, stopHint: hint(), playing: false);
    await tester.pump(const Duration(seconds: 1));
    await pump(tester, stopHint: hint(), folded: true);
    await tester.pumpAndSettle();
    expect(bubble(), findsNothing);
    expect(log, isEmpty);
    await pump(tester, stopHint: hint());
    await tester.pumpAndSettle();
    expect(bubble(), findsOneWidget);
    expect(log, ['shown']);
    await tester.pump(VhMotion.hintTime);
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
