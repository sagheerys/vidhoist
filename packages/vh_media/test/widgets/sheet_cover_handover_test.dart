import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';

import '../playback/fake_player_port.dart';

/// **Guard: the phone player's cover is on screen, once, on every frame of
/// every way the sheet moves.** Three pictures take turns being the cover:
/// the floating card's own, the copy that flies between the card and the
/// player, and the player's big tilted cover. The card hid its cover as
/// soon as the sheet left it, while the copy waited for a hundredth of the
/// way before showing; in between no cover was drawn at all. Closing on its
/// spring spends a sixth of a second in that last hundredth, so the cover
/// blinked out just before it landed in the card, and on a 120 Hz screen
/// the first frame of opening often fell there too. Here every frame of
/// opening, of a slow drag from the open player down into the card and
/// below it, of letting go, and of the back swipe has exactly one cover at
/// full strength, and it never jumps further than the sheet moved.
void main() {
  late VhAudioHandler handler;
  late VhPlayerSheetController sheet;
  final picture = _Picture();

  setUpAll(() async => picture.image = await createTestImage());
  setUp(() {
    final store = MemoryKeyValueStore();
    final mutex = PrefsMutex();
    handler = VhAudioHandler(
      player: FakePlayerPort(),
      resolver: PlaybackSourceResolver(
        endpoint: ServerStreamEndpoint(
          buildUrl: (name) => 'https://srv/download/$name',
          headers: const {},
        ),
        fileExists: (_) => false,
      ),
      positions: PlaybackPositionStore(store: store, mutex: mutex),
      prefs: PlaybackPrefs(store: store, mutex: mutex),
      stateStore: AudioStateStore(store: store, mutex: mutex),
      saveInterval: const Duration(hours: 1),
    );
    sheet = VhPlayerSheetController();
  });
  tearDown(() {
    sheet.dispose();
    handler.dispose();
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 914);
    addTearDown(tester.view.reset);
    Widget art(BuildContext context, PlaylistItem item) =>
        Image(image: picture, fit: BoxFit.cover);
    await tester.runAsync(() async {
      await handler.playItems([
        const PlaylistItem(
          canonicalUrl: 'https://x/0',
          title: 'Song',
          serverFilename: '0.mp3',
          isAudio: true,
        ),
      ]);
      await handler.pause();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: vhTheme(VhVariant.phone, Brightness.dark),
        localizationsDelegates: VhLocalizations.localizationsDelegates,
        supportedLocales: VhLocalizations.supportedLocales,
        home: VhAdaptiveScaffold(
          items: _items,
          selectedIndex: 0,
          onSelected: (_) {},
          body: VhPlayerSheet(
            controller: sheet,
            page: const Center(child: Text('library')),
            player: VhAudioScreen(handler: handler, artwork: art, sheet: sheet),
            cover: VhSheetCover(
              picture: VhPlayerCover(handler: handler, artwork: art),
              radius: VhTiltedArtwork.plateRadius,
              angle: VhTiltedArtwork.tilt,
            ),
          ),
          dock: VhPlayerDock(
            handler: handler,
            items: _items,
            selectedIndex: 0,
            onSelected: (_) {},
            sheet: sheet,
            artwork: art,
            onOpen: sheet.open,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The covers drawn now, each with how strongly and where.
  List<_Seen> covers(WidgetTester tester) => [
    for (final element in find.byType(RawImage, skipOffstage: false).evaluate())
      if (_strength(element) case final strength when strength > 0)
        _Seen(element, strength, _bounds(element)),
  ];

  /// Looks at every frame until the sheet rests, through [step], and checks
  /// the one-cover rule and that the cover moved no further than the sheet.
  Future<void> watch(
    WidgetTester tester,
    String what,
    Future<void> Function(int frame) step, {
    int? frames,
  }) async {
    final reach = _reach(tester);
    _Seen? last;
    var lastAt = sheet.position.value;
    for (var frame = 0; frame < (frames ?? 300); frame++) {
      await step(frame);
      final at = sheet.position.value;
      final seen = covers(tester);
      final where = '$what, frame $frame at ${at.toStringAsFixed(4)}';
      expect(seen, hasLength(1), reason: '$where: covers drawn $seen');
      final cover = seen.single;
      expect(cover.strength, greaterThan(0.98), reason: where);
      if (last != null) {
        final allowed = (at - lastAt).abs() * reach + 2;
        expect(
          (cover.rect.center - last.rect.center).distance,
          lessThanOrEqualTo(allowed),
          reason: '$where: the cover jumped',
        );
        expect(
          (cover.rect.width - last.rect.width).abs(),
          lessThanOrEqualTo(allowed),
          reason: '$where: the cover changed size at once',
        );
      }
      last = cover;
      lastAt = at;
      // Without a set number of frames, until the sheet comes to rest.
      if (frames == null && frame > 0 && !sheet.isMoving) break;
    }
  }

  // A 120 Hz screen, like the phones the sheet is made for.
  const frame = Duration(microseconds: 8333);

  testWidgets('opening from the card', (tester) async {
    await pump(tester);
    sheet.open();
    await watch(tester, 'opening', (_) => tester.pump(frame));
    expect(sheet.progress.value, 1);
  });

  testWidgets('a slow drag from the open player down into the card and '
      'below it, then letting go', (tester) async {
    await pump(tester);
    sheet.open();
    await tester.pumpAndSettle();
    final travel = sheet.geometry!.travel;
    final finger = await tester.startGesture(const Offset(200, 640));
    // Past the drag's slop first, then three points a frame all the way
    // down and 30 points past the card's place.
    await finger.moveBy(const Offset(0, 12));
    await tester.pump(frame);
    final steps = ((travel + 30) / 3).ceil();
    await watch(tester, 'dragging', frames: steps, (_) async {
      await finger.moveBy(const Offset(0, 3));
      await tester.pump(frame);
    });
    expect(sheet.position.value, lessThan(0), reason: 'sunk below the card');
    await finger.up();
    await watch(tester, 'letting go', (_) => tester.pump(frame));
    expect(sheet.position.value, 0);
    expect(handler.mediaItem.value, isNotNull, reason: 'not pulled far');
  });

  testWidgets('a flick down from the open player', (tester) async {
    await pump(tester);
    sheet.open();
    await tester.pumpAndSettle();
    await tester.flingFrom(const Offset(200, 640), const Offset(0, 80), 900);
    await watch(tester, 'closing', (_) => tester.pump(frame));
    expect(sheet.position.value, 0);
  });

  testWidgets('the back swipe, cancelled and then let go', (tester) async {
    await pump(tester);
    sheet.open();
    await tester.pumpAndSettle();
    await _back(tester, 'startBackGesture', 0);
    await watch(tester, 'swiping', frames: 40, (i) async {
      await _back(tester, 'updateBackGestureProgress', (i + 1) / 40 * 0.6);
      await tester.pump(frame);
    });
    await _back(tester, 'cancelBackGesture');
    await watch(tester, 'cancelled', (_) => tester.pump(frame));
    expect(sheet.progress.value, 1);
    await _back(tester, 'startBackGesture', 0);
    await _back(tester, 'updateBackGestureProgress', 0.3);
    await tester.pump(frame);
    await _back(tester, 'commitBackGesture');
    await watch(tester, 'folding', (_) => tester.pump(frame));
    expect(sheet.position.value, 0);
  });
}

/// The farthest the cover can move for the whole of the sheet's way: from
/// the card's cover to the big one, plus the card sinking below its place.
double _reach(WidgetTester tester) {
  final big = tester.getRect(find.byType(VhTiltedArtwork, skipOffstage: false));
  final card = tester.getRect(find.byKey(VhFloatingCard.coverKey));
  return (big.center - card.center).distance +
      big.width * 1.1 +
      tester.view.physicalSize.height;
}

/// How strongly a picture is drawn: the product of the fades above it, and
/// nothing at all under an offstage branch.
double _strength(Element element) {
  final raw = element.widget as RawImage;
  if (raw.image == null) return 0;
  var strength = 1.0;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Offstage && widget.offstage) strength = 0;
    if (widget is Visibility && !widget.visible) strength = 0;
    if (widget is Opacity) strength *= widget.opacity;
    if (widget is FadeTransition) strength *= widget.opacity.value;
    return strength > 0;
  });
  return strength;
}

/// Where the picture is drawn on screen, turned or not.
Rect _bounds(Element element) {
  final box = element.renderObject! as RenderBox;
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

class _Seen {
  _Seen(this.element, this.strength, this.rect);

  final Element element;
  final double strength;
  final Rect rect;

  @override
  String toString() =>
      '${element.widget.runtimeType} ${strength.toStringAsFixed(2)} '
      '${rect.center} ${rect.width.toStringAsFixed(1)}';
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

const _items = [
  VhNavItem(icon: VhIcons.queue, selectedIcon: VhIcons.queueFill, label: 'A'),
  VhNavItem(
    icon: VhIcons.settings,
    selectedIcon: VhIcons.settingsFill,
    label: 'B',
  ),
];

/// One picture for all three covers, ready at once.
class _Picture extends ImageProvider<_Picture> {
  late ui.Image image;

  @override
  Future<_Picture> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Picture key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(
        SynchronousFuture(ImageInfo(image: image.clone())),
      );
}
