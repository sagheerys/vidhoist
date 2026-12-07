import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:vidhoist_mobile/features/shell/shell_tabs.dart';

import 'icon_finder.dart';

/// **The guard**: every tab is an outline that fills where you are. The
/// bar showed the same glyph either way, three outlines and a solid
/// download, so only the pill said which tab was chosen. The library's
/// outline is then the filled download's own shape, hollow: its thin line
/// arrow was another icon, so choosing the tab swapped one for another
/// where the other tabs fill in.
void main() {
  final l10n = lookupVhLocalizations(const Locale('en'));

  test('each tab has a filled face apart from its outline', () {
    final items = shellNavItems(l10n, shellTabs(paired: true));
    expect(items, hasLength(4));
    for (final item in items) {
      expect(item.selectedIcon, isNot(item.icon), reason: item.label);
    }
    expect(items.first.icon, VhIcons.downloadHollow);
    expect(items.first.selectedIcon, VhIcons.download);
  });

  testWidgets('the library tab: the hollow download, filled once chosen', (
    tester,
  ) async {
    final items = shellNavItems(l10n, shellTabs(paired: false));
    Future<void> pump(int selected) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: vhTheme(VhVariant.phone, Brightness.dark),
          home: Scaffold(
            bottomNavigationBar: VhFloatingBar(
              items: items,
              selectedIndex: selected,
              onSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pump(1);
    expect(byVhIcon(VhIcons.downloadHollow), findsOneWidget);
    expect(byVhIcon(VhIcons.download), findsNothing);
    await pump(0);
    expect(byVhIcon(VhIcons.download), findsOneWidget);
    expect(byVhIcon(VhIcons.downloadHollow), findsNothing);
  });
}
