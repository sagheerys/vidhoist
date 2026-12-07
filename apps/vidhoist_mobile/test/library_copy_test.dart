import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vidhoist_mobile/di.dart';
import 'package:vidhoist_mobile/features/downloads_library/library_providers.dart';
import 'package:vidhoist_mobile/features/downloads_library/local_item.dart';
import 'package:vidhoist_mobile/features/downloads_library/media_access.dart';
import 'package:vidhoist_mobile/features/home/add_flow.dart';
import 'package:vidhoist_mobile/features/home/library_copy.dart';
import 'package:vidhoist_mobile/features/home/link_preview_view.dart';
import 'package:vidhoist_mobile/features/home/quick_download.dart';
import 'package:vidhoist_mobile/features/player/playback_providers.dart';
import 'package:vidhoist_mobile/features/settings/settings_state.dart';
import 'package:vidhoist_mobile/features/storage/phone_volumes.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_ui/vh_ui.dart';

import 'device_matrix.dart';

/// **A link already downloaded is not downloaded again without a word.**
/// Before, a link shared, pasted or offered from the clipboard for a clip
/// already on the phone started a second copy silently. The add sheet now
/// says so with Play first, and a download at once hands over to it.
void main() {
  final l = lookupVhLocalizations(const Locale('en'));
  const watch = 'https://www.youtube.com/watch?v=jNQXAC9IVRw';
  const title = 'Me at the zoo';

  late Directory dir;
  late String onDisk;

  setUpAll(() {
    dir = Directory.systemTemp.createTempSync('vh_library_copy_');
    onDisk = '${dir.path}/zoo.mp4'.replaceAll(r'\', '/');
    File(onDisk).writeAsBytesSync(const [0]);
  });
  tearDownAll(() => dir.deleteSync(recursive: true));

  LocalItem clip({String url = watch, String? path}) => LocalItem(
    key: url,
    canonicalUrl: url,
    path: path ?? onDisk,
    title: title,
    sizeBytes: 1,
    modified: DateTime(2026),
    duration: const Duration(seconds: 19),
    aspectRatio: 4 / 3,
  );

  late _Engine engine;
  late ProviderContainer container;

  /// A screen with one button that runs [action], over the routes a clip
  /// opens in.
  Widget host(
    void Function(BuildContext context, WidgetRef ref) action, {
    List<LocalItem> library = const [],
    bool quick = false,
    List<Override> extra = const [],
    Locale locale = const Locale('en'),
  }) {
    engine = _Engine();
    container = ProviderContainer(
      overrides: [
        ..._overrides(engine, quick: quick),
        localMediaProvider.overrideWith((ref) async => library),
        ...extra,
      ],
    );
    addTearDown(container.dispose);
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: vhTheme(VhVariant.phone, Brightness.light),
        locale: locale,
        localizationsDelegates: VhLocalizations.localizationsDelegates,
        supportedLocales: VhLocalizations.supportedLocales,
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => Scaffold(
                // Watched as the library tab watches it, so the library
                // is scanned before any link arrives, as in the app.
                body: Consumer(
                  builder: (context, ref, _) {
                    ref.watch(localMediaProvider);
                    return TextButton(
                      onPressed: () => action(context, ref),
                      child: const Text('go'),
                    );
                  },
                ),
              ),
            ),
            for (final screen in ['/player', '/reels', '/batch'])
              GoRoute(
                path: screen,
                builder: (_, _) => Scaffold(body: Text(screen)),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> run(WidgetTester tester, Widget app) async {
    tester.view.physicalSize = const Size(411, 914);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }

  Future<void> sheet(
    WidgetTester tester,
    String url, {
    List<LocalItem> library = const [],
    List<Override> extra = const [],
  }) => run(
    tester,
    host(
      (context, ref) => openAddSheet(context, ref, initialUrl: url),
      library: library,
      extra: extra,
    ),
  );

  void expectKnown() {
    expect(find.text(l.desktopLinkInLibrary), findsOneWidget);
    expect(find.text(title), findsOneWidget);
    expect(find.text(l.play), findsOneWidget);
    expect(find.text(l.downloadAgain), findsOneWidget);
    expect(find.text(l.startDownload), findsNothing);
  }

  void expectNew() {
    expect(find.text(l.desktopLinkInLibrary), findsNothing);
    expect(find.text(l.downloadAgain), findsNothing);
    expect(find.text(l.startDownload), findsOneWidget);
  }

  group('the add sheet', () {
    // The usual differences between the link given and the one a clip is
    // filed under: the short domain with a tracking tag, a shorts link, a
    // phone's m. host with a playlist position.
    for (final link in [
      'https://youtu.be/jNQXAC9IVRw?si=AbCdEf123',
      'https://www.youtube.com/shorts/jNQXAC9IVRw?feature=share',
      'https://m.youtube.com/watch?v=jNQXAC9IVRw&pp=ygU&t=3s',
    ]) {
      testWidgets('**the guard**: $link is the clip already here, said in the '
          'sheet with Play first', (tester) async {
        await sheet(tester, link, library: [clip()]);
        expectKnown();
      });
    }

    testWidgets('**the guard**: a short link is said to be here once it is '
        'followed to a clip in the library', (tester) async {
      const short = 'https://vm.tiktok.com/ZMabc123/';
      const long = 'https://www.tiktok.com/@a/video/7400000000000000001';
      final hop = Completer<String?>();
      await sheet(
        tester,
        short,
        library: [clip(url: long)],
        extra: [
          shortLinkResolverProvider.overrideWithValue(
            ShortLinkResolver(
              redirectStep: (url) => url == short ? hop.future : Future.value(),
            ),
          ),
        ],
      );
      expectNew();
      hop.complete(long);
      await tester.pumpAndSettle();
      expectKnown();
    });

    testWidgets('a short link typed into the field is looked up where it '
        'leads, and left as typed', (tester) async {
      const short = 'https://vt.tiktok.com/ZSabc123/';
      const long = 'https://www.tiktok.com/@a/video/7400000000000000002';
      await sheet(
        tester,
        '',
        library: [clip(url: long)],
        extra: [
          shortLinkResolverProvider.overrideWithValue(
            ShortLinkResolver(
              redirectStep: (url) async => url == short ? long : null,
            ),
          ),
        ],
      );
      await tester.enterText(find.byType(TextField).first, short);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expectKnown();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        short,
      );
    });

    testWidgets('**the guard**: Play opens the clip in the player, as a tap '
        'in the library does, and downloads nothing', (tester) async {
      await sheet(tester, 'https://youtu.be/jNQXAC9IVRw', library: [clip()]);
      await tester.tap(find.text(l.play));
      await tester.pumpAndSettle();
      expect(find.text('/player'), findsOneWidget);
      final request = container.read(playbackRequestProvider)!;
      expect(request.items.single.localPath, onDisk);
      expect(request.startIndex, 0);
      expect(engine.urls, isEmpty);
    });

    testWidgets('a short portrait clip plays in reels', (tester) async {
      final short = LocalItem(
        key: watch,
        canonicalUrl: watch,
        path: onDisk,
        title: title,
        sizeBytes: 1,
        modified: DateTime(2026),
        duration: const Duration(seconds: 30),
        aspectRatio: 9 / 16,
      );
      await sheet(tester, watch, library: [short]);
      await tester.tap(find.text(l.play));
      await tester.pumpAndSettle();
      expect(find.text('/reels'), findsOneWidget);
    });

    testWidgets('**the guard**: Download again downloads, with the quality '
        'chosen, as Start did', (tester) async {
      await sheet(tester, watch, library: [clip()]);
      await tester.tap(find.text('Up to 720p'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.downloadAgain));
      await tester.pumpAndSettle();
      expect(engine.urls, [watch]);
      expect(engine.qualities, [Quality.q720]);
      expect(find.text(l.downloadStarted), findsOneWidget);
    });

    testWidgets('**the guard**: a clip whose file is gone does not count', (
      tester,
    ) async {
      await sheet(tester, watch, library: [clip(path: '${dir.path}/gone.mp4')]);
      expectNew();
    });

    testWidgets('a stretch of the clip is not the clip', (tester) async {
      await sheet(tester, watch, library: [clip(url: '$watch#t=10,20')]);
      expectNew();
    });

    testWidgets('a new link: the sheet as before', (tester) async {
      await sheet(
        tester,
        'https://www.youtube.com/watch?v=aqz-KE-bpKQ',
        library: [clip()],
      );
      expectNew();
      await tester.tap(find.text(l.startDownload));
      await tester.pumpAndSettle();
      expect(engine.urls, ['https://www.youtube.com/watch?v=aqz-KE-bpKQ']);
    });

    for (final locale in const [Locale('en'), Locale('ar')]) {
      testWidgets('the sheet saying so holds on every device '
          '(${locale.languageCode})', (tester) async {
        await expectNoOverflow(
          tester,
          () => _Opened(
            overrides: [
              ..._overrides(null),
              localMediaProvider.overrideWith((ref) async => [clip()]),
            ],
            locale: locale,
            url: watch,
          ),
        );
        final ln = lookupVhLocalizations(locale);
        expect(find.text(ln.desktopLinkInLibrary), findsOneWidget);
        expect(find.text(ln.downloadAgain), findsOneWidget);
      });
    }
  });

  group('a download at once', () {
    testWidgets('**the guard**: shared with quick download on, a clip '
        'already here opens the sheet saying so; nothing downloads', (
      tester,
    ) async {
      bool? started;
      await run(
        tester,
        host(
          (context, ref) => started = downloadOrAsk(
            context,
            ref,
            'https://youtu.be/jNQXAC9IVRw?si=x',
          ),
          library: [clip()],
          quick: true,
        ),
      );
      expect(started, isFalse);
      expect(engine.urls, isEmpty);
      expectKnown();
    });

    testWidgets('a new link still downloads at once, as before', (
      tester,
    ) async {
      bool? started;
      await run(
        tester,
        host(
          (context, ref) => started = downloadOrAsk(
            context,
            ref,
            'https://www.youtube.com/watch?v=aqz-KE-bpKQ',
          ),
          library: [clip()],
          quick: true,
        ),
      );
      expect(started, isTrue);
      expect(engine.urls, ['https://www.youtube.com/watch?v=aqz-KE-bpKQ']);
      expect(find.text(l.addUrl), findsNothing);
    });
  });

  // The library is a scan of the folder: an index entry whose file was
  // deleted outside the app never becomes a library item, so it is never
  // "already here".
  test('**the guard**: a clip still in the index whose file is gone is '
      'not already here', () async {
    final store = MemoryKeyValueStore();
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        prefsMutexProvider.overrideWithValue(PrefsMutex()),
        libraryDirsProvider.overrideWithValue([dir.path]),
        mediaAccessGateProvider.overrideWithValue(
          MediaAccessGate(
            probe: () async => true,
            isGranted: (_) async => true,
            ask: (_) async => true,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    const gone = 'https://www.youtube.com/watch?v=aqz-KE-bpKQ';
    final index = container.read(offlineIndexProvider);
    await index.put(watch, onDisk);
    await index.put(gone, '${dir.path}/deleted.mp4'.replaceAll(r'\', '/'));
    final library = await container.read(localMediaProvider.future);
    expect(libraryCopyOf(library, 'https://youtu.be/jNQXAC9IVRw'), isNotNull);
    expect(libraryCopyOf(library, gone), isNull);
  });
}

List<Override> _overrides(LocalDownloadEngine? engine, {bool quick = false}) =>
    [
      keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
      secretStoreProvider.overrideWithValue(MemorySecretStore()),
      prefsMutexProvider.overrideWithValue(PrefsMutex()),
      initialSettingsProvider.overrideWithValue(
        PhoneSettings(quickDownload: quick),
      ),
      loggerProvider.overrideWithValue(
        VhLogger(filePath: '${Directory.systemTemp.path}/vh_library_copy.log'),
      ),
      downloadEngineProvider.overrideWithValue(engine),
      linkPreviewResolverProvider.overrideWithValue(
        ClipPreviewResolver(httpGet: (_) async => '{}'),
      ),
    ];

/// The sheet opened on [url], once per size by the device matrix.
class _Opened extends StatelessWidget {
  const _Opened({
    required this.overrides,
    required this.locale,
    required this.url,
  });

  final List<Override> overrides;
  final Locale locale;
  final String url;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(
      theme: vhTheme(VhVariant.phone, Brightness.light),
      locale: locale,
      localizationsDelegates: VhLocalizations.localizationsDelegates,
      supportedLocales: VhLocalizations.supportedLocales,
      routerConfig: GoRouter(
        routes: [GoRoute(path: '/', builder: (_, _) => _OpensSheet(url))],
      ),
    ),
  );
}

class _OpensSheet extends ConsumerStatefulWidget {
  const _OpensSheet(this.url);

  final String url;

  @override
  ConsumerState<_OpensSheet> createState() => _OpensSheetState();
}

class _OpensSheetState extends ConsumerState<_OpensSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => openAddSheet(context, ref, initialUrl: widget.url),
    );
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

class _Engine implements LocalDownloadEngine {
  final urls = <String>[];
  final qualities = <Quality>[];

  @override
  Future<Duration?> lengthOf(String url) async => null;

  @override
  DownloadTask submit(
    String url,
    Quality quality, {
    bool isBatchMember = false,
    String? folder,
    ClipRange? clip,
  }) {
    urls.add(url);
    qualities.add(quality);
    return DownloadTask(inputUrl: url, quality: quality, folder: folder);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
