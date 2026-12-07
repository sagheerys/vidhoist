import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_ui/vh_ui.dart';

/// **Guard: a title longer than its line scrolls across so the whole of it
/// can be read.** It used to be cut short with an ellipsis, in the floating
/// card and in the full player alike, and the end of a long title could not
/// be read anywhere. Here it scrolls only when it does not fit; once, after
/// a pause, where it is glanced at, and pass after pass where it is looked
/// at; toward its own reading direction; not at all when the system asks
/// for less motion or while what carries it moves; and from the start again
/// for a new title.
void main() {
  const long = 'A rather long title that will never fit in two hundred points';
  const arabic = 'عنوان طويل جدا لا يتسع له سطر واحد في بطاقة المشغل أبدا';

  Future<void> pump(
    WidgetTester tester,
    String text, {
    VhMarqueeMode mode = VhMarqueeMode.once,
    bool reduced = false,
    bool held = false,
    TextDirection direction = TextDirection.ltr,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: vhTheme(VhVariant.phone, Brightness.dark),
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(400, 800),
            disableAnimations: reduced,
          ),
          child: Material(
            child: Directionality(
              textDirection: direction,
              child: Center(
                child: SizedBox(
                  width: 200,
                  child: VhMarqueeHold(
                    held: held,
                    child: VhMarquee(text, mode: mode),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Finder moving() => find.byKey(VhMarquee.movingKey);
  double offset(WidgetTester tester) =>
      tester.widget<Transform>(moving()).transform.getTranslation().x;

  testWidgets('a title that fits stays still', (tester) async {
    await pump(tester, 'Short');
    for (var i = 0; i < 10; i++) {
      await _frames(tester, 500);
      expect(moving(), findsNothing);
    }
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(find.text('Short'), findsOneWidget);
  });

  testWidgets('in the card: one pass after a pause, then at rest at the '
      'start, cut short', (tester) async {
    await pump(tester, long);
    await tester.pump();
    await _frames(tester, 1400);
    expect(moving(), findsNothing, reason: 'waits for the eye');
    final plain = tester.widget<Text>(find.text(long));
    expect(plain.overflow, TextOverflow.ellipsis);
    await _frames(tester, 400);
    expect(moving(), findsOneWidget);
    final early = offset(tester);
    await _frames(tester, 1000);
    expect(offset(tester), lessThan(early), reason: 'moving left');
    expect(
      early - offset(tester),
      moreOrLessEquals(VhMotion.marqueeSpeed, epsilon: 1),
      reason: 'at its speed',
    );
    await tester.pumpAndSettle();
    expect(moving(), findsNothing, reason: 'one pass only');
    await tester.pump(const Duration(seconds: 30));
    expect(moving(), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
    // The text a screen reader reads, once, throughout.
    expect(find.bySemanticsLabel(long), findsOneWidget);
  });

  testWidgets('in the player: pass after pass, each after a rest at the '
      'start', (tester) async {
    await pump(tester, long, mode: VhMarqueeMode.repeat);
    await tester.pump();
    expect(moving(), findsOneWidget, reason: 'soft edges from the start');
    await _frames(tester, 1900);
    expect(offset(tester), 0);
    expect(
      tester.binding.hasScheduledFrame,
      isFalse,
      reason: 'nothing is drawn again while it rests',
    );
    await _frames(tester, 600);
    expect(offset(tester), lessThan(0));
    // Through the whole pass and into the next rest, then moving again.
    final painter = TextPainter(
      text: TextSpan(
        text: long,
        style: DefaultTextStyle.of(tester.element(moving())).style,
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pass = (painter.width + VhMotion.marqueeGap) / VhMotion.marqueeSpeed;
    painter.dispose();
    await _frames(tester, (pass * 1000).round());
    expect(offset(tester), 0, reason: 'resting at the start again');
    await _frames(tester, 2500);
    expect(offset(tester), lessThan(0), reason: 'and on again');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an Arabic title starts at the right and moves toward it, in '
      'any interface', (tester) async {
    for (final direction in TextDirection.values) {
      await pump(tester, arabic, direction: direction);
      await tester.pump();
      await _frames(tester, 2500);
      expect(offset(tester), greaterThan(0), reason: '$direction');
      final line = tester.getRect(moving());
      final box = tester.getRect(find.byType(SizedBox).last);
      expect(line.right, greaterThan(box.right), reason: 'started at right');
      await tester.pumpWidget(const SizedBox());
    }
    // And an English one under the Arabic interface moves the other way.
    await pump(tester, long, direction: TextDirection.rtl);
    await tester.pump();
    await _frames(tester, 2500);
    expect(offset(tester), lessThan(0));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with less motion asked for it is cut short and keeps still', (
    tester,
  ) async {
    for (final mode in VhMarqueeMode.values) {
      await pump(tester, long, mode: mode, reduced: true);
      await _frames(tester, 5000);
      expect(moving(), findsNothing, reason: '$mode');
      expect(
        tester.widget<Text>(find.text(long)).overflow,
        TextOverflow.ellipsis,
      );
      expect(tester.binding.hasScheduledFrame, isFalse);
    }
  });

  testWidgets('held while what carries it moves, then on', (tester) async {
    await pump(tester, long, mode: VhMarqueeMode.repeat, held: true);
    await tester.pump();
    await _frames(tester, 4000);
    expect(offset(tester), 0, reason: 'held at the start');
    await pump(tester, long, mode: VhMarqueeMode.repeat);
    await tester.pump();
    await _frames(tester, 2500);
    expect(offset(tester), lessThan(0));
    // Held again mid-pass: back to the start, and still.
    await pump(tester, long, mode: VhMarqueeMode.repeat, held: true);
    await tester.pump();
    expect(offset(tester), 0);
    await _frames(tester, 3000);
    expect(offset(tester), 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a new title starts again, and earns its pass again', (
    tester,
  ) async {
    await pump(tester, long);
    await tester.pumpAndSettle();
    expect(moving(), findsNothing, reason: 'its one pass is done');
    await pump(tester, '$long, part two');
    await tester.pump();
    await _frames(tester, 1400);
    expect(moving(), findsNothing);
    await _frames(tester, 400);
    expect(moving(), findsOneWidget);
    expect(find.text('$long, part two'), findsWidgets);
    await tester.pumpAndSettle();
  });
}

/// Lets [ms] go by a frame at a time, as a screen draws them.
Future<void> _frames(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}
