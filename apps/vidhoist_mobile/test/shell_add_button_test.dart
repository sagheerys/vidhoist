import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:vidhoist_mobile/di.dart';
import 'package:vidhoist_mobile/features/home/link_preview_view.dart';
import 'package:vidhoist_mobile/features/home/reception.dart';
import 'package:vidhoist_mobile/features/settings/settings_state.dart';
import 'package:vidhoist_mobile/features/shell/shell_add_button.dart';

/// **Guard: a copied link on the phone.** No bar across the screen: the
/// round button turns into the paste glyph and a bubble with the link rises
/// from it and fades by itself. A press downloads at once with quick
/// download on, with the snack bar's way to another quality; otherwise it
/// opens the sheet on the link. Closing the sheet settles that link for
/// the session, so the button turns back into "+".
void main() {
  const link = 'https://www.youtube.com/watch?v=jNQXAC9IVRw';
  late _Engine engine;
  late ProviderContainer container;
  final l10n = lookupVhLocalizations(const Locale('en'));

  Future<void> pump(WidgetTester tester, {bool quick = false}) async {
    tester.view.physicalSize = const Size(411, 914);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    engine = _Engine();
    container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        secretStoreProvider.overrideWithValue(MemorySecretStore()),
        prefsMutexProvider.overrideWithValue(PrefsMutex()),
        initialSettingsProvider.overrideWithValue(
          PhoneSettings(quickDownload: quick),
        ),
        loggerProvider.overrideWithValue(
          VhLogger(filePath: '${Directory.systemTemp.path}/vh_add_button.log'),
        ),
        downloadEngineProvider.overrideWithValue(engine),
        linkPreviewResolverProvider.overrideWithValue(
          ClipPreviewResolver(httpGet: (_) async => '{}'),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: vhTheme(VhVariant.phone, Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: VhLocalizations.localizationsDelegates,
          supportedLocales: VhLocalizations.supportedLocales,
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => const Scaffold(
                  body: SizedBox.expand(),
                  floatingActionButton: ShellAddButton(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> copy(WidgetTester tester, String url) async {
    container.read(clipboardUrlProvider.notifier).state = url;
    await tester.pump();
    await tester.pump(VhMotion.reveal);
  }

  Finder paste() => find.bySemanticsLabel(l10n.clipboardLinkReady);
  Finder plus() => find.bySemanticsLabel(l10n.addLinkFab);
  Finder bubble() => find.byKey(VhAddButton.bubbleKey);
  Finder sheet() => find.text(l10n.startDownload);

  testWidgets('nothing copied: "+" opens the empty sheet', (tester) async {
    await pump(tester);
    expect(plus(), findsOneWidget);
    await tester.tap(find.byKey(VhAddButton.buttonKey));
    await tester.pumpAndSettle();
    expect(sheet(), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      isEmpty,
    );
  });

  testWidgets('a link copied: the paste glyph, and a bubble with the link '
      'that is gone after 4 s', (tester) async {
    await pump(tester);
    await copy(tester, link);
    expect(paste(), findsOneWidget);
    expect(bubble(), findsOneWidget);
    expect(find.text(l10n.clipboardFound), findsOneWidget);
    expect(find.text('youtube.com/watch?v=jNQXAC9IVRw'), findsOneWidget);
    await tester.pump(VhDock.bubbleTime);
    await tester.pumpAndSettle();
    expect(bubble(), findsNothing);
    expect(paste(), findsOneWidget);
  });

  testWidgets('quick download off: a press opens the sheet on the link; '
      'closing it turns the button back into "+" for that link', (
    tester,
  ) async {
    await pump(tester);
    await copy(tester, link);
    await tester.tap(find.byKey(VhAddButton.buttonKey));
    await tester.pumpAndSettle();
    expect(sheet(), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      link,
    );
    expect(engine.submitted, isEmpty);

    // Closed without downloading.
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();
    expect(sheet(), findsNothing);
    expect(plus(), findsOneWidget);
    expect(container.read(dismissedClipboardUrlProvider), link);

    // The same link read again from the clipboard stays settled; another
    // one is offered.
    await copy(tester, link);
    expect(plus(), findsOneWidget);
    expect(bubble(), findsNothing);
    await copy(tester, 'https://www.youtube.com/watch?v=other0000001');
    expect(paste(), findsOneWidget);
    expect(bubble(), findsOneWidget);
    await tester.pump(VhDock.bubbleTime);
  });

  testWidgets('a tap on the bubble does what the button does', (tester) async {
    await pump(tester);
    await copy(tester, link);
    await tester.tap(find.text(l10n.clipboardFound));
    await tester.pumpAndSettle();
    expect(sheet(), findsOneWidget);
  });

  testWidgets('quick download on: a press starts it at once, with the '
      'snack bar\'s other quality, and the button turns back into "+"', (
    tester,
  ) async {
    await pump(tester, quick: true);
    await copy(tester, link);
    await tester.tap(find.byKey(VhAddButton.buttonKey));
    await tester.pump();
    expect(engine.submitted, [link]);
    expect(sheet(), findsNothing);
    expect(find.text(l10n.changeQuality), findsOneWidget);
    expect(container.read(clipboardUrlProvider), isNull);
    await tester.pump(VhMotion.reveal);
    expect(plus(), findsOneWidget);

    // "Change quality" cancels and opens the sheet on the same link.
    await tester.tap(find.text(l10n.changeQuality));
    await tester.pumpAndSettle();
    expect(engine.cancelled, hasLength(1));
    expect(sheet(), findsOneWidget);
  });
}

class _Engine implements LocalDownloadEngine {
  final submitted = <String>[];
  final cancelled = <String>[];

  @override
  DownloadTask submit(
    String url,
    Quality quality, {
    bool isBatchMember = false,
    String? folder,
    ClipRange? clip,
  }) {
    submitted.add(url);
    return DownloadTask(inputUrl: url, quality: quality, folder: folder);
  }

  @override
  void cancel(String id) => cancelled.add(id);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
