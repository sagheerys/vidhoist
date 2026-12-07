import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:vidhoist_mobile/features/home/reception.dart';
import 'package:vidhoist_mobile/features/shell/shell_add_button.dart';
import 'package:vidhoist_mobile/features/shell/shell_tabs.dart';

import 'device_matrix.dart';
import 'fake_audio_port.dart';

/// **Device matrix: the shell's floating bar in each of its states**, in
/// Arabic and English, by day and by night, on every size and text scale:
/// nothing playing, the player card, the player folded in Settings, and a
/// copied link with its bubble over the round button. The tablet sizes get
/// the rail, which must not break either.
void main() {
  late VhAudioHandler handler;

  setUp(() async {
    handler = fakeAudioHandler(FakeAudioPort());
  });

  Future<void> play(WidgetTester tester) => tester.runAsync(
    () => handler.playItems([
      for (var i = 0; i < 2; i++)
        PlaylistItem(
          canonicalUrl: 'https://vimeo.com/9000$i',
          title: 'رحلة إلى جبال السروات في موسم الضباب $i',
          uploader: 'رحّالة',
          localPath: '/x/$i.m4a',
          isAudio: true,
          duration: const Duration(minutes: 4),
        ),
    ]),
  );

  Widget shell(
    ProviderContainer c,
    Locale locale,
    Brightness brightness, {
    required int branch,
    required bool paired,
    Key? dock,
    VoidCallback? hint,
  }) => UncontrolledProviderScope(
    container: c,
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: VhLocalizations.localizationsDelegates,
      supportedLocales: VhLocalizations.supportedLocales,
      theme: vhTheme(
        VhVariant.phone,
        brightness,
        language: locale.languageCode,
      ),
      home: Builder(
        builder: (context) {
          final tabs = shellTabs(paired: paired);
          final items = shellNavItems(
            context.vhl,
            tabs,
            pcRunning: 3,
            updatePending: '9.9.9',
          );
          final settings = branch == ShellBranch.settings;
          return VhAdaptiveScaffold(
            items: items,
            selectedIndex: tabs.indexOf(branch),
            onSelected: (_) {},
            floatingActionButtonAnimator:
                FloatingActionButtonAnimator.noAnimation,
            floatingActionButton: VhHiddenUnderRoutes(
              visible: !settings,
              child: ShellAddButton(bubbleAllowed: !settings),
            ),
            dock: VhPlayerDock(
              key: dock,
              handler: handler,
              stopHint: hint == null
                  ? null
                  : VhStopHint(
                      text: context.vhl.dockStopHint,
                      spoken: context.vhl.dockStopHintSpoken,
                      onShown: hint,
                    ),
              items: items,
              selectedIndex: tabs.indexOf(branch),
              onSelected: (_) {},
              folded: settings,
              onOpen: () {},
            ),
            body: ListView(
              padding: EdgeInsets.only(bottom: vhFabClearance(context)),
              children: [
                for (var i = 0; i < 20; i++) ListTile(title: Text('$i')),
              ],
            ),
          );
        },
      ),
    ),
  );

  for (final lang in ['ar', 'en']) {
    for (final brightness in Brightness.values) {
      final tag = '$lang ${brightness.name}';

      testWidgets('$tag: nothing playing, three and four tabs', (tester) async {
        final c = ProviderContainer();
        addTearDown(c.dispose);
        for (final paired in [false, true]) {
          await expectNoOverflow(
            tester,
            () => shell(
              c,
              Locale(lang),
              brightness,
              branch: ShellBranch.library,
              paired: paired,
            ),
          );
        }
      });

      testWidgets('$tag: the player card, and the player folded in '
          'Settings', (tester) async {
        final c = ProviderContainer();
        addTearDown(c.dispose);
        await play(tester);
        for (final branch in [ShellBranch.library, ShellBranch.settings]) {
          await expectNoOverflow(
            tester,
            () => shell(
              c,
              Locale(lang),
              brightness,
              branch: branch,
              paired: true,
            ),
          );
        }
        await tester.runAsync(handler.stop);
      });

      testWidgets('$tag: how to stop playing, over the card', (tester) async {
        final c = ProviderContainer();
        addTearDown(c.dispose);
        await play(tester);
        // A floating bar of its own for each size, so each shows the hint
        // afresh; only the sizes laid out as a phone, since this harness
        // gives the rail no player card (the tablet's card has its own
        // tests).
        var each = 0;
        var shown = 0;
        await expectNoOverflow(
          tester,
          devices: [
            for (final device in VhDevice.all)
              if (device.size.width < VhBreakpoint.medium ||
                  device.size.shortestSide < VhBreakpoint.tabletSide)
                device,
          ],
          () {
            final built = shell(
              c,
              Locale(lang),
              brightness,
              branch: ShellBranch.library,
              paired: true,
              dock: ValueKey(each++),
              hint: () => shown++,
            );
            return built;
          },
        );
        expect(shown, each, reason: 'shown over every one of them');
        await tester.pump(VhMotion.hintTime);
        await tester.runAsync(handler.stop);
      });

      testWidgets('$tag: a copied link, its bubble over the round button', (
        tester,
      ) async {
        final c = ProviderContainer();
        addTearDown(c.dispose);
        await play(tester);
        c.read(clipboardUrlProvider.notifier).state =
            'https://www.youtube.com/watch?v=jNQXAC9IVRw&list=PL0000000000';
        await expectNoOverflow(
          tester,
          () => shell(
            c,
            Locale(lang),
            brightness,
            branch: ShellBranch.library,
            paired: true,
          ),
        );
        await tester.pump(VhDock.bubbleTime);
        await tester.runAsync(handler.stop);
      });
    }
  }
}
