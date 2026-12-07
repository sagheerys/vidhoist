import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vidhoist_desktop/data/notices.dart';
import 'package:vidhoist_desktop/data/update_data.dart';
import 'package:vidhoist_desktop/features/settings/updates_pane.dart';
import 'package:vidhoist_desktop/shell/sidebar.dart';
import 'package:vidhoist_desktop/shell/sidebar_items.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_ui/vh_ui.dart';

import 'support/shell_harness.dart';

/// **A newer version found at start says so through Windows too**: one
/// notification per version, when the window is not there to show its own
/// notice, and a click on it opens the Updates section.
String _latest(String version) => jsonEncode({
  'tag_name': 'v$version',
  'body': '## Fixed\n- Faster start.',
  'assets': [
    {
      'name': installerNameFor(version),
      'browser_download_url':
          'https://github.com/x/y/releases/download/v1/setup.exe',
      'size': 28000000,
    },
  ],
});

/// Windows' notifications, recording what they were asked to show.
class _Notices implements NoticePort {
  final shown = <DesktopNotice>[];

  @override
  Future<void> show(DesktopNotice notice) async => shown.add(notice);
}

void main() {
  late _Notices notices;
  late bool inFront;
  late int broughtBack;

  setUp(() {
    notices = _Notices();
    inFront = false;
    broughtBack = 0;
  });

  /// The app as it starts, with 0.1.0 running and [latest] published.
  /// [atStart] is the real app's start, which looks for a newer version.
  ShellHarness harness({
    String latest = '0.2.0',
    bool atStart = false,
    List<Override> overrides = const [],
  }) => ShellHarness(
    library: const [],
    overrides: [
      installedVersionProvider.overrideWith((ref) async => '0.1.0'),
      offerWhatsNewProvider.overrideWithValue(atStart),
      noticePortProvider.overrideWithValue(notices),
      windowInFrontProvider.overrideWithValue(() async => inFront),
      bringWindowBackProvider.overrideWithValue(() async => broughtBack++),
      updateCheckerProvider.overrideWithValue(
        UpdateChecker(
          assetMarker: 'vidhoist',
          assetExtension: '.exe',
          fetch: (_) async => _latest(latest),
        ),
      ),
      ...overrides,
    ],
  );

  Future<void> start(WidgetTester tester, ShellHarness h) async {
    ShellHarness.useWindow(tester, const Size(1440, 900));
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
  }

  /// Lets the start-up check, which reads the store, finish between frames.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  /// The notice inside the window stays ten seconds; left to run out, so
  /// no timer of it outlives the test.
  Future<void> letNoticeGo(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
  }

  SidebarItem settings(WidgetTester tester) => tester.widget<SidebarItem>(
    find.byWidgetPredicate(
      (w) => w is SidebarItem && w.icon == VhIcons.settings,
    ),
  );

  testWidgets('**the guard**: found at start with the window away, it is '
      'said once, and a click opens the Updates section', (tester) async {
    final h = harness(atStart: true);
    await start(tester, h);
    await settle(tester);
    expect(notices.shown, hasLength(1));
    expect(notices.shown.single.title, 'Version 0.2.0 is available');
    expect(notices.shown.single.body, 'Open VidHoist to install it.');
    expect(await h.store.getString(UpdatePrefs.notifiedVersionKey), '0.2.0');
    expect(settings(tester).dot, 'Version 0.2.0 is available');
    expect(find.byType(UpdatesPane), findsNothing);

    notices.shown.single.onClick!();
    await settle(tester);
    expect(broughtBack, 1);
    expect(find.byType(UpdatesPane), findsOneWidget);
    await letNoticeGo(tester);
  });

  testWidgets('**the guard**: the next start finds the same version and '
      'says nothing more; a newer one is said again', (tester) async {
    final again = harness(atStart: true);
    await again.store.setString(UpdatePrefs.notifiedVersionKey, '0.2.0');
    await start(tester, again);
    await settle(tester);
    expect(notices.shown, isEmpty);
    expect(settings(tester).dot, 'Version 0.2.0 is available');
    await letNoticeGo(tester);

    final newer = harness(atStart: true, latest: '0.3.0');
    await newer.store.setString(UpdatePrefs.notifiedVersionKey, '0.2.0');
    await tester.pumpWidget(KeyedSubtree(key: UniqueKey(), child: newer.app()));
    await tester.pumpAndSettle();
    await settle(tester);
    expect(notices.shown.single.title, 'Version 0.3.0 is available');
    expect(
      await newer.store.getString(UpdatePrefs.notifiedVersionKey),
      '0.3.0',
    );
    await letNoticeGo(tester);
  });

  testWidgets('**the guard**: with the window in front its own notice says '
      'it, and Windows is not asked to', (tester) async {
    inFront = true;
    final h = harness(atStart: true);
    await start(tester, h);
    await settle(tester);
    expect(notices.shown, isEmpty);
    // Not counted as told: a start into the tray still gets it.
    expect(await h.store.getString(UpdatePrefs.notifiedVersionKey), isNull);
    expect(find.text('Version 0.2.0 is available'), findsOneWidget);
    expect(settings(tester).dot, 'Version 0.2.0 is available');
    await letNoticeGo(tester);
  });

  testWidgets("the notification speaks the app's language", (tester) async {
    ShellHarness.useArabic(tester);
    final h = harness(atStart: true);
    await start(tester, h);
    await settle(tester);
    final ar = lookupVhLocalizations(const Locale('ar'));
    expect(notices.shown.single.title, ar.updateVersionAvailable('0.2.0'));
    expect(notices.shown.single.body, ar.updateNoticeBody);
    await letNoticeGo(tester);
  });

  testWidgets('nothing newer at start: nothing is said and nothing kept', (
    tester,
  ) async {
    final h = harness(atStart: true, latest: '0.1.0');
    await start(tester, h);
    await settle(tester);
    expect(notices.shown, isEmpty);
    expect(await h.store.getString(UpdatePrefs.notifiedVersionKey), isNull);
  });

  testWidgets('a check asked for from the Updates section asks nothing of '
      'Windows', (tester) async {
    final h = harness();
    await start(tester, h);
    GoRouter.of(tester.element(find.byType(DesktopSidebar)))
        .go('/settings/updates');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check now'));
    await settle(tester);
    expect(settings(tester).dot, isNotNull);
    expect(notices.shown, isEmpty);
  });
}
