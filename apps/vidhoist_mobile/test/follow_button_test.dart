import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:vidhoist_mobile/di.dart';
import 'package:vidhoist_mobile/features/channels/channel_art.dart';
import 'package:vidhoist_mobile/features/channels/channel_card.dart';
import 'package:vidhoist_mobile/features/channels/channels_screen.dart';
import 'package:vidhoist_mobile/features/channels/channels_state.dart';
import 'package:vidhoist_mobile/features/settings/auto_backup.dart';
import 'package:vidhoist_mobile/features/settings/settings_state.dart';
import 'package:vidhoist_mobile/features/shell/shell_add_button.dart';
import 'package:vidhoist_mobile/features/shell/shell_tabs.dart';

import 'device_matrix.dart';
import 'fake_audio_port.dart';
import 'icon_finder.dart';

const _videos = 'https://www.youtube.com/@Some/videos';

/// **Guard: "Follow a channel" inside the phone's shell.** The Channels
/// screen is under Settings, where the floating bar shows with the player
/// folded into its round cover. Its button is the add button's round shape
/// with the channel's own glyph, and it stands above the bar like the add
/// button: it stood behind the bar, because its screen's Scaffold placed it
/// over the system's inset only. It rides up while the player card peeks
/// out, and the list's last card scrolls clear of it. A tablet has the same
/// round button, beside the place of its floating card as its add button
/// is.
void main() {
  late FakeBackend backend;
  late LocalDownloadEngine engine;
  late VhAudioHandler handler;

  setUp(() {
    backend = FakeBackend(hold: true)
      ..listings[_videos] = {
        '_type': 'playlist',
        'channel': 'Some Channel',
        'channel_id': 'UC_some',
        'entries': const [],
      };
    engine = LocalDownloadEngine(
      backend: backend,
      folderFor: (_) => Directory.systemTemp.path,
    );
    handler = fakeAudioHandler(FakeAudioPort());
  });
  tearDown(() => engine.dispose());

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        secretStoreProvider.overrideWithValue(MemorySecretStore()),
        prefsMutexProvider.overrideWithValue(PrefsMutex()),
        initialSettingsProvider.overrideWithValue(const PhoneSettings()),
        loggerProvider.overrideWithValue(
          VhLogger(filePath: '${Directory.systemTemp.path}/vh_follow.log'),
        ),
        downloadBackendProvider.overrideWithValue(backend),
        downloadEngineProvider.overrideWithValue(engine),
        autoBackupProvider.overrideWithValue(_Backups()),
        channelArtProvider.overrideWithValue(_Art()),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<ProviderContainer> following(WidgetTester tester) async {
    final c = container();
    await tester.runAsync(
      () => c
          .read(channelsControllerProvider)
          .follow(
            'https://www.youtube.com/@Some',
            quality: Quality.best,
            checkIntervalMinutes: 60,
          ),
    );
    return c;
  }

  Future<void> play(WidgetTester tester) => tester.runAsync(
    () => handler.playItems([
      PlaylistItem(
        canonicalUrl: 'https://vimeo.com/90001',
        title: 'رحلة إلى جبال السروات',
        uploader: 'رحّالة',
        localPath: '/x/1.m4a',
        isAudio: true,
        duration: const Duration(minutes: 4),
      ),
    ]),
  );

  /// The shell as it stands on Settings › Channels: the bar with the
  /// player folded, and the add button hidden.
  Widget shell(
    ProviderContainer c, {
    String lang = 'en',
    Brightness brightness = Brightness.light,
  }) => UncontrolledProviderScope(
    container: c,
    child: MaterialApp(
      locale: Locale(lang),
      localizationsDelegates: VhLocalizations.localizationsDelegates,
      supportedLocales: VhLocalizations.supportedLocales,
      theme: vhTheme(VhVariant.phone, brightness, language: lang),
      home: Builder(
        builder: (context) {
          final tabs = shellTabs(paired: false);
          final items = shellNavItems(context.vhl, tabs);
          final chosen = tabs.indexOf(ShellBranch.settings);
          return VhAdaptiveScaffold(
            items: items,
            selectedIndex: chosen,
            onSelected: (_) {},
            floatingActionButtonAnimator:
                FloatingActionButtonAnimator.noAnimation,
            floatingActionButton: const VhHiddenUnderRoutes(
              visible: false,
              child: ShellAddButton(bubbleAllowed: false),
            ),
            dock: VhPlayerDock(
              handler: handler,
              items: items,
              selectedIndex: chosen,
              onSelected: (_) {},
              folded: true,
              onOpen: () {},
            ),
            railDock: VhRailPlayerDock(
              handler: handler,
              folded: true,
              onOpen: () {},
            ),
            body: const ChannelsScreen(),
          );
        },
      ),
    ),
  );

  Future<void> phone(WidgetTester tester, ProviderContainer c) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(384, 823);
    // A gesture bar, as on the phone: the bar lifts off it.
    tester.view.padding = const FakeViewPadding(bottom: 24);
    tester.view.viewPadding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(shell(c));
    await tester.pumpAndSettle();
  }

  Finder follow() => find.descendant(
    of: find.byKey(ChannelsScreen.followKey),
    matching: find.byKey(VhAddButton.buttonKey),
  );
  Rect bar(WidgetTester tester) =>
      tester.getRect(find.byKey(VhFloatingBar.cardKey));

  /// The button stands the add button's gap above the bar, never on it.
  void expectAboveBar(WidgetTester tester) {
    final button = tester.getRect(follow());
    final card = bar(tester);
    expect(button.overlaps(card), isFalse);
    expect(button.bottom, moreOrLessEquals(card.top - VhDock.addGap));
    // The end corner, over the bar's end, as the add button stands.
    expect(button.right, moreOrLessEquals(384 - kFloatingActionButtonMargin));
  }

  /// Scrolled to its end, the list stops its own padding above the
  /// screen's edge: the last card ends there, clear of the button.
  void expectListClear(WidgetTester tester) {
    final list = tester.widget<ListView>(find.byType(ListView));
    final end =
        tester.getRect(find.byType(ListView)).bottom -
        list.padding!.resolve(TextDirection.ltr).bottom;
    expect(end, lessThanOrEqualTo(tester.getRect(follow()).top));
    expect(end, lessThan(bar(tester).top));
  }

  testWidgets('**the guard**: a round button with the follow glyph, above '
      'the bar, the list clear of it', (tester) async {
    final c = await following(tester);
    await phone(tester, c);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(tester.getSize(follow()), const Size.square(VhDock.add));
    final box = tester.widget<AnimatedContainer>(follow()).decoration!;
    expect((box as BoxDecoration).shape, BoxShape.circle);
    expect(
      find.descendant(
        of: find.byKey(ChannelsScreen.followKey),
        matching: byVhIcon(VhIcons.subscriptionsAdd),
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Follow a channel'), findsOneWidget);
    expect(find.bySemanticsLabel('Follow a channel'), findsOneWidget);
    expectAboveBar(tester);
    expectListClear(tester);
    expect(find.byType(ChannelCard), findsOneWidget);
  });

  testWidgets('**the guard**: while playing it stays above the folded bar, '
      'rides up over the card peeking out, and down again', (tester) async {
    final c = await following(tester);
    await play(tester);
    await phone(tester, c);
    expect(bar(tester).height, VhDock.bar);
    expectAboveBar(tester);
    expectListClear(tester);

    await tester.tap(find.byKey(VhFloatingBar.roundKey));
    await tester.pumpAndSettle();
    expect(bar(tester).height, VhDock.card);
    expectAboveBar(tester);
    expectListClear(tester);

    await tester.pump(VhDock.peekTime);
    await tester.pumpAndSettle();
    expect(bar(tester).height, VhDock.bar);
    expectAboveBar(tester);
    await tester.runAsync(handler.stop);
  });

  testWidgets('a tap opens the follow sheet', (tester) async {
    final c = await following(tester);
    await phone(tester, c);
    await tester.tap(follow());
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsWidgets);
  });

  testWidgets('a tablet has the same round button, at the content corner '
      'beside the place of the card, as its add button', (tester) async {
    final c = await following(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1280);
    tester.view.padding = const FakeViewPadding(bottom: 24);
    tester.view.viewPadding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(shell(c));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsNothing);
    final rect = tester.getRect(follow());
    expect(rect.size, const Size.square(VhDock.add));
    // The band the card takes: 8 above the system's strip, 64 high.
    expect(rect.center.dy, 1280 - 24 - VhDock.lift - VhDock.bar / 2);
    expect(rect.right, moreOrLessEquals(800 - VhDock.side));
  });

  for (final lang in ['ar', 'en']) {
    for (final brightness in Brightness.values) {
      testWidgets('fits every device in the shell, $lang ${brightness.name}, '
          'idle and playing', (tester) async {
        final c = await following(tester);
        await expectNoOverflow(
          tester,
          () => shell(c, lang: lang, brightness: brightness),
        );
        await play(tester);
        await expectNoOverflow(
          tester,
          () => shell(c, lang: lang, brightness: brightness),
        );
        await tester.runAsync(handler.stop);
      });
    }
  }
}

/// Keeps no picture and fetches none.
class _Art extends ChannelArt {
  _Art() : super(root: () async => Directory.systemTemp.path);

  @override
  Future<File?> file(String id, ChannelArtKind kind, String? url) async => null;

  @override
  Future<void> forget(String id) async {}
}

/// Writes no backup.
class _Backups implements AutoBackup {
  @override
  Future<void> requestBackup() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
