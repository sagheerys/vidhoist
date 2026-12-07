import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vidhoist_desktop/data/copied_links.dart';
import 'package:vidhoist_desktop/data/desktop_habits.dart';
import 'package:vidhoist_desktop/data/incoming_links.dart';
import 'package:vidhoist_desktop/data/notices.dart';
import 'package:vidhoist_desktop/shell/shell_layout.dart';
import 'package:vidhoist_desktop/shell/sidebar_items.dart';
import 'package:vh_media/library.dart';
import 'package:vh_ui/vh_ui.dart';

import 'desktop_matrix.dart';
import 'support/shell_harness.dart';

/// Windows' clipboard, copied into by the test.
class _Clipboard implements ClipboardPort {
  void Function(String text)? _onCopy;
  bool get watching => _onCopy != null;

  void copy(String text) => _onCopy?.call(text);

  @override
  void start(void Function(String text) onCopy) => _onCopy = onCopy;

  @override
  void stop() => _onCopy = null;
}

class _Notices implements NoticePort {
  final shown = <DesktopNotice>[];

  @override
  Future<void> show(DesktopNotice notice) async => shown.add(notice);
}

void main() {
  group('the link worth offering', () {
    const kept = ['https://www.youtube.com/watch?v=kept0000000'];

    test('**the guard**: the first link of a known site; other text and '
        'unknown sites are passed over', () {
      expect(
        linkToOffer(
          'see https://example.com/page and https://youtu.be/abcdefghijk '
          'then https://vimeo.com/1',
          offered: const [],
          library: const [],
        ),
        'https://youtu.be/abcdefghijk',
      );
      for (final text in ['hunter2', 'https://example.com/x', '']) {
        expect(
          linkToOffer(text, offered: const [], library: const []),
          isNull,
          reason: text,
        );
      }
    });

    test('**the guard**: never offered twice, nor what the library has, in '
        'any spelling of the same link', () {
      expect(
        linkToOffer(
          'https://youtu.be/abcdefghijk',
          offered: const ['https://www.youtube.com/watch?v=abcdefghijk'],
          library: const [],
        ),
        isNull,
      );
      expect(
        linkToOffer(
          'https://youtu.be/kept0000000',
          offered: const [],
          library: kept,
        ),
        isNull,
      );
    });
  });

  group('in the app', () {
    Future<(ShellHarness, _Clipboard, _Notices)> open(
      WidgetTester tester, {
      bool on = true,
      bool inFront = false,
    }) async {
      ShellHarness.useWindow(tester, const Size(1440, 900));
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData'
            ? <String, Object?>{'text': ''}
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final clipboard = _Clipboard();
      final notices = _Notices();
      final h = ShellHarness(
        library: [
          LibraryItem(
            canonicalUrl: 'https://www.youtube.com/watch?v=kept0000000',
            title: 'Kept',
            serverFilename: 'Kept.mp4',
          ),
        ],
        withEngine: true,
        overrides: [
          initialOfferCopiedLinksProvider.overrideWithValue(on),
          clipboardPortProvider.overrideWithValue(clipboard),
          noticePortProvider.overrideWithValue(notices),
          windowInFrontProvider.overrideWithValue(() async => inFront),
        ],
      );
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      return (h, clipboard, notices);
    }

    testWidgets('**the guard**: off until chosen, the clipboard is not even '
        'watched', (tester) async {
      final (_, clipboard, _) = await open(tester, on: false);
      expect(clipboard.watching, isFalse);
    });

    testWidgets('**the guard**: a link copied elsewhere is offered once; its '
        'button opens the add dialog on it and sends nothing', (tester) async {
      final (h, clipboard, notices) = await open(tester);
      clipboard
        ..copy('https://youtu.be/abcdefghijk')
        ..copy('https://youtu.be/abcdefghijk')
        ..copy('https://youtu.be/kept0000000');
      await tester.pumpAndSettle();
      final [notice] = notices.shown;
      expect(notice.title, 'Download this link?');
      expect(notice.body, 'https://youtu.be/abcdefghijk');

      notice.actions.single.onPressed();
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(TextField, 'https://youtu.be/abcdefghijk'),
        findsOneWidget,
      );
      expect(h.engine.submitted, isEmpty);
    });

    testWidgets('a copy made with the window in front is left to Ctrl+V', (
      tester,
    ) async {
      final (_, clipboard, notices) = await open(tester, inFront: true);
      clipboard.copy('https://youtu.be/abcdefghijk');
      await tester.pumpAndSettle();
      expect(notices.shown, isEmpty);
    });
  });

  group('the add button while a copied link waits', () {
    const link = 'https://youtu.be/abcdefghijk';

    Future<(ShellHarness, _Clipboard)> open(
      WidgetTester tester, {
      bool on = true,
      bool inFront = true,
      ShellLayout layout = const ShellLayout(),
    }) async {
      ShellHarness.useWindow(tester, const Size(1440, 900));
      _emptyClipboard(tester);
      final clipboard = _Clipboard();
      final h = ShellHarness(
        layout: layout,
        library: [
          LibraryItem(
            canonicalUrl: 'https://www.youtube.com/watch?v=kept0000000',
            title: 'Kept',
            serverFilename: 'Kept.mp4',
          ),
        ],
        withEngine: true,
        overrides: [
          initialOfferCopiedLinksProvider.overrideWithValue(on),
          clipboardPortProvider.overrideWithValue(clipboard),
          windowInFrontProvider.overrideWithValue(() async => inFront),
        ],
      );
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      return (h, clipboard);
    }

    SidebarAddButton button(WidgetTester tester) =>
        tester.widget<SidebarAddButton>(find.byType(SidebarAddButton));

    Finder glyph(VhIconData icon) => find.descendant(
      of: find.byType(SidebarAddButton),
      matching: find.byWidgetPredicate((w) => w is VhIcon && w.icon == icon),
    );

    Future<void> copy(
      WidgetTester tester,
      _Clipboard clipboard,
      String text,
    ) async {
      clipboard.copy(text);
      await tester.pumpAndSettle();
    }

    testWidgets('**the guard**: a link copied turns the plus into "paste", '
        'named so, and a click opens the add dialog on that link', (
      tester,
    ) async {
      final (h, clipboard) = await open(tester);
      expect(glyph(VhIcons.plus), findsOneWidget);
      expect(byLabel('Add link'), findsOneWidget);

      await copy(tester, clipboard, 'watch this: $link');
      expect(glyph(VhIcons.paste), findsOneWidget);
      expect(glyph(VhIcons.plus), findsNothing);
      expect(byLabel('Paste link'), findsOneWidget);
      expect(byLabel('Add link'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(SidebarAddButton),
          matching: find.text('Paste link'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byType(SidebarAddButton));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, link), findsOneWidget);
      expect(h.engine.submitted, isEmpty);
      // Taken: under the dialog the button is a plus again.
      expect(button(tester).paste, isFalse);
    });

    testWidgets('**the guard**: with "Offer links I copy" off the clipboard '
        'is not watched and the button stays a plus', (tester) async {
      final (_, clipboard) = await open(tester, on: false);
      expect(clipboard.watching, isFalse);
      await copy(tester, clipboard, link);
      expect(button(tester).paste, isFalse);
      expect(glyph(VhIcons.plus), findsOneWidget);
      expect(byLabel('Add link'), findsOneWidget);
    });

    testWidgets('**the guard**: the offer goes with the link: a copy of '
        'something else, a clip the library has, or the setting turned off', (
      tester,
    ) async {
      final (_, clipboard) = await open(tester, inFront: false);
      for (final other in ['hunter2', 'https://youtu.be/kept0000000']) {
        await copy(tester, clipboard, link);
        expect(button(tester).paste, isTrue, reason: 'before "$other"');
        await copy(tester, clipboard, other);
        expect(button(tester).paste, isFalse, reason: 'after "$other"');
      }

      // The same link copied again is offered again: it is on the
      // clipboard, whatever was said about it before.
      await copy(tester, clipboard, link);
      expect(button(tester).paste, isTrue);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SidebarAddButton)),
      );
      await tester.runAsync(
        () => container.read(offerCopiedLinksProvider.notifier).set(false),
      );
      await tester.pumpAndSettle();
      expect(clipboard.watching, isFalse);
      expect(button(tester).paste, isFalse);
    });

    testWidgets('a link that reaches the add dialog by another door, the '
        "notice's button, is taken too", (tester) async {
      final (_, clipboard) = await open(tester);
      await copy(tester, clipboard, link);
      expect(button(tester).paste, isTrue);
      ProviderScope.containerOf(tester.element(find.byType(SidebarAddButton)))
          .read(incomingLinksProvider)
          .add(link);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, link), findsOneWidget);
      expect(button(tester).paste, isFalse);
    });

    testWidgets('the narrow sidebar shows the paste glyph and a screen '
        'reader hears "Paste link"', (tester) async {
      final handle = tester.ensureSemantics();
      final (_, clipboard) = await open(
        tester,
        layout: const ShellLayout(sidebarNarrow: true),
      );
      await copy(tester, clipboard, link);
      expect(glyph(VhIcons.paste), findsOneWidget);
      expect(find.text('Paste link'), findsNothing);
      expect(
        find.bySemanticsLabel('Paste link'),
        findsOneWidget,
        reason: 'the glyph alone says nothing to a reader',
      );
      handle.dispose();
    });

    testWidgets('**window matrix**: the button as "paste" overflows nothing '
        'at any window size, language or text size', (tester) async {
      late _Clipboard clipboard;
      await expectNoOverflow(
        tester,
        () {
          clipboard = _Clipboard();
          return ShellHarness(
            library: const [],
            overrides: [
              initialOfferCopiedLinksProvider.overrideWithValue(true),
              clipboardPortProvider.overrideWithValue(clipboard),
            ],
          ).app();
        },
        then: (tester) async {
          clipboard.copy(link);
          await tester.pumpAndSettle();
          expect(button(tester).paste, isTrue);
        },
      );
    });
  });
}

/// The clipboard Flutter reads as empty: the add button reads it at a
/// click, and a test has none.
void _emptyClipboard(WidgetTester tester) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async => call.method == 'Clipboard.getData'
        ? <String, Object?>{'text': ''}
        : null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
}
