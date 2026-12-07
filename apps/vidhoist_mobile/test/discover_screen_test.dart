import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:vidhoist_mobile/features/settings/about_screen.dart';
import 'package:vidhoist_mobile/features/settings/discover_lines.dart';
import 'package:vidhoist_mobile/features/settings/discover_screen.dart';
import 'package:vidhoist_mobile/features/settings/settings_sections.dart';
import 'package:vidhoist_mobile/router.dart';

import 'device_matrix.dart';

/// "Discover VidHoist" on the phone: what it lists and where it leads.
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

  Widget host(
    Widget home, {
    Locale locale = const Locale('ar'),
    Brightness brightness = Brightness.light,
  }) => MaterialApp(
    theme: vhTheme(VhVariant.phone, brightness),
    locale: locale,
    localizationsDelegates: VhLocalizations.localizationsDelegates,
    supportedLocales: VhLocalizations.supportedLocales,
    home: home,
  );

  /// A small route table shaped like the app's: About, the screen, and
  /// every settings page as a label naming it.
  GoRouter routes({required String initial}) => GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Text('tab library')),
      GoRoute(path: '/playlists', builder: (_, _) => const Text('tab lists')),
      GoRoute(
        path: '/settings',
        builder: (_, _) => const Text('settings home'),
        routes: [
          GoRoute(path: 'about', builder: (_, _) => const AboutScreen()),
          GoRoute(path: 'discover', builder: (_, _) => const DiscoverScreen()),
          for (final pane in SettingsPane.values)
            if (pane != SettingsPane.about)
              GoRoute(
                path: pane.name,
                builder: (_, _) => Text('pane ${pane.name}'),
              ),
        ],
      ),
    ],
  );

  Widget app(GoRouter router) => MaterialApp.router(
    theme: vhTheme(VhVariant.phone, Brightness.light),
    locale: const Locale('en'),
    localizationsDelegates: VhLocalizations.localizationsDelegates,
    supportedLocales: VhLocalizations.supportedLocales,
    routerConfig: router,
  );

  List<DiscoverLine> linesIn(String code) => [
    for (final (_, lines) in discoverGroups(
      lookupVhLocalizations(Locale(code)),
    ))
      ...lines,
  ];

  testWidgets('**the guard**: every "Try it" leads to a page the app\'s '
      'own route table knows, and the screen itself is in that table', (
    tester,
  ) async {
    bool known(String location) =>
        !router.configuration.findMatch(Uri.parse(location)).isError;
    // The check itself: an address nobody declared is refused.
    expect(known('/settings/nowhere'), isFalse);
    expect(known(DiscoverScreen.route), isTrue);

    final lines = linesIn('en');
    expect(lines.where((line) => line.route != null), isNotEmpty);
    for (final line in lines) {
      final route = line.route;
      if (route == null) continue;
      expect(known(route), isTrue, reason: '${line.title} -> $route');
    }
  });

  test('every line says something, in every language, and no feature is '
      'listed twice', () {
    for (final locale in VhLocalizations.supportedLocales) {
      final lines = linesIn(locale.languageCode);
      for (final line in lines) {
        expect(line.title.trim(), isNotEmpty, reason: '$locale');
        expect(line.line.trim(), isNotEmpty, reason: '$locale ${line.title}');
      }
      final titles = [for (final line in lines) line.title];
      expect(titles.toSet(), hasLength(titles.length), reason: '$locale');
    }
  });

  test('**the guard**: nothing the Windows app alone does is promised '
      'here, and no line speaks of a mouse, a keyboard or a window', () {
    final en = lookupVhLocalizations(const Locale('en'));
    final windowsOnly = {
      en.desktopReadingRoom,
      en.desktopListeningRoom,
      en.desktopTheater,
      en.desktopDiscoverMini,
      en.desktopGlobalShortcut,
      en.desktopDiscoverDragOut,
      en.desktopDiscoverBrowser,
      en.desktopDiscoverChapters,
      en.desktopDiscoverExport,
      en.desktopShortcutsTitle,
      en.desktopStats,
    };
    // "Windows" itself is allowed: the line on pairing names the system
    // the other app runs on.
    final foreign = RegExp(
      r'\b(ctrl|shift|click|mouse|pointer|keyboard|shortcut|window|tray|'
      r'drag|drop|explorer|reading room|listening room|theater|pdf|'
      r'markdown|summar|translat|ask the clip|tags?)\b',
      caseSensitive: false,
    );
    for (final line in linesIn('en')) {
      expect(windowsOnly, isNot(contains(line.title)));
      for (final words in [line.title, line.line]) {
        expect(foreign.hasMatch(words), isFalse, reason: words);
      }
    }
  });

  testWidgets('**device matrix**: fits every phone and tablet at every '
      'text size, right to left by day and left to right by night', (
    tester,
  ) async {
    for (final (locale, brightness) in const [
      (Locale('ar'), Brightness.light),
      (Locale('en'), Brightness.dark),
    ]) {
      await expectNoOverflow(
        tester,
        () => host(
          const DiscoverScreen(),
          locale: locale,
          brightness: brightness,
        ),
      );
    }
  });

  testWidgets('**the guard**: About opens it, and Back returns to About', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 2600);
    addTearDown(tester.view.reset);
    final router = routes(initial: '/settings/about');
    addTearDown(router.dispose);
    await tester.pumpWidget(app(router));
    await tester.pumpAndSettle();
    final l = tester.element(find.byType(AboutScreen)).vhl;

    await tester.tap(find.text(l.desktopDiscover));
    await tester.pumpAndSettle();
    expect(find.byType(DiscoverScreen), findsOneWidget);
    expect(find.text(l.mobileDiscoverShare), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(DiscoverScreen), findsNothing);
    expect(find.byType(AboutScreen), findsOneWidget);
  });

  testWidgets('**the guard**: only a feature with a place of its own '
      'offers "Try it", which leaves the screen for that place', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 6000);
    addTearDown(tester.view.reset);
    final router = routes(initial: DiscoverScreen.route);
    addTearDown(router.dispose);
    await tester.pumpWidget(app(router));
    await tester.pumpAndSettle();
    final l = tester.element(find.byType(DiscoverScreen)).vhl;

    final lines = linesIn('en');
    final leading = [
      for (final line in lines)
        if (line.route != null) line,
    ];
    final tries = find.text(l.desktopDiscoverTry);
    expect(tries, findsNWidgets(leading.length));

    // The first of them: quick download, in the downloads settings.
    expect(leading.first.route, SettingsPane.downloads.route);
    await tester.tap(tries.first);
    await tester.pumpAndSettle();
    expect(find.byType(DiscoverScreen), findsNothing);
    expect(find.text('pane downloads'), findsOneWidget);
  });
}
