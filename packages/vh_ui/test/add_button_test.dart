import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_ui/vh_ui.dart';

/// **Guard: the round add button and its clipboard bubble.** A "+" with
/// its name for a reader; with a link on the clipboard the paste glyph on a
/// deeper fill and a bubble with the link that fades by itself after 4 s,
/// once per link, never where it may not show.
void main() {
  late int presses;
  setUp(() => presses = 0);

  Future<void> pump(
    WidgetTester tester, {
    String? url,
    bool allowed = true,
    TextDirection direction = TextDirection.ltr,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: vhTheme(VhVariant.phone, Brightness.light),
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          floatingActionButton: VhAddButton(
            label: 'Add link',
            pasteLabel: 'Paste link',
            bubbleTitle: 'A link is ready in your clipboard',
            pasteUrl: url,
            bubbleAllowed: allowed,
            onPressed: () => presses++,
          ),
        ),
      ),
    ),
  );

  Finder bubble() => find.byKey(VhAddButton.bubbleKey);

  testWidgets('a 56 point "+" named for a reader and in its tooltip', (
    tester,
  ) async {
    await pump(tester);
    final button = find.byKey(VhAddButton.buttonKey);
    expect(tester.getSize(button), const Size.square(VhDock.add));
    expect(find.byType(Tooltip), findsOneWidget);
    expect(find.bySemanticsLabel('Add link'), findsOneWidget);
    expect(find.byWidgetPredicate(_icon(VhIcons.plus)), findsOneWidget);
    await tester.tap(button);
    expect(presses, 1);
  });

  testWidgets('a link waiting: the paste glyph on the deeper fill, and a '
      'bubble with the link that fades by itself after 4 s', (tester) async {
    await pump(tester);
    await pump(tester, url: 'https://www.youtube.com/watch?v=abc');
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate(_icon(VhIcons.paste)), findsOneWidget);
    expect(find.bySemanticsLabel('Paste link'), findsOneWidget);
    final fill =
        (tester
                    .widget<AnimatedContainer>(
                      find.byKey(VhAddButton.buttonKey),
                    )
                    .decoration!
                as BoxDecoration)
            .color;
    expect(fill, VhPalette.phoneDay.accentDeep);
    expect(bubble(), findsOneWidget);
    expect(find.text('A link is ready in your clipboard'), findsOneWidget);
    expect(find.text('youtube.com/watch?v=abc'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsNothing);

    // The bubble stands 10 above the button, its end flush with it.
    final b = tester.getRect(bubble());
    final button = tester.getRect(find.byKey(VhAddButton.buttonKey));
    expect(button.top - b.bottom, 0, reason: 'the gap is inside the bubble');
    expect(b.right, moreOrLessEquals(button.right));
    expect(b.width, lessThanOrEqualTo(VhDock.bubbleMax));

    await tester.pump(VhDock.bubbleTime - const Duration(milliseconds: 100));
    expect(bubble(), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(bubble(), findsNothing);
    expect(
      find.byWidgetPredicate(_icon(VhIcons.paste)),
      findsOneWidget,
      reason: 'the button keeps saying paste',
    );
  });

  testWidgets('a tap on the bubble is a tap on the button', (tester) async {
    await pump(tester, url: 'https://youtu.be/abc');
    await tester.pumpAndSettle();
    await tester.tap(find.text('youtu.be/abc'));
    expect(presses, 1);
    await tester.pumpAndSettle();
    expect(bubble(), findsNothing);
  });

  testWidgets('it rises once per link, not on every rebuild', (tester) async {
    await pump(tester, url: 'https://youtu.be/abc');
    await tester.pump(VhDock.bubbleTime);
    await tester.pumpAndSettle();
    await pump(tester, url: 'https://youtu.be/abc');
    await tester.pumpAndSettle();
    expect(bubble(), findsNothing);
    await pump(tester, url: 'https://youtu.be/xyz');
    await tester.pumpAndSettle();
    expect(bubble(), findsOneWidget);
    await tester.pump(VhDock.bubbleTime);
  });

  testWidgets('never where it may not show; it waits for a screen where it '
      'may', (tester) async {
    await pump(tester, url: 'https://youtu.be/abc', allowed: false);
    await tester.pumpAndSettle();
    expect(bubble(), findsNothing);
    await pump(tester, url: 'https://youtu.be/abc');
    await tester.pumpAndSettle();
    expect(bubble(), findsOneWidget);
    await tester.pump(VhDock.bubbleTime);
  });

  testWidgets('in Arabic the bubble sits over the button on the left', (
    tester,
  ) async {
    await pump(
      tester,
      url: 'https://youtu.be/abc',
      direction: TextDirection.rtl,
    );
    await tester.pumpAndSettle();
    final b = tester.getRect(bubble());
    final button = tester.getRect(find.byKey(VhAddButton.buttonKey));
    expect(button.left, lessThan(400 / 2));
    expect(b.left, moreOrLessEquals(button.left));
    expect(
      find.text('youtu.be/abc'),
      findsOneWidget,
      reason: 'the link stays left to right',
    );
    await tester.pump(VhDock.bubbleTime);
  });
}

bool Function(Widget) _icon(VhIconData icon) =>
    (w) => w is VhIcon && w.icon == icon;
