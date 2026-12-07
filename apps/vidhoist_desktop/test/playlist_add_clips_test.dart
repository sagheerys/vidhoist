import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vidhoist_desktop/features/lists/add_clips_dialog.dart';
import 'package:vidhoist_desktop/shell/pill.dart';
import 'package:vidhoist_desktop/shell/shell_metrics.dart';
import 'package:vidhoist_desktop/shell/sidebar.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/library.dart';
import 'package:vh_ui/vh_ui.dart';

import 'desktop_matrix.dart';
import 'support/shell_harness.dart';

const _a = 'https://youtu.be/aaaaaaaaaaa';
const _b = 'https://youtu.be/bbbbbbbbbbb';
const _c = 'https://youtu.be/ccccccccccc';
const _d = 'https://youtu.be/ddddddddddd';

LibraryItem _item(String url, String title, int day, {bool audio = false}) =>
    LibraryItem(
      canonicalUrl: url,
      title: title,
      uploader: 'Field Notes',
      isAudio: audio,
      timestamp: DateTime(2026, 11, day),
      sizeBytes: 100,
    );

final _library = [
  _item(_a, 'Amber Skies', 4),
  _item(_b, 'Blue Hour', 3, audio: true),
  _item(_c, 'Cold Harbour', 2, audio: true),
  _item(_d, 'Dune Road', 1),
];

/// Titles that fill a row in either script, for the window matrix.
const _longTitle =
    'A very long title about backing up a home server, with every step '
    'explained twice and then once more for good measure';
const _arabicTitle = 'شرح طويل جداً عن النسخ الاحتياطي لخادم البيت خطوة بخطوة';

String _saved(String name, List<String> holding) => jsonEncode([
  {
    'id': 'p1',
    'name': name,
    'pinned': false,
    'createdAt': DateTime(2026, 10, 1).toIso8601String(),
    'items': [
      for (final url in holding) {'canonicalUrl': url},
    ],
  },
]);

/// The clipboard as empty: the shell's add button reads it, and a test has
/// none.
void _emptyClipboard(WidgetTester tester) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async => null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
}

/// **The list page's "Add clips" opens the library to choose from**: what
/// the list holds is marked and cannot be ticked, the rest is added in the
/// order ticked, and the undo takes out exactly what was added.
void main() {
  Future<ShellHarness> open(WidgetTester tester, List<String> holding) async {
    ShellHarness.useWindow(tester, const Size(1440, 900));
    final h = ShellHarness(library: _library);
    await h.store.setString(
      PlaylistsStore.prefsKey,
      _saved('Evening', holding),
    );
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    GoRouter.of(tester.element(find.byType(DesktopSidebar)))
        .go('/playlists/p1');
    await tester.pumpAndSettle();
    return h;
  }

  Future<void> openPicker(WidgetTester tester) async {
    await tester.tap(find.text('Add clips'));
    await tester.pumpAndSettle();
    expect(find.byType(AddClipsDialog), findsOneWidget);
  }

  Finder inDialog(Finder f) =>
      find.descendant(of: find.byType(AddClipsDialog), matching: f);

  VhPickMark markOf(WidgetTester tester, String title) =>
      tester.widget<VhPickMark>(
        find.descendant(
          of: inDialog(find.widgetWithText(VhMediaCard, title)),
          matching: find.byType(VhPickMark),
        ),
      );

  Future<void> tick(WidgetTester tester, String title) async {
    await tester.tap(inDialog(find.text(title)));
    await tester.pumpAndSettle();
  }

  /// Long enough for the dialog to leave, short of the notice's own time:
  /// settling would run its countdown out and take it away.
  Future<void> settleUnderNotice(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<List<String>> stored(ShellHarness h) async => [
    for (final entry in (await PlaylistsStore(
      store: h.store,
      mutex: PrefsMutex(),
    ).byId('p1'))!.items)
      entry.canonicalUrl,
  ];

  bool addEnabled(WidgetTester tester) =>
      tester
          .widget<FilledButton>(
            inDialog(find.byWidgetPredicate((w) => w is FilledButton)),
          )
          .onPressed !=
      null;

  testWidgets('**the guard**: what the list holds is marked and cannot be '
      'ticked again', (tester) async {
    await open(tester, [_a]);
    await openPicker(tester);
    expect(markOf(tester, 'Amber Skies').already, isTrue);
    expect(inDialog(find.text('Already added')), findsOneWidget);
    await tick(tester, 'Amber Skies');
    expect(markOf(tester, 'Amber Skies').order, isNull);
    // Nothing chosen, so nothing to add.
    expect(addEnabled(tester), isFalse);
    expect(markOf(tester, 'Blue Hour').already, isFalse);
  });

  testWidgets('**the guard**: the ticked clips are added in the order '
      'ticked, and a clip ticked again goes to the end', (tester) async {
    final h = await open(tester, [_a]);
    await openPicker(tester);
    for (final title in ['Cold Harbour', 'Dune Road', 'Blue Hour']) {
      await tick(tester, title);
    }
    await tick(tester, 'Dune Road');
    expect(markOf(tester, 'Dune Road').order, isNull);
    await tick(tester, 'Dune Road');
    expect(markOf(tester, 'Cold Harbour').order, 1);
    expect(markOf(tester, 'Blue Hour').order, 2);
    expect(markOf(tester, 'Dune Road').order, 3);

    await tester.tap(find.text('Add (3)'));
    await settleUnderNotice(tester);
    expect(find.byType(AddClipsDialog), findsNothing);
    expect(await stored(h), [_a, _c, _b, _d]);
    expect(find.text('3 added to the playlist'), findsOneWidget);
  });

  testWidgets('**the guard**: undo takes out exactly what was added, not a '
      'clip that reached the list meanwhile', (tester) async {
    final h = await open(tester, [_a]);
    await openPicker(tester);
    await tick(tester, 'Cold Harbour');
    await tick(tester, 'Blue Hour');
    // Another way in while the dialog is open (a restored backup, the
    // clip's own "add to playlist"): the list now holds Cold Harbour of
    // its own.
    await tester.runAsync(
      () => PlaylistsStore(
        store: h.store,
        mutex: PrefsMutex(),
      ).addItems('p1', [const PlaylistEntry(canonicalUrl: _c)]),
    );
    await tester.tap(find.text('Add (2)'));
    await settleUnderNotice(tester);
    expect(await stored(h), [_a, _c, _b]);
    expect(find.text('Added to playlist'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(await stored(h), [_a, _c]);
  });

  testWidgets('closed without adding, the list stays as it was', (
    tester,
  ) async {
    final h = await open(tester, [_a]);
    await openPicker(tester);
    await tick(tester, 'Blue Hour');
    await tester.tap(inDialog(find.text('Cancel')));
    await tester.pumpAndSettle();
    expect(find.byType(AddClipsDialog), findsNothing);
    expect(await stored(h), [_a]);
  });

  testWidgets('search and the type narrow the list', (tester) async {
    await open(tester, const []);
    await openPicker(tester);
    expect(inDialog(find.byType(VhMediaCard)), findsNWidgets(4));

    await tester.enterText(inDialog(find.byType(TextField)), 'harb');
    await tester.pumpAndSettle();
    expect(inDialog(find.byType(VhMediaCard)), findsOneWidget);
    expect(inDialog(find.text('Cold Harbour')), findsOneWidget);

    await tester.enterText(inDialog(find.byType(TextField)), '');
    await tester.tap(inDialog(find.text('Audio')));
    await tester.pumpAndSettle();
    expect(inDialog(find.text('Blue Hour')), findsOneWidget);
    expect(inDialog(find.text('Cold Harbour')), findsOneWidget);
    expect(inDialog(find.text('Amber Skies')), findsNothing);

    await tester.tap(inDialog(find.text('Video')));
    await tester.pumpAndSettle();
    expect(inDialog(find.text('Dune Road')), findsOneWidget);
    expect(inDialog(find.text('Blue Hour')), findsNothing);
  });

  group('window matrix', () {
    /// A list with a long name holding one of four clips whose titles fill
    /// a row in either script.
    ShellHarness stocked({bool night = false}) {
      final h = ShellHarness(
        night: night,
        library: [
          _item(_a, _longTitle, 4),
          _item(_b, _arabicTitle, 3, audio: true),
          _item(_c, 'Cold Harbour', 2, audio: true),
          _item(_d, 'Dune Road', 1),
        ],
      );
      h.store.setString(
        PlaylistsStore.prefsKey,
        _saved('قائمة المساء الطويلة للطريق إلى البيت، الجزء الثاني', [_c]),
      );
      return h;
    }

    /// Opens the list's page, then the picker, and ticks two rows, so the
    /// marks, the count on the button and the "already added" line are all
    /// on show.
    Future<void> pick(WidgetTester tester) async {
      GoRouter.of(tester.element(find.byType(DesktopSidebar)))
          .go('/playlists/p1');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (w) =>
              w is DesktopPill &&
              (w.label == 'Add clips' || w.label == 'أضف مقاطع'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AddClipsDialog), findsOneWidget);
      // The list builds only the rows in view, and a short window with
      // large text shows one at a time: each is scrolled to before its tap.
      final rows = find.descendant(
        of: inDialog(find.byType(ListView)),
        matching: find.byType(Scrollable),
      );
      // A long list name wraps in the title; it does not widen the dialog.
      expect(
        tester.getSize(inDialog(find.byType(ListView))).width,
        lessThanOrEqualTo(DesktopShellSize.addDialog),
      );
      for (final title in [_longTitle, _arabicTitle]) {
        final row = inDialog(find.text(title));
        await tester.scrollUntilVisible(row, 40, scrollable: rows);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pumpAndSettle();
      }
      expect(
        find.byWidgetPredicate((w) => w is VhPickMark && w.order == 2),
        findsOneWidget,
      );
    }

    testWidgets('choosing clips for a list overflows nothing at any window '
        'size, language or text size', (tester) async {
      _emptyClipboard(tester);
      await expectNoOverflow(tester, () => stocked().app(), then: pick);
    });

    testWidgets('nor at night, in the smallest window and a laptop\'s', (
      tester,
    ) async {
      _emptyClipboard(tester);
      await expectNoOverflow(
        tester,
        () => stocked(night: true).app(),
        windows: [DesktopWindowSize.all.first, DesktopWindowSize.all[3]],
        then: pick,
      );
    });
  });
}
