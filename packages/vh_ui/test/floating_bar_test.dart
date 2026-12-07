import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_ui/vh_ui.dart';

/// **Guard: the phone's floating bar.** A pill of tabs inset from the edges
/// and lifted off the system's bar; the chosen tab named inside a capsule,
/// the others an icon; the player riding in it as a card, folded into a
/// round cover where it has no room, peeking out on a tap and folding again
/// by itself.
void main() {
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

  late List<String> log;
  setUp(() => log = []);

  VhFloatingPlayer player() => VhFloatingPlayer(
    row: Row(
      children: [
        const Expanded(child: Text('Song')),
        IconButton(
          key: const Key('play'),
          onPressed: () => log.add('play'),
          icon: const VhIcon(VhIcons.pause),
        ),
      ],
    ),
    progress: const ColoredBox(color: Color(0xFF00FF00)),
    cover: const ColoredBox(key: Key('cover'), color: Color(0xFFFF0000)),
    ring: const VhProgressRing(value: 0.3),
    onOpen: () => log.add('open'),
    onStop: () => log.add('stop'),
    label: 'Now playing: Song',
    peekHint: 'Show the player',
    stopHint: 'Close player',
  );

  Future<void> pump(
    WidgetTester tester, {
    int selected = 0,
    bool playing = false,
    bool folded = false,
    TextDirection direction = TextDirection.ltr,
    VhFloatingBarController? controller,
    bool reduceMotion = false,
    bool accessible = false,
    bool highContrast = false,
    Brightness brightness = Brightness.dark,
    double width = 360,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 800);
    tester.view.padding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: vhTheme(VhVariant.phone, brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reduceMotion,
            accessibleNavigation: accessible,
            highContrast: highContrast,
          ),
          child: child!,
        ),
        home: Directionality(
          textDirection: direction,
          child: Scaffold(
            extendBody: true,
            body: const SizedBox.expand(key: Key('page')),
            bottomNavigationBar: VhFloatingBar(
              items: items,
              selectedIndex: selected,
              onSelected: (i) => log.add('tab $i'),
              player: playing ? player() : null,
              folded: folded,
              controller: controller,
            ),
          ),
        ),
      ),
    );
  }

  Rect card(WidgetTester tester) =>
      tester.getRect(find.byKey(VhFloatingBar.cardKey));

  group('the pill', () {
    testWidgets('328 wide on a 360 phone, 16 from the edges, 8 above the '
        'system bar, 64 high and fully round', (tester) async {
      await pump(tester);
      final rect = card(tester);
      expect(rect.width, 328);
      expect(rect.left, 16);
      expect(rect.height, VhDock.bar);
      expect(rect.bottom, 800 - 24 - 8);
      final box = tester.widget<Container>(find.byKey(VhFloatingBar.cardKey));
      final shape = box.foregroundDecoration! as BoxDecoration;
      expect(shape.borderRadius, BorderRadius.circular(32));
    });

    testWidgets('the content scrolls under it: the page fills the screen and '
        'its bottom padding is the bar', (tester) async {
      await pump(tester);
      expect(tester.getRect(find.byKey(const Key('page'))).bottom, 800);
      final padding = MediaQuery.paddingOf(
        tester.element(find.byKey(const Key('page'))),
      );
      expect(padding.bottom, 24 + 8 + 64);
    });

    testWidgets('only the chosen tab is named, inside a 40 high tinted '
        'capsule; every tab is a 48 point target', (tester) async {
      await pump(tester, selected: 1);
      expect(find.byKey(VhFloatingTabs.labelKey), findsOneWidget);
      expect(find.text('Lists'), findsOneWidget);
      expect(find.text('Downloads'), findsNothing);
      expect(find.text('Settings'), findsNothing);
      for (final label in ['Downloads', 'Lists', 'Settings']) {
        final tab = find.bySemanticsLabel(label);
        expect(tab, findsOneWidget, reason: label);
        final size = tester.getSize(tab);
        expect(size.width, greaterThanOrEqualTo(VhDock.tabMin));
        expect(size.height, greaterThanOrEqualTo(VhDock.tabMin));
      }
      final capsule = find.ancestor(
        of: find.byKey(VhFloatingTabs.labelKey),
        matching: find.byType(DecoratedBox),
      );
      expect(tester.getSize(capsule.first).height, VhDock.capsule);
    });

    testWidgets('a reader hears each tab by name and place, with its count '
        'and the update dot', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Lists')),
        matchesSemantics(
          label: 'Lists',
          hint: 'Tab 2 of 3',
          isButton: true,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Downloads')),
        matchesSemantics(
          label: 'Downloads',
          hint: 'Tab 1 of 3',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('a long press names an unnamed tab', (tester) async {
      await pump(tester);
      expect(find.byType(Tooltip), findsNWidgets(3));
      await tester.longPress(find.bySemanticsLabel('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('a tap on a tab selects it', (tester) async {
      await pump(tester);
      await tester.tap(find.bySemanticsLabel('Settings'));
      expect(log, ['tab 2']);
    });

    testWidgets('the capsule moves in 320 with the new tab widening as the '
        'old narrows', (tester) async {
      await pump(tester);
      double width(String label) =>
          tester.getSize(find.bySemanticsLabel(label)).width;
      final before = width('Settings');
      await pump(tester, selected: 2);
      await tester.pump(VhMotion.medium ~/ 2);
      final midway = width('Settings');
      await tester.pump(VhMotion.medium);
      final after = width('Settings');
      expect(midway, greaterThan(before));
      expect(midway, lessThan(after));
      expect(find.byKey(VhFloatingTabs.labelKey), findsOneWidget);
    });

    testWidgets('translucent over a blur, solid when higher contrast is '
        'asked for', (tester) async {
      await pump(tester);
      expect(find.byType(BackdropFilter), findsOneWidget);
      final p = VhPalette.phoneNight;
      Color fill() =>
          tester.widget<Container>(find.byKey(VhFloatingBar.cardKey)).color!;
      expect(fill(), VhDock.surface(p));
      expect(fill().a, closeTo(VhDock.glassNight, 0.01));

      await pump(tester, highContrast: true);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(fill(), p.card);
    });
  });

  group('the player card', () {
    testWidgets('grows the pill upward to 128 while something plays and '
        'shrinks back when it stops', (tester) async {
      await pump(tester);
      expect(card(tester).height, 64);
      await pump(tester, playing: true);
      await tester.pump(VhMotion.medium ~/ 2);
      final midway = card(tester).height;
      expect(midway, greaterThan(64));
      expect(midway, lessThan(128));
      await tester.pumpAndSettle();
      expect(card(tester).height, VhDock.card);
      expect(card(tester).bottom, 800 - 24 - 8, reason: 'it grows upward');
      expect(find.text('Song'), findsOneWidget);
      final cover = tester.getRect(find.byKey(const Key('cover')));
      expect(cover.size, const Size.square(VhDock.coverCard));
      expect(cover.left - card(tester).left, VhDock.coverInset);

      await pump(tester);
      await tester.pumpAndSettle();
      expect(card(tester).height, 64);
      expect(find.text('Song'), findsNothing);
    });

    testWidgets('the cover sits at the start edge in Arabic', (tester) async {
      await pump(tester, playing: true, direction: TextDirection.rtl);
      final cover = tester.getRect(find.byKey(const Key('cover')));
      expect(card(tester).right - cover.right, VhDock.coverInset);
    });

    testWidgets('a tap on the cover opens the player; a swipe down stops '
        'it', (tester) async {
      await pump(tester, playing: true);
      await tester.tap(find.byKey(const Key('cover')));
      expect(log, ['open']);
      await tester.drag(find.text('Song'), const Offset(0, 60));
      expect(log, ['open', 'stop']);
    });

    testWidgets('reduced motion: the card is there in the same frame', (
      tester,
    ) async {
      await pump(tester, reduceMotion: true);
      await pump(tester, playing: true, reduceMotion: true);
      await tester.pump();
      expect(card(tester).height, VhDock.card);
      await pump(tester, playing: true, folded: true, reduceMotion: true);
      await tester.pump();
      expect(card(tester).height, VhDock.bar);
    });
  });

  group('folded, as in Settings', () {
    testWidgets('the player shrinks into a round cover at the start with a '
        'ring, and grows back on another tab', (tester) async {
      await pump(tester, playing: true);
      await tester.pumpAndSettle();
      await pump(tester, playing: true, folded: true, selected: 2);
      await tester.pump(VhMotion.medium ~/ 2);
      final midway = card(tester).height;
      expect(midway, inExclusiveRange(64, 128));
      await tester.pumpAndSettle();
      expect(card(tester).height, VhDock.bar);
      final cover = tester.getRect(find.byKey(const Key('cover')));
      expect(cover.size, const Size.square(VhDock.coverRound));
      expect(cover.center.dy, closeTo(card(tester).center.dy, 0.5));
      expect(cover.left, lessThan(card(tester).left + VhDock.ring));
      expect(find.byType(VhProgressRing), findsOneWidget);
      expect(find.text('Song'), findsNothing);

      await pump(tester, playing: true, selected: 0);
      await tester.pumpAndSettle();
      expect(card(tester).height, VhDock.card);
      expect(find.byType(VhProgressRing), findsNothing);
    });

    testWidgets('the round cover is on the right in Arabic', (tester) async {
      await pump(
        tester,
        playing: true,
        folded: true,
        direction: TextDirection.rtl,
      );
      final round = tester.getRect(find.byKey(VhFloatingBar.roundKey));
      expect(round.right, card(tester).right);
    });

    testWidgets('a long press on it stops playback, and says so to a '
        'reader', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, playing: true, folded: true);
      expect(
        tester.getSemantics(find.byKey(VhFloatingBar.roundKey)),
        matchesSemantics(
          label: 'Now playing: Song',
          isButton: true,
          hasTapAction: true,
          hasLongPressAction: true,
          onTapHint: 'Show the player',
          onLongPressHint: 'Close player',
        ),
      );
      await tester.longPress(find.byKey(VhFloatingBar.roundKey));
      expect(log, ['stop']);
      handle.dispose();
    });
  });

  group('the peek', () {
    Future<void> peek(WidgetTester tester) async {
      await tester.tap(find.byKey(VhFloatingBar.roundKey));
      await tester.pump();
      await tester.pump(VhMotion.medium);
      expect(card(tester).height, VhDock.card);
    }

    testWidgets('a tap lets the card out; it folds by itself after 4 s', (
      tester,
    ) async {
      await pump(tester, playing: true, folded: true, selected: 2);
      await peek(tester);
      expect(find.text('Song'), findsOneWidget);
      await tester.pump(VhDock.peekTime - const Duration(milliseconds: 400));
      expect(card(tester).height, VhDock.card);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(card(tester).height, VhDock.bar);
    });

    testWidgets('a touch on its controls starts the 4 s again', (tester) async {
      await pump(tester, playing: true, folded: true, selected: 2);
      await peek(tester);
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.byKey(const Key('play')));
      expect(log, ['play']);
      await tester.pump(const Duration(seconds: 3));
      expect(card(tester).height, VhDock.card);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(card(tester).height, VhDock.bar);
    });

    testWidgets('a tap outside folds it at once', (tester) async {
      await pump(tester, playing: true, folded: true, selected: 2);
      await peek(tester);
      await tester.tapAt(const Offset(180, 200));
      await tester.pumpAndSettle();
      expect(card(tester).height, VhDock.bar);
    });

    testWidgets('Back folds it at once and goes nowhere', (tester) async {
      await pump(tester, playing: true, folded: true, selected: 2);
      await peek(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(card(tester).height, VhDock.bar);
      expect(find.byKey(const Key('page')), findsOneWidget);
    });

    testWidgets('a scroll of the page folds it, through the controller', (
      tester,
    ) async {
      final controller = VhFloatingBarController();
      await pump(
        tester,
        playing: true,
        folded: true,
        selected: 2,
        controller: controller,
      );
      await peek(tester);
      controller.fold();
      await tester.pumpAndSettle();
      expect(card(tester).height, VhDock.bar);
    });

    testWidgets('a tap on the chosen tab folds it; a tap on another goes '
        'there', (tester) async {
      await pump(tester, playing: true, folded: true, selected: 2);
      await peek(tester);
      await tester.tap(find.bySemanticsLabel('Settings'));
      await tester.pumpAndSettle();
      expect(card(tester).height, VhDock.bar);
      await peek(tester);
      await tester.tap(find.bySemanticsLabel('Downloads'));
      expect(log, ['tab 2', 'tab 0']);
    });

    testWidgets('with a screen reader on it waits to be folded', (
      tester,
    ) async {
      await pump(
        tester,
        playing: true,
        folded: true,
        selected: 2,
        accessible: true,
      );
      await peek(tester);
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(card(tester).height, VhDock.card);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(card(tester).height, VhDock.bar);
    });

    testWidgets('reduced motion: it peeks and folds in the same frame', (
      tester,
    ) async {
      await pump(
        tester,
        playing: true,
        folded: true,
        selected: 2,
        reduceMotion: true,
      );
      await tester.tap(find.byKey(VhFloatingBar.roundKey));
      await tester.pump();
      expect(card(tester).height, VhDock.card);
      await tester.pump(VhDock.peekTime);
      await tester.pump();
      expect(card(tester).height, VhDock.bar);
    });
  });

  testWidgets('a phone held sideways keeps the pill to a readable width', (
    tester,
  ) async {
    await pump(tester, width: 800);
    expect(card(tester).width, VhDock.maxWidth);
    expect(card(tester).center.dx, 400);
  });
}
