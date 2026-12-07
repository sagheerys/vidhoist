import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:vidhoist_mobile/di.dart';
import 'package:vidhoist_mobile/features/audio/audio_route.dart';
import 'package:vidhoist_mobile/features/audio/audio_screen.dart';
import 'package:vidhoist_mobile/features/downloads_library/artwork_view.dart';
import 'package:vidhoist_mobile/features/downloads_library/library_providers.dart';
import 'package:vidhoist_mobile/features/player/playback_providers.dart';
import 'package:vidhoist_mobile/features/player/sidecar_subtitles.dart';
import 'package:vidhoist_mobile/features/settings/settings_state.dart';

import 'fake_audio_port.dart';

/// **Guard: on a phone the music player is one sheet that comes out of
/// the floating card and goes back into it**, however it is opened: the
/// card's cover, the `/audio` address, from the card peeking out in
/// Settings. No page is pushed for it there, and Back folds it without
/// leaving the screen behind. A tablet keeps the `/audio` page, rising
/// from its own floating card. And its cover, once shown, is never asked
/// for again: a clip with no wide picture used to ask the network for it
/// on every view (the card, the round cover, the card peeking out and the
/// player) and showed blank until the refusal came back.
void main() {
  const kept = '/data/user/0/com.yasir.vidhoist/files/kept_covers/a1b2.jpg';
  const wide = 'https://i.ytimg.com/vi/MfDROnE8FG8/maxresdefault.jpg';
  final song = PlaylistItem(
    canonicalUrl: 'https://www.youtube.com/watch?v=MfDROnE8FG8',
    title: 'Evening tunes',
    artworkUrl: kept,
    localPath: '/media/evening.m4a',
    isAudio: true,
    duration: const Duration(minutes: 4),
  );

  late VhAudioHandler handler;
  late GoRouter router;
  late ValueNotifier<bool> settings;

  setUp(forgetMissingCovers);
  // The sheet lives for the app's run; each test starts with it folded.
  tearDown(() => playerSheet.jumpTo(0));

  Future<void> pump(WidgetTester tester, {bool tablet = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = tablet
        ? const Size(1280, 800)
        : const Size(360, 800);
    addTearDown(tester.view.reset);
    // Made outside the test's fake clock, whose pending timers it would
    // otherwise leave behind.
    await tester.runAsync(() async {
      handler = fakeAudioHandler(FakeAudioPort());
    });
    settings = ValueNotifier(false);
    final c = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        secretStoreProvider.overrideWithValue(MemorySecretStore()),
        prefsMutexProvider.overrideWithValue(PrefsMutex()),
        initialSettingsProvider.overrideWithValue(const PhoneSettings()),
        audioHandlerProvider.overrideWithValue(handler),
        localMediaProvider.overrideWith((ref) async => const []),
        subtitleCacheProvider.overrideWith(_NoSubtitles.new),
      ],
    );
    addTearDown(c.dispose);
    router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => _Shell(settings: settings),
        ),
        GoRoute(path: '/audio', pageBuilder: audioPage),
      ],
    );
    addTearDown(router.dispose);
    await tester.runAsync(() async {
      await handler.playItems([song], startIndex: 0);
      await handler.pause();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(
          theme: vhTheme(VhVariant.phone, Brightness.dark),
          localizationsDelegates: VhLocalizations.localizationsDelegates,
          supportedLocales: VhLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(() => handler.dispose());
  }

  Rect cardRect(WidgetTester tester) =>
      tester.getRect(find.byKey(VhFloatingBar.cardKey));
  Rect panel(WidgetTester tester) => tester
      .widget<ClipRRect>(find.byKey(VhPlayerSheet.panelKey))
      .clipper!
      .getClip(const Size(360, 800))
      .outerRect;
  double p() => playerSheet.progress.value;
  final screen = Offset.zero & const Size(360, 800);

  testWidgets('a tap on the card opens the sheet out of it, and the chevron '
      'folds it back; no page is pushed', (tester) async {
    await pump(tester);
    final card = cardRect(tester);
    final slot = tester.getRect(find.byKey(VhFloatingCard.coverKey));
    await tester.tap(find.byKey(VhFloatingCard.coverKey), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final start = panel(tester);
    expect(start.top, inExclusiveRange(card.top - 40, card.top));
    expect(start.left, lessThan(card.left + 1));
    final flying = tester.getRect(
      find.descendant(
        of: find.byKey(VhPlayerSheet.flightKey),
        matching: find.byType(VhPlayerCover),
      ),
    );
    expect(flying.center.dy, moreOrLessEquals(slot.center.dy, epsilon: 40));
    // Watched on its way, not arriving at once.
    await tester.pump(const Duration(milliseconds: 100));
    expect(p(), inExclusiveRange(0.2, 0.6));
    await tester.pumpAndSettle();
    expect(panel(tester), screen);
    expect(router.canPop(), isFalse, reason: 'no page for the player');
    expect(
      tester.getRect(find.byType(VhTiltedArtwork)).width,
      greaterThan(slot.width * 4),
    );

    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is VhIcon && w.icon == VhIcons.chevronDown,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(panel(tester).top, inExclusiveRange(0, card.top));
    await tester.pumpAndSettle();
    expect(p(), 0);
    expect(find.text('library'), findsOneWidget);
  });

  testWidgets('the /audio address on a phone opens the sheet and leaves no '
      'page', (tester) async {
    await pump(tester);
    router.push('/audio');
    await tester.pumpAndSettle();
    expect(p(), 1);
    expect(router.canPop(), isFalse);
    expect(find.byType(AudioScreen), findsOneWidget, reason: 'the sheet only');
  });

  testWidgets('from the card peeking out in Settings, and Back folds only the '
      'player', (tester) async {
    await pump(tester);
    settings.value = true;
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VhFloatingBar.roundKey));
    await tester.pumpAndSettle();
    final card = cardRect(tester);
    expect(card.height, VhDock.card, reason: 'peeking');

    await tester.tap(find.byKey(VhFloatingCard.coverKey), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(panel(tester).top, inExclusiveRange(card.top - 40, card.top));
    await tester.pumpAndSettle();
    // Long past the peek's time: the card waits under the player.
    await tester.pump(VhDock.peekTime * 2);
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(p(), 0, reason: 'one Back');
    expect(cardRect(tester).height, VhDock.card, reason: 'still peeking');
    await tester.pump(VhDock.peekTime);
    await tester.pumpAndSettle();
    expect(cardRect(tester).height, VhDock.bar, reason: 'then it folds');
  });

  testWidgets('a tablet keeps the page, rising from its floating card', (
    tester,
  ) async {
    await pump(tester, tablet: true);
    expect(find.byType(VhPlayerDock), findsNothing);
    expect(find.byType(VhPlayerSheet), findsNothing);
    await tester.tap(find.text('Evening tunes').first);
    await tester.pump();
    await tester.pump();
    await tester.pump(VhMotion.sheetPage ~/ 2);
    expect(
      tester.getTopLeft(find.byType(VhAudioScreen)).dy,
      greaterThan(0),
      reason: 'it slides up from below',
    );
    await tester.pumpAndSettle();
    expect(router.canPop(), isTrue, reason: 'a page of its own');
    expect(find.byType(VhAudioScreen), findsOneWidget);
  });

  testWidgets('a cover with no wide picture is asked for once, not on every '
      'view', (tester) async {
    await pump(tester);
    final asked = <Element>{};
    void look() => asked.addAll(
      find
          .byWidgetPredicate(
            (w) => w is CachedNetworkImage && w.imageUrl == wide,
            skipOffstage: false,
          )
          .evaluate(),
    );
    look();
    final first = tester.widget<CachedNetworkImage>(
      find
          .byWidgetPredicate(
            (w) => w is CachedNetworkImage,
            skipOffstage: false,
          )
          .first,
    );
    // The network refuses it, as it does for most music: the image shows
    // what it was given for that case.
    first.errorWidget!(asked.first, wide, Exception('404'));
    final before = asked.length;

    Future<void> watch(Duration total) async {
      for (var t = Duration.zero; t < total; t += VhMotion.tap ~/ 4) {
        await tester.pump(VhMotion.tap ~/ 4);
        look();
      }
      await tester.pumpAndSettle();
      look();
    }

    // The screens are built again, as the shell often is: what was built
    // with the wide picture asks no more.
    settings.value = true;
    await watch(VhMotion.medium);
    settings.value = false;
    await watch(VhMotion.medium);
    // Open the player: the flight and the big cover.
    await tester.tap(find.byKey(VhFloatingCard.coverKey), warnIfMissed: false);
    await watch(VhMotion.slow);
    expect(
      find.descendant(
        of: find.byType(VhTiltedArtwork),
        matching: find.byWidgetPredicate(
          (w) => w is Image && w.image is FileImage,
        ),
      ),
      findsOneWidget,
      reason: 'the kept picture, at once',
    );
    // Close it, go to Settings, peek.
    await tester.binding.handlePopRoute();
    await watch(VhMotion.slow);
    settings.value = true;
    await watch(VhMotion.medium);
    await tester.tap(find.byKey(VhFloatingBar.roundKey));
    await watch(VhMotion.medium);

    expect(asked, hasLength(before), reason: 'never asked again');
  });
}

/// The phone's shell as far as the player goes: the sheet over the
/// screens with the floating card on a phone, folded in "Settings", and
/// the tablet's own floating card.
class _Shell extends ConsumerWidget {
  const _Shell({required this.settings});

  final ValueNotifier<bool> settings;

  static const _items = [
    VhNavItem(
      icon: VhIcons.queue,
      selectedIcon: VhIcons.queueFill,
      label: 'Library',
    ),
    VhNavItem(
      icon: VhIcons.settings,
      selectedIcon: VhIcons.settingsFill,
      label: 'Settings',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handler = ref.watch(audioHandlerProvider);
    final phone = !VhAdaptiveScaffold.hasRail(context);
    return ValueListenableBuilder(
      valueListenable: settings,
      builder: (context, folded, _) => VhAdaptiveScaffold(
        items: _items,
        selectedIndex: folded ? 1 : 0,
        onSelected: (_) {},
        body: phone
            ? VhPlayerSheet(
                controller: playerSheet,
                page: const Center(child: Text('library')),
                player: AudioScreen(sheet: playerSheet),
                cover: VhSheetCover(
                  picture: VhPlayerCover(
                    handler: handler,
                    artwork: coverBuilderFor(ref),
                  ),
                  radius: VhTiltedArtwork.plateRadius,
                  angle: VhTiltedArtwork.tilt,
                ),
              )
            : const SizedBox.expand(),
        dock: phone
            ? VhPlayerDock(
                handler: handler,
                items: _items,
                selectedIndex: folded ? 1 : 0,
                onSelected: (_) {},
                folded: folded,
                sheet: playerSheet,
                artwork: coverBuilderFor(ref),
                onOpen: () => openPlayer(context),
              )
            : null,
        railDock: VhRailPlayerDock(
          handler: handler,
          folded: folded,
          artwork: coverBuilderFor(ref),
          onOpen: () => openPlayer(context),
        ),
      ),
    );
  }
}

class _NoSubtitles extends SubtitleCache {
  @override
  Map<String, Map<String, List<VhCaptionLine>>> build() => const {};
}
