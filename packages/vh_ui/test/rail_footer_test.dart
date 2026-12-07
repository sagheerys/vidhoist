import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_ui/vh_ui.dart';

/// **Guard: the round cover at the foot of the rail never covers a tab.**
/// It was drawn over the rail, so on a short tablet held sideways with the
/// text enlarged the last tab ran under it, and a tap there stopped or
/// peeked the player instead of changing the tab. Its room is now kept at
/// the rail's foot, and the tabs scroll when they need more than is left.
void main() {
  // The tablets of the app's device matrix, upright and on their side.
  const sizes = [
    Size(600, 960),
    Size(960, 600),
    Size(948, 544),
    Size(800, 1280),
    Size(1280, 800),
    Size(1024, 552),
    Size(673, 841),
    Size(841, 673),
    Size(854, 1366),
    Size(1366, 854),
    Size(640, 800),
    // The shortest window that still gets the rail: a tablet on its side
    // above its three buttons, with the display size made larger.
    Size(900, VhBreakpoint.tabletSide),
  ];
  const scales = [1.0, 1.3, 2.0];

  // Four tabs, as with a paired computer: the most the rail holds.
  const items = [
    VhNavItem(
      icon: VhIcons.downloadOutline,
      selectedIcon: VhIcons.download,
      label: 'My downloads',
    ),
    VhNavItem(
      icon: VhIcons.queue,
      selectedIcon: VhIcons.queueFill,
      label: 'Playlists',
    ),
    VhNavItem(
      icon: VhIcons.monitor,
      selectedIcon: VhIcons.monitor,
      label: 'Computer',
    ),
    VhNavItem(
      icon: VhIcons.settings,
      selectedIcon: VhIcons.settingsFill,
      label: 'Settings',
    ),
  ];

  final player = VhFloatingPlayer(
    row: const Text('Evening tunes'),
    progress: const SizedBox.expand(),
    cover: const ColoredBox(color: Color(0xFF884422)),
    ring: const VhProgressRing(value: 0.4),
    onOpen: () {},
    onStop: () {},
    label: 'Now playing: Evening tunes',
    peekHint: 'Show the player',
    stopHint: 'Close player',
  );

  for (final direction in TextDirection.values) {
    testWidgets('on every tablet and text size, ${direction.name}', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      final clashes = <String>[];
      for (final size in sizes) {
        // A plain status bar, and one deepened by a camera cutout.
        for (final (top, scale) in [
          for (final top in const [24.0, 48.0])
            for (final scale in scales) (top, scale),
        ]) {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          tester.view.padding = FakeViewPadding(top: top, bottom: 24);
          tester.view.viewPadding = FakeViewPadding(top: top, bottom: 24);
          await tester.pumpWidget(
            MaterialApp(
              theme: vhTheme(VhVariant.phone, Brightness.dark),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Directionality(
                textDirection: direction,
                child: VhAdaptiveScaffold(
                  items: items,
                  selectedIndex: 3,
                  onSelected: (_) {},
                  body: const SizedBox.expand(),
                  railDock: VhRailPlayer(player: player, folded: true),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '$size top $top ×$scale: the rail overflowed',
          );
          final ring = tester.getRect(find.byKey(VhRailPlayer.ringKey));
          final tabs = find.descendant(
            of: find.byType(NavigationRail),
            matching: find.byWidgetPredicate((w) => w is InkResponse),
          );
          expect(tabs, findsNWidgets(items.length));
          // Where the tabs scroll, what is past the scroll's edge is
          // neither seen nor touched.
          final scroll = find.descendant(
            of: find.byType(NavigationRail),
            matching: find.byType(Scrollable),
          );
          final seen = scroll.evaluate().isEmpty
              ? Offset.zero & size
              : tester.getRect(scroll);
          for (final tab in tabs.evaluate()) {
            final box = tab.renderObject! as RenderBox;
            final rect = (box.localToGlobal(Offset.zero) & box.size).intersect(
              seen,
            );
            if (!rect.isEmpty && rect.overlaps(ring)) {
              clashes.add('$size top $top ×$scale: $rect');
            }
          }
          // And the last tab can be scrolled into full view above it.
          if (scroll.evaluate().isNotEmpty) {
            await tester.drag(scroll, const Offset(0, -400));
            await tester.pumpAndSettle();
            final last = tester.getRect(tabs.last);
            if (last.bottom > ring.top) {
              clashes.add('$size top $top ×$scale: last tab $last');
            }
          }
        }
      }
      expect(clashes, isEmpty);
    });
  }
}
