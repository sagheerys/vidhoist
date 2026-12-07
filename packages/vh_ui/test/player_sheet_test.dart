import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_ui/vh_ui.dart';

/// **Guard: the phone's music player comes out of the floating card and
/// goes back into it under the finger.** The player used to be a page
/// pushed with a fixed curve that was most of the way there before the eye
/// caught it, a drag down only slid the page and then played the closing
/// from rest, and the card had no drag up and no visible swipe to stop.
/// Here the sheet's position follows a drag one to one, settles by the
/// release rule, can be caught on the way, keeps the card's corners until
/// the end, flies the card's own picture to the big cover without a blank
/// frame, brings the player's parts in from the bottom up, and folds on
/// Back and on Android's back swipe.
void main() {
  late VhPlayerSheetController sheet;
  late List<String> log;

  setUp(() {
    sheet = VhPlayerSheetController();
    log = [];
  });
  tearDown(() => sheet.dispose());

  final picture = _CountingImage();
  setUpAll(() async => picture.image = await createTestImage());

  Future<void> pump(
    WidgetTester tester, {
    bool reduced = false,
    bool folded = false,
    TextDirection direction = TextDirection.ltr,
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
      cover: Image(key: const Key('card-cover'), image: picture),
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
        ),
        child: MaterialApp(
          theme: vhTheme(VhVariant.phone, Brightness.dark),
          home: Directionality(
            textDirection: direction,
            child: Scaffold(
              extendBody: true,
              body: VhPlayerSheet(
                controller: sheet,
                page: const Center(child: Text('library')),
                player: _Player(sheet: sheet),
                cover: VhSheetCover(
                  picture: Image(key: const Key('flying'), image: picture),
                  radius: 24,
                  angle: -0.03,
                ),
              ),
              bottomNavigationBar: VhFloatingBar(
                items: _items,
                selectedIndex: folded ? 1 : 0,
                onSelected: (_) {},
                player: player,
                folded: folded,
                sheet: sheet,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Rect card(WidgetTester tester) => tester.getRect(find.byKey(_cardBox));
  RRect panel(WidgetTester tester) => tester
      .widget<ClipRRect>(find.byKey(VhPlayerSheet.panelKey))
      .clipper!
      .getClip(const Size(400, 800));
  double p() => sheet.progress.value;

  group('the drag', () {
    testWidgets('moves the sheet one to one with the finger, up opens', (
      tester,
    ) async {
      await pump(tester);
      final rest = card(tester);
      final drag = await tester.startGesture(rest.center);
      await drag.moveBy(const Offset(0, -30));
      await tester.pump();
      final before = p();
      await drag.moveBy(const Offset(0, -120));
      await tester.pump();
      expect(p() - before, moreOrLessEquals(120 / rest.top, epsilon: 1e-6));
      // The panel's top edge is the finger's distance above the card's.
      expect(
        panel(tester).top,
        moreOrLessEquals(rest.top * (1 - p()), epsilon: 0.01),
      );
      // Most of the way up and let go slowly: it opens.
      await drag.moveBy(Offset(0, -rest.top * 0.7));
      await tester.pump(const Duration(seconds: 1));
      await drag.up();
      await tester.pumpAndSettle();
      expect(p(), 1);
      expect(panel(tester).outerRect, Offset.zero & const Size(400, 800));
    });

    testWidgets('a slow release opens only past 0.72; a flick decides', (
      tester,
    ) async {
      expect(vhSheetReleaseTarget(0.73, 0), 1);
      expect(vhSheetReleaseTarget(0.71, 0), 0);
      expect(vhSheetReleaseTarget(0.2, -201), 1, reason: 'flicked up');
      expect(vhSheetReleaseTarget(0.9, 151), 0, reason: 'flicked down');
      expect(vhSheetReleaseTarget(0.5, -199), 0);
      expect(vhSheetReleaseTarget(1.04, 900), 1, reason: 'from a stretch');
      expect(vhSheetReleaseTarget(-0.02, -900), 0);

      await pump(tester);
      final rest = card(tester);
      // Half way, held still, then let go: back into the card.
      final drag = await tester.startGesture(rest.center);
      await drag.moveBy(const Offset(0, -30));
      await drag.moveBy(Offset(0, -rest.top * 0.5));
      await tester.pump(const Duration(seconds: 1));
      await drag.up();
      await tester.pumpAndSettle();
      expect(p(), 0);
      // A short quick flick up from low down: open.
      await tester.flingFrom(rest.center, const Offset(0, -120), 800);
      await tester.pumpAndSettle();
      expect(p(), 1);
    });

    testWidgets('a drag down anywhere on the open player takes it back', (
      tester,
    ) async {
      await pump(tester);
      sheet.open();
      await tester.pumpAndSettle();
      final drag = await tester.startGesture(const Offset(200, 300));
      // The sheet takes a downward move early, before a control inside.
      await drag.moveBy(const Offset(0, 12));
      await tester.pump();
      expect(p(), lessThan(1));
      final before = p();
      await drag.moveBy(const Offset(0, 100));
      await tester.pump();
      expect(before - p(), moreOrLessEquals(100 / card(tester).top));
      // Let go there, held still, still mostly open: it opens again.
      await tester.pump(const Duration(seconds: 1));
      await drag.up();
      await tester.pumpAndSettle();
      expect(p(), 1);
      // A flick down from anywhere on it: back into the card.
      await tester.flingFrom(const Offset(200, 400), const Offset(0, 80), 900);
      await tester.pumpAndSettle();
      expect(p(), 0);
    });

    testWidgets('below its place the card sinks, and past 70 points stops '
        'playback', (tester) async {
      await pump(tester);
      final rest = card(tester);
      Rect shown() => tester.getRect(find.byKey(VhFloatingBar.cardKey));
      final drag = await tester.startGesture(rest.center);
      await drag.moveBy(const Offset(0, 30));
      final start = shown().top;
      await drag.moveBy(const Offset(0, 50));
      await tester.pump();
      final sunk = shown().top - start;
      expect(sunk, inExclusiveRange(10, 50), reason: 'held back by the band');
      expect(sheet.isOpen, isFalse);
      await tester.pump(const Duration(seconds: 1));
      await drag.up();
      await tester.pumpAndSettle();
      expect(log, isEmpty, reason: 'only 50 points: back to its place');
      expect(shown().top, moreOrLessEquals(start - 0, epsilon: 0.5));

      final again = await tester.startGesture(rest.center);
      await again.moveBy(const Offset(0, 30));
      await again.moveBy(const Offset(0, 90));
      await tester.pump(const Duration(seconds: 1));
      await again.up();
      await tester.pumpAndSettle();
      expect(log, ['stop']);
      expect(p(), 0);
    });

    testWidgets('a finger landing on the moving sheet holds it', (
      tester,
    ) async {
      await pump(tester);
      sheet.open();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final caught = p();
      expect(caught, inExclusiveRange(0.2, 0.8));
      final finger = await tester.startGesture(const Offset(200, 700));
      await tester.pump(const Duration(milliseconds: 200));
      expect(p(), caught, reason: 'held where it was caught');
      await finger.up();
      await tester.pumpAndSettle();
      expect(p(), caught > VhMotion.sheetOpenPast ? 1 : 0);
    });
  });

  group('the shape', () {
    testWidgets('starts as the card and keeps its corners until 0.94', (
      tester,
    ) async {
      await pump(tester);
      final rest = card(tester);
      sheet.jumpTo(0.001);
      await tester.pump();
      expect(
        panel(tester).outerRect.top,
        moreOrLessEquals(rest.top, epsilon: 1),
      );
      expect(
        panel(tester).outerRect.left,
        moreOrLessEquals(rest.left, epsilon: 1),
      );
      for (final at in [0.05, 0.5, 0.94]) {
        sheet.jumpTo(at);
        await tester.pump();
        expect(panel(tester).tlRadiusX, VhDock.bar / 2, reason: 'at $at');
      }
      sheet.jumpTo(0.97);
      await tester.pump();
      expect(panel(tester).tlRadiusX, inExclusiveRange(0, VhDock.bar / 2));
      sheet.jumpTo(1);
      await tester.pump();
      expect(panel(tester).tlRadiusX, 0);
    });

    testWidgets('the cover flies from the card cover to the big cover, never '
        'blank, decoded once', (tester) async {
      await pump(tester);
      final from = tester.getRect(find.byKey(const Key('card-cover')));
      final to = tester.getRect(
        find.byKey(const Key('big-cover'), skipOffstage: false),
      );
      sheet.jumpTo(0.02);
      await tester.pump();
      final start = tester.getRect(find.byKey(const Key('flying')));
      expect(start.center.dx, moreOrLessEquals(from.center.dx, epsilon: 6));
      expect(start.center.dy, moreOrLessEquals(from.center.dy, epsilon: 12));
      expect(start.width, moreOrLessEquals(from.width, epsilon: 8));

      sheet.jumpTo(0);
      await tester.pump();
      sheet.open();
      await tester.pump();
      var frames = 0;
      while (p() < VhMotion.sheetHandoff) {
        await tester.pump(const Duration(milliseconds: 16));
        if (p() <= VhMotion.sheetShown || p() >= VhMotion.sheetHandoff) {
          continue;
        }
        frames++;
        final raw = tester.widget<RawImage>(
          find.descendant(
            of: find.byKey(const Key('flying')),
            matching: find.byType(RawImage),
          ),
        );
        expect(raw.image, isNotNull, reason: 'a picture on every frame');
      }
      expect(frames, greaterThan(10));
      sheet.jumpTo(0.998);
      await tester.pump();
      final end = tester.getRect(find.byKey(const Key('flying')));
      expect(end.center.dx, moreOrLessEquals(to.center.dx, epsilon: 1));
      expect(end.center.dy, moreOrLessEquals(to.center.dy, epsilon: 1));
      expect(end.width, greaterThan(to.width * 0.99));
      await tester.pumpAndSettle();
      expect(picture.decoded, 1, reason: 'one picture, from memory');
    });

    testWidgets('the parts come in from the bottom up', (tester) async {
      await pump(tester);
      double shown(String part) => tester
          .widget<Opacity>(
            find
                .ancestor(of: find.text(part), matching: find.byType(Opacity))
                .first,
          )
          .opacity;
      sheet.jumpTo(0.3);
      await tester.pump();
      expect(shown('utility'), 0);
      expect(shown('top'), 0);
      sheet.jumpTo(0.5);
      await tester.pump();
      expect(shown('utility'), VhSheetSlice.utility.opacity(0.5));
      expect(shown('utility'), greaterThan(shown('transport')));
      expect(shown('transport'), greaterThan(shown('top')));
      expect(shown('top'), 0);
      sheet.jumpTo(0.95);
      await tester.pump();
      expect(shown('utility'), 1);
      expect(shown('top'), inExclusiveRange(0, 1));
    });
  });

  group('Back', () {
    testWidgets('folds the open player into the card', (tester) async {
      await pump(tester);
      sheet.open();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(p(), inExclusiveRange(0, 1), reason: 'seen on its way');
      await tester.pumpAndSettle();
      expect(p(), 0);
      expect(find.text('library'), findsOneWidget);
    });

    testWidgets('the back swipe shrinks it under the finger; let go folds, '
        'swipe back reopens', (tester) async {
      await pump(tester);
      sheet.open();
      await tester.pumpAndSettle();
      await _back(tester, 'startBackGesture', 0);
      await _back(tester, 'updateBackGestureProgress', 0.4);
      await tester.pump();
      expect(p(), moreOrLessEquals(0.6));
      await _back(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(p(), 1);

      await _back(tester, 'startBackGesture', 0);
      await _back(tester, 'updateBackGestureProgress', 0.3);
      await tester.pump();
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(p(), 0);
    });
  });

  testWidgets('reduced motion settles on the spring with no carry', (
    tester,
  ) async {
    await pump(tester, reduced: true);
    sheet.open();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final calm = SpringSimulation(VhMotion.sheetSettle, 0, 1, 0);
    expect(p(), moreOrLessEquals(calm.x(0.1), epsilon: 0.03));
    var top = 0.0;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      top = math.max(top, sheet.position.value);
    }
    expect(top, 1, reason: 'never past the top');
  });

  testWidgets('folded in Settings the round cover does not drag', (
    tester,
  ) async {
    await pump(tester, folded: true);
    final drag = await tester.startGesture(card(tester).center);
    await drag.moveBy(const Offset(0, -150));
    await tester.pump();
    expect(p(), 0);
    await drag.up();
  });
}

Future<void> _back(WidgetTester tester, String method, [double? progress]) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/backgesture',
      const StandardMethodCodec().encodeMethodCall(
        MethodCall(method, {
          'touchOffset': [5.0, 300.0],
          'progress': progress ?? 0.0,
          'swipeEdge': 0,
        }),
      ),
      (_) {},
    );

const _cardBox = VhFloatingBar.cardKey;

const _items = [
  VhNavItem(icon: VhIcons.queue, selectedIcon: VhIcons.queueFill, label: 'A'),
  VhNavItem(
    icon: VhIcons.settings,
    selectedIcon: VhIcons.settingsFill,
    label: 'B',
  ),
];

/// A stand-in for the full player: a big cover in a fixed place, and a
/// part for each share of the way.
class _Player extends StatelessWidget {
  const _Player({required this.sheet});

  final VhPlayerSheetController sheet;

  @override
  Widget build(BuildContext context) {
    Widget part(VhSheetSlice slice, String name) => VhSheetSection(
      progress: sheet.progress,
      slice: slice,
      child: SizedBox(height: 48, child: Center(child: Text(name))),
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          part(VhSheetSlice.top, 'top'),
          Padding(
            padding: const EdgeInsets.all(40),
            child: SizedBox.square(
              key: sheet.coverKey,
              dimension: 300,
              child: const SizedBox.expand(key: Key('big-cover')),
            ),
          ),
          part(VhSheetSlice.seek, 'seek'),
          part(VhSheetSlice.transport, 'transport'),
          part(VhSheetSlice.utility, 'utility'),
        ],
      ),
    );
  }
}

/// A picture that counts how often it is decoded.
class _CountingImage extends ImageProvider<_CountingImage> {
  int decoded = 0;
  late ui.Image image;

  @override
  Future<_CountingImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _CountingImage key,
    ImageDecoderCallback decode,
  ) {
    decoded++;
    return OneFrameImageStreamCompleter(
      SynchronousFuture(ImageInfo(image: image.clone())),
    );
  }
}
