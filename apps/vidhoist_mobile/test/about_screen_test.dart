import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vidhoist_mobile/features/settings/about_screen.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'device_matrix.dart';

/// **The About screen names the licence and its sources.**
///
/// "All rights reserved" would contradict GPL-3.0, a missing disclaimer of
/// affiliation would mislead, and a build number `+1` means nothing to the
/// user.
void main() {
  setUp(
    () => PackageInfo.setMockInitialValues(
      appName: 'VidHoist',
      packageName: 'com.yasir.vidhoist',
      version: '2.0.0',
      buildNumber: '7',
      buildSignature: '',
    ),
  );

  Widget host() => MaterialApp(
    theme: vhTheme(VhVariant.phone, Brightness.light),
    locale: const Locale('ar'),
    localizationsDelegates: VhLocalizations.localizationsDelegates,
    supportedLocales: VhLocalizations.supportedLocales,
    home: const AboutScreen(),
  );

  /// **A tall test surface**: the `ListView` is lazy and About's last
  /// sections are not built at all at 600 points, so searching for them
  /// fails without anything being wrong with the screen.
  Future<void> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 2600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
  }

  testWidgets('the version, without the build number', (tester) async {
    await open(tester);
    final l10n = tester.element(find.byType(AboutScreen)).vhl;

    expect(find.text('${l10n.version} 2.0.0'), findsOneWidget);
    // **The guard**: the text used to be `2.0.0+7`, and the build number is
    // an internal Android counter.
    expect(find.textContaining('+7'), findsNothing);
  });

  testWidgets(
    'the licence, the non-affiliation notice and the warranty disclaimer are shown',
    (tester) async {
      await open(tester);
      final l10n = tester.element(find.byType(AboutScreen)).vhl;

      expect(find.text(l10n.licensedUnder), findsOneWidget);
      expect(find.text(l10n.notAffiliated), findsOneWidget);
      expect(find.text(l10n.noWarranty), findsOneWidget);
      expect(find.text(l10n.copyright), findsOneWidget);
    },
  );

  testWidgets('the project links and what it is built on are present', (
    tester,
  ) async {
    await open(tester);

    expect(
      find.text(vhLtrRun('github.com/sagheerys/vidhoist')),
      findsOneWidget,
    );
    expect(find.text(vhLtrRun('vidhoist/issues')), findsOneWidget);
    expect(
      find.textContaining(
        RegExp(
          'Me'
          'Tube',
        ),
      ),
      findsNothing,
    );
    expect(find.text('yt-dlp'), findsOneWidget);
  });

  testWidgets('**the guard**: in Arabic a link sits under its title, on '
      'the side of its title, not against the far edge', (tester) async {
    await open(tester);
    final ar = lookupVhLocalizations(const Locale('ar'));
    for (final (title, link) in [
      ('Telegram', 't.me/vidhoist'),
      (ar.aboutOpenSource, 'github.com/sagheerys/vidhoist'),
    ]) {
      final row = find.ancestor(
        of: find.text(vhLtrRun(link)),
        matching: find.byType(ListTile),
      );
      final heading = tester.getRect(
        find.descendant(of: row, matching: find.text(title)),
      );
      final under = tester.getRect(find.text(vhLtrRun(link)));
      expect(under.right, closeTo(heading.right, 1), reason: link);
    }
  });

  testWidgets('each link row has an icon that says what it is', (tester) async {
    await open(tester);
    VhIconData iconOf(String under) => tester
        .widget<VhIcon>(
          find
              .descendant(
                of: find.ancestor(
                  of: find.text(under),
                  matching: find.byType(ListTile),
                ),
                matching: find.byType(VhIcon),
              )
              .first,
        )
        .icon;
    // Code for the project, a paper plane for its channel, a bug for its
    // issues, and two bubbles for its discussions.
    expect(iconOf(vhLtrRun('github.com/sagheerys/vidhoist')), VhIcons.code);
    expect(iconOf(vhLtrRun('t.me/vidhoist')), VhIcons.send);
    expect(iconOf(vhLtrRun('vidhoist/issues')), VhIcons.bug);
    final l10n = tester.element(find.byType(AboutScreen)).vhl;
    expect(iconOf(l10n.aboutDiscussHint), VhIcons.discuss);
  });

  testWidgets("**the guard**: the page links to the project's places and "
      "nothing else, and the copyright is the project's", (tester) async {
    await open(tester);
    final l10n = tester.element(find.byType(AboutScreen)).vhl;
    expect(find.textContaining('x.com'), findsNothing);
    expect(find.text(vhLtrRun('github.com/sagheerys')), findsNothing);
    expect(find.text(l10n.aboutProject), findsOneWidget);
    expect(find.text(l10n.aboutDiscuss), findsOneWidget);
    expect(find.text('Telegram'), findsOneWidget);
    for (final locale in VhLocalizations.supportedLocales) {
      final words = lookupVhLocalizations(locale).copyright;
      expect(words, contains('VidHoist'), reason: '$locale');
      expect(words, startsWith('© 2026 '), reason: '$locale');
    }
    // Exact in the two languages the page is checked in, so no other
    // name can stand beside the project's.
    expect(
      lookupVhLocalizations(const Locale('en')).copyright,
      '© 2026 VidHoist authors',
    );
    expect(
      lookupVhLocalizations(const Locale('ar')).copyright,
      '© 2026 مطوّرو VidHoist',
    );
  });

  testWidgets("the app's own icon, not a generic symbol", (tester) async {
    await open(tester);

    final image = tester.widget<Image>(find.byType(Image).first);
    // `Image.asset` with `cacheWidth` wraps the provider in a
    // `ResizeImage`.
    final provider = image.image;
    final asset = provider is ResizeImage ? provider.imageProvider : provider;
    expect((asset as AssetImage).assetName, 'assets/icons/icon.png');
  });

  testWidgets('**device matrix**: About does not overflow', (tester) async {
    await expectNoOverflow(tester, host);
  });
}
