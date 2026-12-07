import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_ui/vh_ui.dart';

/// **Guard: the tablet's floating player.** Beside the rail the player is
/// a translucent card of its own, the player row alone, centred in the
/// content column and never under the rail or the end pane, as wide as
/// the full player's controls at most and short of the add button, which
/// stands beside it at its height and never moves when playback starts.
/// In Settings it folds into a round cover at the foot of the rail, with
/// its cover travelling there; a tap lets the card peek out for a while
/// under the phone's rules, a long press stops. Pulled down far enough the
/// card stops playback, as the phone's does; it has no close button.
void main() {
  const rail = VhRail.width + 1;
  const pane = VhBreakpoint.sidePanel + 1;
  const inset = 24.0;
  late List<String> log;
  late int covers;

  setUp(() {
    log = [];
    covers = 0;
  });

  VhFloatingPlayer player() => VhFloatingPlayer(
    row: Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () => log.add('open'),
            child: const Text('Evening tunes'),
          ),
        ),
        IconButton(
          onPressed: () => log.add('pause'),
          icon: const VhIcon(VhIcons.pause),
        ),
      ],
    ),
    progress: const SizedBox.expand(),
    cover: _Counted(onBuilt: () => covers++),
    ring: const VhProgressRing(value: 0.4),
    onOpen: () => log.add('open'),
    onStop: () => log.add('stop'),
    label: 'Now playing: Evening tunes',
    peekHint: 'Show the player',
    stopHint: 'Close player',
  );

  const items = [
    VhNavItem(
      icon: VhIcons.queue,
      selectedIcon: VhIcons.queueFill,
      label: 'Downloads',
    ),
    VhNavItem(
      icon: VhIcons.settings,
      selectedIcon: VhIcons.settingsFill,
      label: 'Settings',
    ),
  ];

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(800, 1280),
    TextDirection direction = TextDirection.rtl,
    bool playing = true,
    bool folded = false,
    bool hidden = false,
    bool withPane = false,
    bool reduceMotion = false,
    bool accessible = false,
    VhFloatingBarController? controller,
    VhStopHint? hint,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    // A gesture strip, as a phone or tablet with gesture navigation has.
    tester.view.padding = const FakeViewPadding(bottom: inset);
    tester.view.viewPadding = const FakeViewPadding(bottom: inset);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: vhTheme(VhVariant.phone, Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reduceMotion,
            accessibleNavigation: accessible,
          ),
          child: child!,
        ),
        home: Directionality(
          textDirection: direction,
          child: VhAdaptiveScaffold(
            items: items,
            selectedIndex: folded ? 1 : 0,
            onSelected: (_) {},
            endPane: withPane ? const SizedBox.expand(key: Key('pane')) : null,
            floatingActionButton: VhAddButton(
              label: 'Add a link',
              onPressed: () => log.add('add'),
            ),
            body: ListView(
              key: const Key('page'),
              children: [
                for (var i = 0; i < 40; i++)
                  SizedBox(height: 60, child: Text('row $i')),
              ],
            ),
            railDock: VhRailPlayer(
              player: playing ? player() : null,
              folded: folded,
              hidden: hidden,
              controller: controller,
              stopHint: hint,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder cardFinder() => find.byKey(VhRailPlayer.cardKey);
  Rect card(WidgetTester tester) => tester.getRect(cardFinder());
  Rect add(WidgetTester tester) =>
      tester.getRect(find.byKey(VhAddButton.buttonKey));
  Rect cover(WidgetTester tester) =>
      tester.getRect(find.byKey(VhRailPlayer.coverKey));

  Future<void> peek(WidgetTester tester) async {
    await tester.tap(find.byKey(VhRailPlayer.roundKey));
    await tester.pumpAndSettle();
    expect(cardFinder(), findsOneWidget, reason: 'peeking');
  }

  group('the card', () {
    testWidgets('upright, in Arabic: 535 wide, centred in the content beside '
        'the rail, 64 high, 8 above the system strip, fully round', (
      tester,
    ) async {
      await pump(tester);
      final rect = card(tester);
      const content = 800 - rail;
      expect(rect.width, content - 2 * VhDock.beside);
      expect(rect.width, 535);
      expect(rect.center.dx, moreOrLessEquals(content / 2));
      expect(rect.right, lessThanOrEqualTo(800 - rail), reason: 'not under it');
      expect(rect.height, VhDock.bar);
      expect(rect.bottom, 1280 - inset - VhDock.lift);
      final box = tester.widget<Container>(
        find.descendant(
          of: cardFinder(),
          matching: find.byKey(VhFloatingCard.cardKey),
        ),
      );
      final shape = box.foregroundDecoration! as BoxDecoration;
      expect(shape.borderRadius, BorderRadius.circular(VhDock.bar / 2));
      expect(box.color, VhDock.surface(VhPalette.phoneNight));
    });

    testWidgets('in English the rail is on the left and the card follows the '
        'content', (tester) async {
      await pump(tester, direction: TextDirection.ltr);
      final rect = card(tester);
      expect(rect.left, greaterThanOrEqualTo(rail));
      expect(rect.center.dx, moreOrLessEquals(rail + (800 - rail) / 2));
    });

    testWidgets('on its side it stops at the full player\'s width, 560', (
      tester,
    ) async {
      await pump(tester, size: const Size(1280, 800));
      final rect = card(tester);
      expect(rect.width, VhBreakpoint.player);
      expect(rect.center.dx, moreOrLessEquals((1280 - rail) / 2));
    });

    testWidgets('never under the end pane: it centres in what is left', (
      tester,
    ) async {
      await pump(tester, size: const Size(1280, 800), withPane: true);
      final rect = card(tester);
      final paneRect = tester.getRect(find.byKey(const Key('pane')));
      expect(paneRect.width, VhBreakpoint.sidePanel);
      // In Arabic the pane is at the left edge, the rail at the right.
      expect(rect.left, greaterThanOrEqualTo(pane + VhDock.beside));
      expect(rect.center.dx, moreOrLessEquals(pane + (1280 - rail - pane) / 2));
    });

    testWidgets('hidden while the pane shows the player, back when it '
        'folds', (tester) async {
      await pump(tester, size: const Size(1280, 800), hidden: true);
      expect(cardFinder(), findsNothing);
      expect(find.byKey(VhRailPlayer.coverKey), findsNothing);
      await pump(tester, size: const Size(1280, 800));
      expect(cardFinder(), findsOneWidget);
    });

    testWidgets('the cover and the title open the player; the controls '
        'work', (tester) async {
      await pump(tester);
      await tester.tapAt(cover(tester).center);
      await tester.tap(find.text('Evening tunes'));
      await tester.tap(find.byType(IconButton));
      expect(log, ['open', 'open', 'pause']);
    });

    testWidgets('a pull down sinks it held back, and far enough stops '
        'playback; a short one springs back', (tester) async {
      await pump(tester);
      final rest = card(tester);
      final gesture = await tester.startGesture(card(tester).center);
      for (var i = 0; i < 3; i++) {
        await gesture.moveBy(const Offset(0, 40));
      }
      await tester.pump();
      final sunk = card(tester).top - rest.top;
      expect(sunk, inExclusiveRange(10, 100), reason: 'resisted');
      await gesture.up();
      await tester.pumpAndSettle();
      expect(log, ['stop']);

      log.clear();
      await tester.drag(cardFinder(), const Offset(0, 30));
      await tester.pumpAndSettle();
      expect(log, isEmpty);
      expect(card(tester), rest);
    });

    testWidgets('a screen reader gets the stop as an action of the card', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      final node = tester.getSemantics(
        find.bySemanticsLabel('Now playing: Evening tunes'),
      );
      expect(
        node.getSemanticsData().customSemanticsActionIds,
        isNotEmpty,
        reason: 'Close player',
      );
      semantics.dispose();
    });

    testWidgets('how to stop it is shown once over it', (tester) async {
      var shown = 0;
      await pump(
        tester,
        hint: VhStopHint(
          text: 'Pull the card down to stop playing',
          spoken: 'Close player is an action of the card',
          onShown: () => shown++,
        ),
      );
      expect(find.byKey(VhCardHint.bubbleKey), findsOneWidget);
      expect(shown, 1);
      final bubble = tester.getRect(find.byKey(VhCardHint.bubbleKey));
      expect(bubble.bottom, lessThan(card(tester).top));
    });
  });

  group('the add button', () {
    testWidgets('beside the card at its height, 16 from the content\'s '
        'corner, and still when playback starts', (tester) async {
      await pump(tester, playing: false);
      final before = add(tester);
      expect(cardFinder(), findsNothing);
      await pump(tester);
      expect(add(tester), before, reason: 'it does not move');
      final rect = card(tester);
      expect(before.center.dy, moreOrLessEquals(rect.center.dy));
      expect(
        before.left,
        moreOrLessEquals(VhDock.side),
        reason: 'the end corner in Arabic',
      );
      expect(rect.left - before.right, moreOrLessEquals(VhDock.side));
    });

    testWidgets('beside the pane, at the content\'s own corner', (
      tester,
    ) async {
      await pump(
        tester,
        size: const Size(1280, 800),
        withPane: true,
        hidden: true,
        direction: TextDirection.ltr,
      );
      expect(add(tester).right, moreOrLessEquals(1280 - pane - VhDock.side));
      expect(add(tester).bottom, 800 - inset - VhDock.lift - 4);
    });
  });

  group('folded into the rail', () {
    testWidgets('a round cover with its ring at the foot of the rail, no '
        'card in the content', (tester) async {
      await pump(tester, folded: true);
      expect(cardFinder(), findsNothing);
      final ring = tester.getRect(find.byKey(VhRailPlayer.ringKey));
      expect(ring.size, const Size.square(VhDock.ring));
      expect(ring.center.dx, 800 - VhRail.width / 2);
      expect(ring.bottom, 1280 - inset - VhDock.lift);
      expect(cover(tester).size, const Size.square(VhDock.coverRound));
      expect(cover(tester).center, ring.center);
    });

    testWidgets('the cover travels from the card to the rail, and is there '
        'at once with less motion', (tester) async {
      await pump(tester);
      final start = cover(tester);
      await _refold(tester, folded: true);
      await tester.pump();
      await tester.pump(VhMotion.medium ~/ 2);
      final mid = cover(tester).center;
      expect(mid.dx, inExclusiveRange(start.center.dx, 800 - VhRail.width / 2));
      await tester.pumpAndSettle();
      expect(cover(tester).center.dx, 800 - VhRail.width / 2);

      await pump(tester, reduceMotion: true);
      await _refold(tester, folded: true, reduceMotion: true);
      await tester.pump();
      expect(cover(tester).center.dx, 800 - VhRail.width / 2);
    });

    testWidgets('a tap lets the card peek out in the content; it folds '
        'again on its own, and a touch starts the wait again', (tester) async {
      await pump(tester, folded: true);
      await peek(tester);
      expect(card(tester).bottom, 1280 - inset - VhDock.lift);
      await tester.pump(VhDock.peekTime - const Duration(seconds: 1));
      await tester.tap(find.byType(IconButton));
      await tester.pump(VhDock.peekTime - const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(cardFinder(), findsOneWidget, reason: 'the touch restarted it');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(cardFinder(), findsNothing);
    });

    testWidgets('a tap outside, Back and the controller fold it at once', (
      tester,
    ) async {
      final controller = VhFloatingBarController();
      addTearDown(controller.dispose);
      await pump(tester, folded: true, controller: controller);
      await peek(tester);
      await tester.tapAt(const Offset(300, 200));
      await tester.pumpAndSettle();
      expect(cardFinder(), findsNothing);

      await peek(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(cardFinder(), findsNothing);
      expect(find.byKey(const Key('page')), findsOneWidget);

      await peek(tester);
      controller.fold();
      await tester.pumpAndSettle();
      expect(cardFinder(), findsNothing);
    });

    testWidgets('with a screen reader on it waits to be folded', (
      tester,
    ) async {
      await pump(tester, folded: true, accessible: true);
      await peek(tester);
      await tester.pump(VhDock.peekTime * 3);
      await tester.pumpAndSettle();
      expect(cardFinder(), findsOneWidget);
    });

    testWidgets('a long press stops playback, and a screen reader is told '
        'both', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, folded: true);
      await tester.longPress(find.byKey(VhRailPlayer.roundKey));
      expect(log, ['stop']);
      final data = tester
          .getSemantics(find.byKey(VhRailPlayer.roundKey))
          .getSemanticsData();
      expect(data.label, 'Now playing: Evening tunes');
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hasAction(SemanticsAction.longPress), isTrue);
      semantics.dispose();
    });

    testWidgets('a peek kept by the screen survives a new frame around it, '
        'as when the window changes shape', (tester) async {
      final controller = VhFloatingBarController();
      addTearDown(controller.dispose);
      await pump(tester, folded: true, controller: controller);
      await peek(tester);
      await tester.pumpWidget(const SizedBox());
      await pump(tester, folded: true, controller: controller);
      expect(cardFinder(), findsOneWidget, reason: 'still peeking');
      expect(controller.peeking, isTrue);
      await tester.pump(VhDock.peekTime);
      await tester.pumpAndSettle();
      expect(cardFinder(), findsNothing, reason: 'and folds in its time');
    });

    testWidgets('**the guard**: the cover is built once across folding, '
        'peeking and folding back', (tester) async {
      await pump(tester);
      expect(covers, 1);
      await _refold(tester, folded: true);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(VhRailPlayer.roundKey));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(300, 200));
      await tester.pumpAndSettle();
      await _refold(tester, folded: false);
      await tester.pumpAndSettle();
      expect(covers, 1);
    });
  });

  testWidgets('the list keeps 112 clear beside the rail: the card\'s band '
      'and a margin, whatever plays', (tester) async {
    await pump(tester);
    final context = tester.element(find.byKey(const Key('page')));
    expect(MediaQuery.paddingOf(context).bottom, inset);
    expect(vhFabClearance(context), 112);
    expect(
      vhFabClearance(context),
      1280 - card(tester).top + VhDock.side,
      reason: 'the last row ends a margin above the card',
    );
  });
}

/// Rebuilds the scaffold already on screen with the player folded or not,
/// keeping everything else, so the motion between the two is watched.
Future<void> _refold(
  WidgetTester tester, {
  required bool folded,
  bool reduceMotion = false,
}) async {
  final scaffold = tester.widget<VhAdaptiveScaffold>(
    find.byType(VhAdaptiveScaffold),
  );
  final now = scaffold.railDock! as VhRailPlayer;
  final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
  await tester.pumpWidget(
    MaterialApp(
      theme: app.theme,
      builder: app.builder,
      home: Directionality(
        textDirection: Directionality.of(
          tester.element(find.byType(VhAdaptiveScaffold)),
        ),
        child: VhAdaptiveScaffold(
          items: scaffold.items,
          selectedIndex: folded ? 1 : 0,
          onSelected: scaffold.onSelected,
          floatingActionButton: scaffold.floatingActionButton,
          body: scaffold.body,
          railDock: VhRailPlayer(
            player: now.player,
            folded: folded,
            controller: now.controller,
          ),
        ),
      ),
    ),
  );
}

class _Counted extends StatelessWidget {
  const _Counted({required this.onBuilt});

  final VoidCallback onBuilt;

  @override
  Widget build(BuildContext context) {
    onBuilt();
    return const ColoredBox(color: Color(0xFF884422));
  }
}
