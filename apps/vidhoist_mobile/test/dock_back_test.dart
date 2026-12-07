import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vh_ui/vh_ui.dart';

/// **Guard: Back folds the peeking player, under the app's router.** In
/// Settings a tap on the folded cover lets the player card peek out; Back
/// must fold it and go nowhere, and once it is folded Back must leave the
/// page as it always did. The app's router hands Back to its own
/// listeners first, so this is checked through it rather than through a
/// plain navigator.
void main() {
  testWidgets('Back folds the peek first, then leaves the page', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    final player = VhFloatingPlayer(
      row: const Text('Song'),
      progress: const SizedBox(),
      cover: const SizedBox(),
      ring: const SizedBox(),
      onOpen: () {},
      onStop: () {},
      label: 'Song',
      peekHint: 'Show the player',
      stopHint: 'Close player',
    );
    const items = [
      VhNavItem(
        icon: VhIcons.queue,
        selectedIcon: VhIcons.queueFill,
        label: 'A',
      ),
      VhNavItem(
        icon: VhIcons.settings,
        selectedIcon: VhIcons.settingsFill,
        label: 'B',
      ),
    ];
    final router = GoRouter(
      initialLocation: '/settings/page',
      routes: [
        GoRoute(
          path: '/settings',
          builder: (_, _) => Scaffold(
            extendBody: true,
            body: const Text('settings'),
            bottomNavigationBar: VhFloatingBar(
              items: items,
              selectedIndex: 1,
              onSelected: (_) {},
              player: player,
              folded: true,
            ),
          ),
          routes: [
            GoRoute(
              path: 'page',
              builder: (_, _) => Scaffold(
                extendBody: true,
                body: const Text('page'),
                bottomNavigationBar: VhFloatingBar(
                  items: items,
                  selectedIndex: 1,
                  onSelected: (_) {},
                  player: player,
                  folded: true,
                ),
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: vhTheme(VhVariant.phone, Brightness.dark),
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
    double height() =>
        tester.getSize(find.byKey(VhFloatingBar.cardKey).last).height;

    await tester.tap(find.byKey(VhFloatingBar.roundKey).last);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(height(), VhDock.card);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(height(), VhDock.bar);
    expect(find.text('page'), findsOneWidget, reason: 'it went nowhere');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('page'), findsNothing);
    expect(find.text('settings'), findsOneWidget);
  });
}
