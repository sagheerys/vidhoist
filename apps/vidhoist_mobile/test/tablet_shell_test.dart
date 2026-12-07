import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:vidhoist_mobile/di.dart';
import 'package:vidhoist_mobile/features/audio/audio_route.dart';
import 'package:vidhoist_mobile/features/downloads_library/library_providers.dart';
import 'package:vidhoist_mobile/features/home/reception.dart';
import 'package:vidhoist_mobile/features/pc/pc_follow.dart';
import 'package:vidhoist_mobile/features/player/sidecar_subtitles.dart';
import 'package:vidhoist_mobile/features/settings/settings_state.dart';
import 'package:vidhoist_mobile/features/shell/shell_frame.dart';
import 'package:vidhoist_mobile/features/shell/shell_tabs.dart';
import 'package:vidhoist_mobile/features/shell/stop_hint.dart';
import 'package:vidhoist_mobile/features/update/update_state.dart';

import 'device_matrix.dart';
import 'fake_audio_port.dart';

/// **Guard: the shell's frame on a tablet.** Beside the rail the player is
/// a floating card of its own in the content column, and the round add
/// button stands beside it, still when playback starts, turning into the
/// paste button with its bubble when a link waits; there is no full-width
/// clipboard bar and no solid mini player any more. In Settings the card
/// folds to the foot of the rail and peeks out from there. The panel
/// beside the content hides the card; folding it brings the card back
/// with a button that unfolds it again. Every list ends clear of the card.
///
/// An 8-inch tablet upright gets the phone's shape and the rail on its
/// side: turned either way while playing, the player keeps what it was
/// doing, folded, peeking or open.
void main() {
  const url = 'https://www.youtube.com/watch?v=MfDROnE8FG8';
  const upright = Size(800, 1280);
  const inset = 24.0;

  late VhAudioHandler handler;
  late GoRouter router;
  late ValueNotifier<int> branch;
  late ProviderContainer c;

  tearDown(() => playerSheet.snap(open: false));

  void size(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(bottom: inset);
    tester.view.viewPadding = const FakeViewPadding(bottom: inset);
  }

  Widget app({String lang = 'en', Brightness brightness = Brightness.dark}) =>
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(
          locale: Locale(lang),
          theme: vhTheme(VhVariant.phone, brightness, language: lang),
          localizationsDelegates: VhLocalizations.localizationsDelegates,
          supportedLocales: VhLocalizations.supportedLocales,
          routerConfig: router,
        ),
      );

  /// Starts two clips, paused, as a session restored from the last run is.
  Future<void> play(WidgetTester tester) => tester.runAsync(() async {
    await handler.playItems([
      const PlaylistItem(
        canonicalUrl: 'https://vimeo.com/1',
        title: 'Evening tunes',
        uploader: 'Wanderer',
        localPath: '/media/evening.m4a',
        isAudio: true,
        duration: Duration(minutes: 4),
      ),
      const PlaylistItem(
        canonicalUrl: 'https://vimeo.com/2',
        title: 'Morning tunes',
        localPath: '/media/morning.m4a',
        isAudio: true,
        duration: Duration(minutes: 3),
      ),
    ], startIndex: 0);
    await handler.pause();
  });

  Future<void> setUpShell(WidgetTester tester) async {
    await tester.runAsync(() async {
      handler = fakeAudioHandler(FakeAudioPort());
    });
    addTearDown(() => handler.dispose());
    branch = ValueNotifier(ShellBranch.library);
    c = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        secretStoreProvider.overrideWithValue(MemorySecretStore()),
        prefsMutexProvider.overrideWithValue(PrefsMutex()),
        initialSettingsProvider.overrideWithValue(const PhoneSettings()),
        audioHandlerProvider.overrideWithValue(handler),
        localMediaProvider.overrideWith((ref) async => const []),
        subtitleCacheProvider.overrideWith(_NoSubtitles.new),
        pcRunningProvider.overrideWithValue(0),
        updatePendingProvider.overrideWithValue(null),
        // Shown already: each test looks at the card, not at the hint.
        stopHintSpentProvider.overrideWith((ref) => true),
      ],
    );
    addTearDown(c.dispose);
    router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => ValueListenableBuilder(
            valueListenable: branch,
            builder: (context, at, _) => ShellFrame(
              branch: at,
              onBranch: (i) => branch.value = i,
              child: const _Screens(),
            ),
          ),
        ),
        GoRoute(path: '/audio', pageBuilder: audioPage),
      ],
    );
    addTearDown(router.dispose);
  }

  Future<void> pump(
    WidgetTester tester, {
    Size at = upright,
    bool playing = false,
  }) async {
    size(tester, at);
    addTearDown(tester.view.reset);
    await setUpShell(tester);
    if (playing) await play(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
  }

  Finder railCard() => find.byKey(VhRailPlayer.cardKey);
  Rect add(WidgetTester tester) =>
      tester.getRect(find.byKey(VhAddButton.buttonKey));

  Future<void> turn(WidgetTester tester, Size to) async {
    size(tester, to);
    await tester.pumpAndSettle();
  }

  group('the card and the add button', () {
    testWidgets('no mini player, no clipboard bar: the floating card, and '
        'the add button beside it, still when playback starts', (tester) async {
      await pump(tester);
      final before = add(tester);
      expect(railCard(), findsNothing);
      await play(tester);
      await tester.pumpAndSettle();
      expect(railCard(), findsOneWidget);
      expect(find.byTooltip('Close player'), findsNothing);
      expect(add(tester), before);
      final card = tester.getRect(railCard());
      expect(before.center.dy, moreOrLessEquals(card.center.dy));
      expect(before.left, greaterThan(card.right), reason: 'beside it');
      expect(card.right, lessThanOrEqualTo(800), reason: 'English: rail left');
      expect(card.left, greaterThanOrEqualTo(VhRail.width + 1));
    });

    testWidgets('a copied link: the button turns to paste with its bubble '
        'for a while, and no bar stretches across', (tester) async {
      await pump(tester, playing: true);
      c.read(clipboardUrlProvider.notifier).state = url;
      await tester.pump();
      await tester.pump(VhMotion.reveal);
      expect(find.byKey(VhAddButton.bubbleKey), findsOneWidget);
      expect(find.byTooltip('Paste link'), findsOneWidget);
      final card = tester.getRect(railCard());
      expect(add(tester).center.dy, moreOrLessEquals(card.center.dy));
      await tester.pump(VhDock.bubbleTime);
      await tester.pumpAndSettle();
      expect(find.byKey(VhAddButton.bubbleKey), findsNothing);
      expect(find.byTooltip('Paste link'), findsOneWidget, reason: 'still');
    });

    testWidgets('the last row scrolls clear of the card by a margin', (
      tester,
    ) async {
      await pump(tester, playing: true);
      await tester.fling(
        find.byKey(_Screens.listKey),
        const Offset(0, -20000),
        3000,
      );
      await tester.pumpAndSettle();
      final last = tester.getRect(find.text('row ${_Screens.rows - 1}'));
      final card = tester.getRect(railCard());
      expect(card.top - last.bottom, moreOrLessEquals(VhDock.side));
    });

    testWidgets('the panel beside the content hides the card; folded, the '
        'card comes back with a button that unfolds it', (tester) async {
      await pump(tester, at: const Size(1280, 800), playing: true);
      expect(find.byType(VhNowPlayingPanel), findsOneWidget);
      expect(railCard(), findsNothing);
      await tester.tap(find.byTooltip('Fold the player panel'));
      await tester.pumpAndSettle();
      expect(find.byType(VhNowPlayingPanel), findsNothing);
      expect(railCard(), findsOneWidget);
      expect(tester.getRect(railCard()).width, VhBreakpoint.player);
      await tester.tap(find.byTooltip('Show the player panel'));
      await tester.pumpAndSettle();
      expect(find.byType(VhNowPlayingPanel), findsOneWidget);
      expect(railCard(), findsNothing);
    });

    testWidgets('a tap on the card opens the player page', (tester) async {
      await pump(tester, playing: true);
      await tester.tap(find.text('Evening tunes'));
      await tester.pumpAndSettle();
      expect(router.canPop(), isTrue);
      expect(find.byType(VhAudioScreen), findsOneWidget);
    });
  });

  group('Settings', () {
    testWidgets('the card folds to the foot of the rail and the add button '
        'hides; a tap peeks it out, a scroll folds it', (tester) async {
      await pump(tester, playing: true);
      branch.value = ShellBranch.settings;
      await tester.pumpAndSettle();
      expect(railCard(), findsNothing);
      final ring = tester.getRect(find.byKey(VhRailPlayer.ringKey));
      expect(ring.center.dx, VhRail.width / 2);
      expect(ring.bottom, 1280 - inset - VhDock.lift);
      await tester.tap(find.byKey(VhRailPlayer.roundKey));
      await tester.pumpAndSettle();
      expect(railCard(), findsOneWidget);
      await tester.drag(find.byKey(_Screens.listKey), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(railCard(), findsNothing);
      // Long past its time: nothing is pending.
      await tester.pump(VhDock.peekTime);
    });
  });

  group('an 8-inch tablet turned while playing', () {
    const phone = Size(593, 900);
    const side = Size(900, 593);

    testWidgets('the card goes from the bar to the panel beside the content '
        'and back; with the panel folded, to the floating card', (
      tester,
    ) async {
      await pump(tester, at: phone, playing: true);
      expect(find.byKey(VhFloatingBar.cardKey), findsOneWidget);
      await turn(tester, side);
      expect(find.byKey(VhFloatingBar.cardKey), findsNothing);
      expect(find.byType(VhNowPlayingPanel), findsOneWidget);
      expect(railCard(), findsNothing);
      await tester.tap(find.byTooltip('Fold the player panel'));
      await tester.pumpAndSettle();
      expect(railCard(), findsOneWidget);
      await turn(tester, phone);
      await turn(tester, side);
      expect(railCard(), findsOneWidget, reason: 'the panel stays folded');
      await turn(tester, phone);
      expect(railCard(), findsNothing);
      expect(
        tester.getSize(find.byKey(VhFloatingBar.cardKey)).height,
        VhDock.card,
      );
      expect(handler.mediaItem.value?.title, 'Evening tunes');
    });

    testWidgets('folded in Settings, it stays folded', (tester) async {
      await pump(tester, at: phone, playing: true);
      branch.value = ShellBranch.settings;
      await tester.pumpAndSettle();
      expect(find.byKey(VhFloatingBar.roundKey), findsOneWidget);
      await turn(tester, side);
      expect(find.byKey(VhRailPlayer.roundKey), findsOneWidget);
      expect(railCard(), findsNothing);
      await turn(tester, phone);
      expect(find.byKey(VhFloatingBar.roundKey), findsOneWidget);
    });

    testWidgets('peeking out, it is still peeking, and folds in its time', (
      tester,
    ) async {
      await pump(tester, at: phone, playing: true);
      branch.value = ShellBranch.settings;
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(VhFloatingBar.roundKey));
      await tester.pumpAndSettle();
      await turn(tester, side);
      expect(railCard(), findsOneWidget, reason: 'peeking after the turn');
      expect(find.byKey(VhRailPlayer.roundKey), findsNothing);
      await turn(tester, phone);
      expect(
        tester.getSize(find.byKey(VhFloatingBar.cardKey)).height,
        VhDock.card,
        reason: 'and after turning back',
      );
      await tester.pump(VhDock.peekTime);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(VhFloatingBar.cardKey)).height,
        VhDock.bar,
      );
    });

    testWidgets('open, it stays open: the sheet becomes the page at once, '
        'and the page the sheet', (tester) async {
      await pump(tester, at: phone, playing: true);
      await tester.tap(
        find.byKey(VhFloatingCard.coverKey),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(playerSheet.isOpen, isTrue);

      size(tester, side);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(router.canPop(), isTrue, reason: 'the page');
      expect(find.byType(VhAudioScreen), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(VhAudioScreen)).dy,
        0,
        reason: 'there at once, not rising',
      );
      expect(playerSheet.isOpen, isFalse);
      await tester.pumpAndSettle();

      size(tester, phone);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(playerSheet.progress.value, 1, reason: 'open at once');
      await tester.pumpAndSettle();
      expect(router.canPop(), isFalse, reason: 'no page on a phone');
      expect(playerSheet.isOpen, isTrue);
    });
  });

  for (final lang in ['ar', 'en']) {
    for (final brightness in Brightness.values) {
      testWidgets('fits every tablet, $lang ${brightness.name}: idle, playing, '
          'folded in Settings, a copied link', (tester) async {
        size(tester, upright);
        addTearDown(tester.view.reset);
        await setUpShell(tester);
        final tablets = [
          for (final d in VhDevice.all)
            if (d.size.width >= VhBreakpoint.medium &&
                d.size.shortestSide >= VhBreakpoint.tabletSide)
              d,
        ];
        Future<void> check() => expectNoOverflow(
          tester,
          () => app(lang: lang, brightness: brightness),
          devices: tablets,
        );
        await check();
        await play(tester);
        await check();
        branch.value = ShellBranch.settings;
        await check();
        branch.value = ShellBranch.library;
        c.read(clipboardUrlProvider.notifier).state = url;
        await check();
        await tester.runAsync(handler.stop);
        await tester.pumpAndSettle();
      });
    }
  }
}

/// A screen of rows that keeps its last one clear of the floating pieces,
/// as every screen of the shell does.
class _Screens extends StatelessWidget {
  const _Screens();

  static const listKey = ValueKey('screens-list');
  static const rows = 40;

  @override
  Widget build(BuildContext context) => ListView(
    key: listKey,
    padding: EdgeInsets.only(bottom: vhFabClearance(context)),
    children: [
      for (var i = 0; i < rows; i++)
        SizedBox(height: 56, child: Text('row $i')),
    ],
  );
}

class _NoSubtitles extends SubtitleCache {
  @override
  Map<String, Map<String, List<VhCaptionLine>>> build() => const {};
}
