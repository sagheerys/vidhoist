import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_ui/vh_ui.dart';

import 'icon_finder.dart';

/// **The picker's mark and the card slot it sits in.** A picker adds in
/// the order ticked, so a chosen row shows its place; a row already where
/// the picker adds shows a check that is not the accent; and the mark sits
/// inside the card, so a tap anywhere on the row reaches the card's tap.
void main() {
  Widget host(Widget child, {Brightness brightness = Brightness.light}) =>
      MaterialApp(
        localizationsDelegates: VhLocalizations.localizationsDelegates,
        supportedLocales: VhLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: vhTheme(VhVariant.desktop, brightness),
        home: Scaffold(
          body: Center(child: SizedBox(width: 480, child: child)),
        ),
      );

  testWidgets('a chosen mark shows its place in the accent, its number on '
      'the accent ink, by day and by night', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        host(const VhPickMark(order: 12), brightness: brightness),
      );
      await tester.pumpAndSettle();
      final palette = VhThemeX.of(tester.element(find.byType(VhPickMark)))
          .palette;
      final number = tester.widget<Text>(find.text('12'));
      expect(number.style!.color, palette.onAccent);
      final box = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      expect((box.decoration! as BoxDecoration).color, palette.accent);
    }
  });

  testWidgets('a mark for what is already there is a check, not the accent', (
    tester,
  ) async {
    await tester.pumpWidget(host(const VhPickMark(order: 3, already: true)));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsNothing);
    final palette = VhThemeX.of(tester.element(find.byType(VhPickMark)))
        .palette;
    final check = tester.widget<VhIcon>(byVhIcon(VhIcons.check));
    expect(check.color, isNot(palette.accent));
    final box = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer),
    );
    expect((box.decoration! as BoxDecoration).color, isNot(palette.accent));
  });

  testWidgets('an unchosen mark is an empty ring', (tester) async {
    await tester.pumpWidget(host(const VhPickMark()));
    await tester.pumpAndSettle();
    expect(find.byType(Text), findsNothing);
    expect(find.byType(VhIcon), findsNothing);
  });

  testWidgets('the number keeps to its ring at twice the text size', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: host(const Align(child: VhPickMark(order: 99))),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(VhPickMark)).width, VhPickMark.size);
  });

  testWidgets("a card's trailing widget answers the card's own tap, and the "
      'reader hears the card, not the mark', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        VhMediaCard(
          title: 'Song',
          subtitle: 'Band',
          selected: true,
          onTap: () => taps++,
          trailing: const VhPickMark(order: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(VhPickMark));
    expect(taps, 1);
    final semantics = tester.getSemantics(find.byType(VhMediaCard));
    expect(semantics.label, contains('Song'));
    expect(semantics.label, isNot(contains('1')));
  });
}
