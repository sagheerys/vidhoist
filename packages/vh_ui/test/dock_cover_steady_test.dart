import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_ui/vh_ui.dart';

/// **Guard: the floating card keeps its cover through folding and
/// peeking.** The cover used to be built afresh each time the card folded
/// into the round item in Settings, each time it peeked out and each time
/// it folded back, so its picture came back blank and loaded again. One
/// cover, built once, is what the eye sees move.
void main() {
  testWidgets('the cover is built once across fold, peek and fold back', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    var built = 0;
    final player = VhFloatingPlayer(
      row: const Text('Song'),
      progress: const SizedBox(),
      cover: _Counted(onBuilt: () => built++),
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
    Future<void> show({required bool folded}) => tester.pumpWidget(
      MaterialApp(
        theme: vhTheme(VhVariant.phone, Brightness.dark),
        home: Scaffold(
          extendBody: true,
          body: const SizedBox.expand(),
          bottomNavigationBar: VhFloatingBar(
            items: items,
            selectedIndex: folded ? 1 : 0,
            onSelected: (_) {},
            player: player,
            folded: folded,
          ),
        ),
      ),
    );

    await show(folded: false);
    await tester.pumpAndSettle();
    expect(built, 1);

    // Into Settings: the card folds into the round item.
    await show(folded: true);
    await tester.pumpAndSettle();
    // A tap lets it peek out, and it folds again on its own.
    await tester.tap(find.byKey(VhFloatingBar.roundKey));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(VhFloatingBar.cardKey)).height,
      VhDock.card,
    );
    await tester.pump(VhDock.peekTime);
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(VhFloatingBar.cardKey)).height,
      VhDock.bar,
    );
    // And back out of Settings.
    await show(folded: false);
    await tester.pumpAndSettle();

    expect(built, 1, reason: 'the same cover all along');
  });
}

class _Counted extends StatefulWidget {
  const _Counted({required this.onBuilt});

  final VoidCallback onBuilt;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    widget.onBuilt();
  }

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.grey);
}
