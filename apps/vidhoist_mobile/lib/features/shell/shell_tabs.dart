import 'package:vh_ui/vh_ui.dart';

/// The router's branches by number; the computer's comes last so that the
/// others kept theirs when it arrived.
abstract final class ShellBranch {
  static const library = 0;
  static const playlists = 1;
  static const settings = 2;
  static const pc = 3;
}

/// The branches in the order the bar shows them. **The computer's tab is
/// there only once this phone is paired**, before settings; most people
/// never pair and see the three tabs they always had.
List<int> shellTabs({required bool paired}) => [
  ShellBranch.library,
  ShellBranch.playlists,
  if (paired) ShellBranch.pc,
  ShellBranch.settings,
];

/// [pcRunning] is the downloads running on the computer, counted on its
/// tab; [updatePending] puts a dot on Settings until the update offered is
/// installed or skipped. The short names are for the phone's floating bar,
/// whose capsule has room for fewer letters than a tablet's rail; where the
/// full name fits in every state, the short one is the same words.
List<VhNavItem> shellNavItems(
  VhLocalizations l10n,
  List<int> tabs, {
  int pcRunning = 0,
  String? updatePending,
}) => [
  for (final branch in tabs)
    switch (branch) {
      // Each tab an outline, filled where you are: the same shape both
      // ways, so choosing a tab fills its icon in.
      ShellBranch.library => VhNavItem(
        icon: VhIcons.downloadHollow,
        selectedIcon: VhIcons.download,
        label: l10n.navMyDownloads,
        shortLabel: l10n.navMyDownloadsShort,
      ),
      ShellBranch.playlists => VhNavItem(
        icon: VhIcons.queue,
        selectedIcon: VhIcons.queueFill,
        label: l10n.navPlaylists,
        shortLabel: l10n.navPlaylistsShort,
      ),
      ShellBranch.pc => VhNavItem(
        icon: VhIcons.monitor,
        selectedIcon: VhIcons.monitorFill,
        label: l10n.pcTab,
        badge: pcRunning,
      ),
      _ => VhNavItem(
        icon: VhIcons.settings,
        selectedIcon: VhIcons.settingsFill,
        label: l10n.navSettings,
        shortLabel: l10n.navSettingsShort,
        dot: updatePending == null
            ? null
            : l10n.updateVersionAvailable(updatePending),
      ),
    },
];
