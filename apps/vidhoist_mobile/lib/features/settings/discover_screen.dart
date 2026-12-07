import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:vh_ui/vh_ui.dart';

import 'discover_lines.dart';

/// **"Discover VidHoist"**: every feature a line each, opened only when
/// asked for (from About), so it can never get in anyone's way.
///
/// A feature with a page or a tab of its own offers "Try it", which leaves
/// this screen for that place; one that lives on a clip is only described.
class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({super.key});

  /// Where the route table keeps this screen.
  static const String route = '/settings/discover';

  /// Opens the screen above whatever is showing, so that Back returns to
  /// the page that offered it.
  static void open(BuildContext context) => unawaited(context.push(route));

  @override
  Widget build(BuildContext context) {
    final l = context.vhl;
    final p = VhThemeX.of(context).palette;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(l.desktopDiscover)),
      body: VhReadableWidth(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            VhSpace.pagePad,
            VhSpace.sm,
            VhSpace.pagePad,
            vhBarClearance(context),
          ),
          children: [
            Text(
              l.mobileDiscoverHint,
              style: text.bodyMedium?.copyWith(color: p.ink2),
            ),
            for (final (group, lines) in discoverGroups(l)) ...[
              const SizedBox(height: VhSpace.lg),
              VhSectionHeader(title: group),
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: VhSpace.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(line.title, style: text.titleSmall),
                      const SizedBox(height: VhSpace.xxs),
                      Text(
                        line.line,
                        style: text.bodySmall?.copyWith(color: p.ink2),
                      ),
                      // Under the line, not beside it: beside, a long
                      // line at a large text size left the link no room.
                      if (line.route case final route?)
                        VhLinkButton(
                          label: l.desktopDiscoverTry,
                          // Replaces this screen rather than stacking on
                          // it: Back from a settings page then leads to
                          // the settings, as it does from anywhere else.
                          onPressed: () => context.go(route),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
