import 'package:flutter/material.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'discover_screen.dart';

/// About: the version, the project and where to talk about it, what it is
/// built on, and the disclaimer.
///
/// **The licence is named here, not only in the repository**: GPL-3.0
/// expects the user to find the copyright notice and the warranty
/// disclaimer **inside the program**, and "all rights reserved" would be
/// its literal opposite.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const String _telegram = 'https://t.me/vidhoist';
  static const String _repo = 'https://github.com/sagheerys/vidhoist';
  static const String _issues = '$_repo/issues';
  static const String _discussions = '$_repo/discussions';
  static const String _ytdlp = 'https://github.com/yt-dlp/yt-dlp';

  @override
  Widget build(BuildContext context) {
    final l10n = context.vhl;
    final p = VhThemeX.of(context).palette;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.about)),
      body: VhReadableWidth(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            VhSpace.pagePad,
            0,
            VhSpace.pagePad,
            vhBarClearance(context),
          ),
          children: [
            const SizedBox(height: VhSpace.lg),
            Center(
              child: Column(
                children: [
                  // **The app's own icon**, not a generic glyph: the screen
                  // that introduces the app is the first place its face
                  // should appear.
                  Image.asset(
                    'assets/icons/icon.png',
                    width: 76,
                    height: 76,
                    cacheWidth: (76 * MediaQuery.devicePixelRatioOf(context))
                        .round(),
                  ),
                  const SizedBox(height: VhSpace.md),
                  Text(l10n.appTitle, style: text.headlineMedium),
                  const SizedBox(height: VhSpace.xxs),
                  // **Without the build number**: `2.0.0+1` is Flutter's
                  // notation, and `+1` is an internal Android counter that
                  // means nothing to the user.
                  FutureBuilder<PackageInfo>(
                    future: PackageInfo.fromPlatform(),
                    builder: (context, snapshot) => Text(
                      snapshot.hasData
                          ? '${l10n.version} ${snapshot.data!.version}'
                          : '',
                      style: text.bodySmall!.copyWith(color: p.ink3),
                    ),
                  ),
                  const SizedBox(height: VhSpace.xxs),
                  Text(
                    l10n.licensedUnder,
                    style: text.labelSmall!.copyWith(color: p.ink3),
                  ),
                ],
              ),
            ),
            const SizedBox(height: VhSpace.xl),
            // What the app can do, before who makes it: the one row here
            // a newcomer has a use for.
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: VhIcon(VhIcons.sparkle, color: p.ink2),
              title: Text(l10n.desktopDiscover),
              subtitle: Text(l10n.mobileDiscoverHint, style: text.bodySmall),
              trailing: const VhIcon(VhIcons.forward, matchTextDirection: true),
              onTap: () => DiscoverScreen.open(context),
            ),
            const SizedBox(height: VhSpace.lg),
            // Where to read the code, ask, follow the news and report a
            // problem: the places a user can act on.
            VhSectionHeader(title: l10n.aboutProject),
            _LinkTile(
              icon: VhIcons.code,
              title: l10n.aboutOpenSource,
              subtitle: 'github.com/sagheerys/vidhoist',
              url: _repo,
            ),
            _LinkTile(
              icon: VhIcons.discuss,
              title: l10n.aboutDiscuss,
              subtitle: l10n.aboutDiscussHint,
              url: _discussions,
              ltrSubtitle: false,
            ),
            _LinkTile(
              icon: VhIcons.send,
              title: 'Telegram',
              subtitle: 't.me/vidhoist',
              url: _telegram,
            ),
            _LinkTile(
              icon: VhIcons.bug,
              title: l10n.reportBug,
              subtitle: 'vidhoist/issues',
              url: _issues,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: VhIcon(VhIcons.list, color: p.ink2),
              title: Text(l10n.licenses),
              trailing: const VhIcon(VhIcons.forward, matchTextDirection: true),
              onTap: () => showLicensePage(
                context: context,
                applicationName: l10n.appTitle,
                // The licences page lists the packages alone; the app's own
                // licence is passed here, or it would appear nowhere at all.
                applicationLegalese: '${l10n.copyright}\n${l10n.licensedUnder}',
              ),
            ),
            const SizedBox(height: VhSpace.xl),
            VhSectionHeader(title: l10n.builtWith),
            _LinkTile(
              icon: VhIcons.download,
              title: 'yt-dlp',
              subtitle: l10n.ytdlpCredit,
              url: _ytdlp,
              ltrSubtitle: false,
            ),
            const SizedBox(height: VhSpace.xl),
            VhSectionHeader(title: l10n.disclaimer),
            const SizedBox(height: VhSpace.sm),
            // The disclaimer of affiliation comes first: the name says what
            // the app connects to, not who made it.
            Text(
              l10n.notAffiliated,
              style: text.bodySmall!.copyWith(
                color: p.ink2,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: VhSpace.sm),
            Text(
              l10n.disclaimerText,
              style: text.bodySmall!.copyWith(color: p.ink2),
            ),
            const SizedBox(height: VhSpace.sm),
            Text(
              l10n.noWarranty,
              style: text.bodySmall!.copyWith(color: p.ink3),
            ),
            const SizedBox(height: VhSpace.xl),
            Center(
              child: Text(
                l10n.copyright,
                style: text.labelSmall!.copyWith(color: p.ink3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.url,
    this.ltrSubtitle = true,
  });

  final VhIconData icon;
  final String title;
  final String subtitle;
  final String url;

  /// A link is isolated as left-to-right so its parts do not reverse in
  /// Arabic, while a translated description is left as it is. Isolated,
  /// not given its own direction: that set the link against the far edge,
  /// across the row from the title it belongs under.
  final bool ltrSubtitle;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: VhIcon(icon, color: p.ink2),
      title: Text(title),
      subtitle: Text(
        ltrSubtitle ? vhLtrRun(subtitle) : subtitle,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      // Quieter than the row's own icon: it says where a tap goes, not
      // what the row is.
      trailing: VhIcon(VhIcons.external, size: 16, color: p.ink3),
      onTap: () =>
          launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
    );
  }
}
