import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:vidhoist_mobile/di.dart';
import 'package:vidhoist_mobile/features/audio/audio_route.dart';
import 'package:vidhoist_mobile/features/channels/channels_state.dart';
import 'package:vidhoist_mobile/features/downloads_library/library_providers.dart';
import 'package:vidhoist_mobile/features/downloads_library/media_access.dart';
import 'package:vidhoist_mobile/features/home/download_watcher.dart';
import 'package:vidhoist_mobile/features/home/notifications.dart';
import 'package:vidhoist_mobile/features/home/reception.dart';
import 'package:vidhoist_mobile/features/settings/settings_state.dart';
import 'package:vidhoist_mobile/features/star/star_ask_prompt.dart';
import 'package:vidhoist_mobile/router.dart';

import 'fake_audio_port.dart';

/// Posts nothing: the star question is what is looked at here.
class _Notices extends DownloadNotifications {
  @override
  Future<void> init({
    void Function(String itemKey)? onOpenItem,
    void Function(String action, String taskId)? onTaskAction,
  }) async {}

  @override
  Future<void> requestPermission() async {}

  @override
  Future<void> showProgress(
    int id, {
    required String title,
    required String channelName,
    required int? percent,
    String? body,
    String? taskId,
    List<NoticeAction> buttons = const [],
  }) async {}

  @override
  Future<void> showResult(
    int id, {
    required String title,
    required String body,
    required String channelName,
    String? payload,
    bool isError = false,
  }) async {}

  @override
  Future<void> cancel(int id) async {}
}

/// **The star question on the phone, through the app's own router and
/// shell**: downloads finished by the engine are counted by the download
/// watcher, and the sheet comes up over the library that the shell really
/// shows, with the floating bar, the round add button, the clipboard
/// bubble and the player sheet all mounted around it. None of them may
/// keep it from showing, and it must never open over the player itself.
void main() {
  late VhAudioHandler handler;
  late MemoryKeyValueStore store;
  late StreamController<List<DownloadTask>> engine;
  late ProviderContainer container;
  final finished = <DownloadTask>[];

  setUp(() {
    finished.clear();
    VhRouteDepth.depth.value = 0;
    // The engine's foreground service, answered so the watcher moves on.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('vidhoist/ytdlp'),
          (_) async => true,
        );
  });
  // The sheet lives for the app's run; each test starts with it folded.
  tearDown(() => playerSheet.jumpTo(0));

  Future<void> pump(WidgetTester tester, {String locale = 'en'}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      handler = fakeAudioHandler(FakeAudioPort());
    });
    addTearDown(() => handler.dispose());
    store = MemoryKeyValueStore();
    engine = StreamController<List<DownloadTask>>.broadcast();
    addTearDown(engine.close);
    container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        secretStoreProvider.overrideWithValue(MemorySecretStore()),
        prefsMutexProvider.overrideWithValue(PrefsMutex()),
        initialSettingsProvider.overrideWithValue(
          const PhoneSettings(welcomed: true),
        ),
        loggerProvider.overrideWithValue(
          VhLogger(filePath: '${Directory.systemTemp.path}/vh_star_test.log'),
        ),
        notificationsProvider.overrideWithValue(_Notices()),
        engineTasksProvider.overrideWith((ref) => engine.stream),
        audioHandlerProvider.overrideWithValue(handler),
        // Its timers outlive the test; channels are not what is tested.
        channelTickerProvider.overrideWith((ref) {}),
        mediaAccessGateProvider.overrideWithValue(
          MediaAccessGate(
            probe: () async => true,
            isGranted: (_) async => true,
            ask: (_) async => true,
          ),
        ),
        localMediaProvider.overrideWith((ref) async => const []),
      ],
    );
    addTearDown(container.dispose);
    router.go('/');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          locale: Locale(locale),
          localizationsDelegates: VhLocalizations.localizationsDelegates,
          supportedLocales: VhLocalizations.supportedLocales,
          theme: vhTheme(VhVariant.phone, Brightness.light),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// [n] more downloads finish in the engine, as the watcher sees them.
  Future<void> finish(WidgetTester tester, int n) async {
    for (var i = 0; i < n; i++) {
      final at = finished.length;
      finished.add(
        DownloadTask(
          id: 'done-$at',
          inputUrl: 'https://youtu.be/clip$at',
          quality: Quality.best,
          phase: TaskPhase.completed,
        ),
      );
      engine.add(List.of(finished));
      await tester.pump();
    }
  }

  /// The moment the prompt leaves the library to itself, and the sheet's
  /// rise.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump(StarAskPrompt.settle);
    await tester.pumpAndSettle();
  }

  Future<void> playSomething(WidgetTester tester) async {
    await tester.runAsync(() async {
      await handler.playItems([
        const PlaylistItem(
          canonicalUrl: 'https://www.youtube.com/watch?v=MfDROnE8FG8',
          title: 'Evening tunes',
          localPath: '/media/evening.m4a',
          isAudio: true,
        ),
      ], startIndex: 0);
      await handler.pause();
    });
    await tester.pumpAndSettle();
  }

  for (final locale in const ['en', 'ar']) {
    testWidgets('**the guard** ($locale): the third download finished brings '
        'the sheet over the library, above the floating bar', (tester) async {
      final l = lookupVhLocalizations(Locale(locale));
      await pump(tester, locale: locale);
      expect(find.byType(VhPlayerDock), findsOneWidget);
      await finish(tester, 2);
      await settle(tester);
      expect(find.byType(VhStarAsk), findsNothing);
      await finish(tester, 1);
      await tester.pump();
      // The clip just arrived is seen first.
      expect(find.byType(VhStarAsk), findsNothing);
      await settle(tester);
      expect(find.text(l.starAskTitle), findsOneWidget);
      // Every answer can be reached: nothing of the shell lies over it.
      for (final answer in [
        l.starAskStar,
        l.starAskIdeas,
        l.starAskLater,
        l.starAskNever,
      ]) {
        expect(find.text(answer).hitTestable(), findsOneWidget);
      }
      final sheet = tester.getRect(find.byType(VhStarAsk));
      expect(sheet.bottom, lessThanOrEqualTo(800));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('**the guard**: "Don\'t show this again" ends it for good', (
    tester,
  ) async {
    final l = lookupVhLocalizations(const Locale('en'));
    await pump(tester);
    await finish(tester, 3);
    await settle(tester);
    await tester.tap(find.text(l.starAskNever));
    await tester.pumpAndSettle();
    expect(find.byType(VhStarAsk), findsNothing);
    await finish(tester, 25);
    await settle(tester);
    expect(find.byType(VhStarAsk), findsNothing);
    expect(await StarAsk(store).isDue(), isFalse);
  });

  testWidgets('**the guard**: the shell built again during the wait, by a '
      'clip starting to play and a link copied, does not lose it', (
    tester,
  ) async {
    final l = lookupVhLocalizations(const Locale('en'));
    await pump(tester);
    await finish(tester, 3);
    await tester.pump(StarAskPrompt.settle ~/ 2);
    await playSomething(tester);
    container.read(clipboardUrlProvider.notifier).state =
        'https://youtu.be/copied0001';
    await tester.pump();
    await settle(tester);
    expect(find.text(l.starAskTitle).hitTestable(), findsOneWidget);
  });

  testWidgets('**the guard**: never over the open player; the next download '
      'finished asks once it is folded', (tester) async {
    final l = lookupVhLocalizations(const Locale('en'));
    await pump(tester);
    await playSomething(tester);
    playerSheet.open();
    await tester.pumpAndSettle();
    expect(playerSheet.isOpen, isTrue);
    await finish(tester, 3);
    await settle(tester);
    expect(find.byType(VhStarAsk), findsNothing);
    expect(await StarAsk(store).isDue(), isTrue);
    playerSheet.close();
    await tester.pumpAndSettle();
    await finish(tester, 1);
    await settle(tester);
    expect(find.text(l.starAskTitle), findsOneWidget);
  });

  testWidgets('not on another tab of the shell', (tester) async {
    await pump(tester);
    router.go('/settings');
    await tester.pumpAndSettle();
    await finish(tester, 3);
    await settle(tester);
    expect(find.byType(VhStarAsk), findsNothing);
    expect(await StarAsk(store).isDue(), isTrue);
  });
}
