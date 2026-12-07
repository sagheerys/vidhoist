import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_ui/shots.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:vidhoist_mobile/features/shell/shell_tabs.dart';

/// **Guard: the chosen tab's name fits its capsule in every language.**
///
/// The floating bar names only the chosen tab, inside a capsule that has
/// what the other tabs' touch targets leave. On a 360 point phone that is
/// least with four tabs (paired with a computer), and least of all in
/// Settings while something plays, where the round cover takes the pill's
/// start. Measured here with the app's own fonts, not the test font, for
/// all twelve languages, three and four tabs, at the app's text size and
/// at 1.3 times: no name may be cut short. The widths are printed, so a
/// new translation that is too long says by how much.
void main() {
  setUpAll(() => loadVhFonts('../../packages/vh_ui/assets/fonts'));

  final player = VhFloatingPlayer(
    row: const SizedBox(),
    progress: const SizedBox(),
    cover: const SizedBox(),
    ring: const SizedBox(),
    onOpen: () {},
    onStop: () {},
    label: '',
    peekHint: 'peek',
    stopHint: 'stop',
  );

  for (final locale in VhLocalizations.supportedLocales) {
    final lang = locale.languageCode;
    testWidgets('$lang: the chosen name fits on a 360 phone', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      tester.view.padding = const FakeViewPadding(bottom: 24);
      addTearDown(tester.view.reset);
      final report = <String>[];
      for (final paired in [false, true]) {
        final tabs = shellTabs(paired: paired);
        for (final scale in [1.0, 1.3]) {
          for (final branch in tabs) {
            // Settings with something playing is the narrowest state: the
            // folded player takes the pill's start.
            for (final folded in [
              false,
              if (branch == ShellBranch.settings) true,
            ]) {
              await tester.pumpWidget(
                MaterialApp(
                  locale: locale,
                  localizationsDelegates:
                      VhLocalizations.localizationsDelegates,
                  supportedLocales: VhLocalizations.supportedLocales,
                  theme: vhTheme(
                    VhVariant.phone,
                    Brightness.light,
                    language: lang,
                  ),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: Builder(
                    builder: (context) => Scaffold(
                      extendBody: true,
                      body: const SizedBox.expand(),
                      bottomNavigationBar: VhFloatingBar(
                        items: shellNavItems(context.vhl, tabs),
                        selectedIndex: tabs.indexOf(branch),
                        onSelected: (_) {},
                        player: folded ? player : null,
                        folded: folded,
                      ),
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();
              final label = tester.renderObject<RenderParagraph>(
                find.byKey(VhFloatingTabs.labelKey),
              );
              final name = label.text.toPlainText();
              final state =
                  '${tabs.length} tabs, ×$scale${folded ? ', folded' : ''}';
              report.add(
                '$state: "$name" ${label.size.width.toStringAsFixed(1)}',
              );
              expect(
                label.didExceedMaxLines,
                isFalse,
                reason: '$lang, $state: "$name" is cut short',
              );
              for (final tab in find.byType(GestureDetector).evaluate()) {
                final box = tab.renderObject! as RenderBox;
                if (box.size.height == VhDock.bar) {
                  expect(box.size.width, greaterThanOrEqualTo(VhDock.tabMin));
                }
              }
            }
          }
        }
      }
      debugPrint('$lang\n  ${report.join('\n  ')}');
    });
  }
}
