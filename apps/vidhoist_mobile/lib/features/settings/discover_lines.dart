import 'package:vh_ui/vh_ui.dart';

import 'settings_sections.dart';

/// One feature: its name, a line on what it does, and the place "Try it"
/// opens, when there is one to open with no clip chosen.
typedef DiscoverLine = ({String title, String line, String? route});

/// The two tabs a line can lead to, as the route table spells them.
const String _library = '/';
const String _playlists = '/playlists';

/// Every feature of the phone app worth finding, in groups, for "Discover
/// VidHoist".
///
/// Downloading leads, since it is what the app is opened for; upkeep comes
/// last, being what a person looks for only once something is wrong. A
/// feature that lives on a clip or in the add sheet has no route: there is
/// nowhere to send the reader without a clip or a link in hand.
List<(String, List<DiscoverLine>)> discoverGroups(VhLocalizations l) {
  final downloads = SettingsPane.downloads.route;
  final playback = SettingsPane.playback.route;
  return [
    (
      l.settingsDownloads,
      [
        (
          title: l.mobileDiscoverShare,
          line: l.mobileDiscoverShareLine,
          route: null,
        ),
        (
          title: l.quickDownload,
          line: l.mobileDiscoverQuickLine,
          route: downloads,
        ),
        (title: l.clipOnly, line: l.clipOnlyHelp, route: null),
        (
          title: l.mobileDiscoverBatch,
          line: l.mobileDiscoverBatchLine,
          route: null,
        ),
        (
          title: l.mobileSubtitles,
          line: l.mobileDiscoverSubtitleFilesLine,
          route: downloads,
        ),
        (
          title: l.settingsAccounts,
          line: l.mobileDiscoverAccountsLine,
          route: SettingsPane.accounts.route,
        ),
        (
          title: l.desktopChannels,
          line: l.mobileDiscoverChannelsLine,
          route: SettingsPane.channels.route,
        ),
        (title: l.wifiOnly, line: l.mobileDiscoverWifiLine, route: downloads),
        (
          title: l.storageLocation,
          line: l.mobileDiscoverStorageLine,
          route: downloads,
        ),
      ],
    ),
    (
      l.desktopDiscoverLibrary,
      [
        (
          title: l.desktopDiscoverSearch,
          line: l.desktopDiscoverSearchLine,
          route: _library,
        ),
        (
          title: l.mobileDiscoverKinds,
          line: l.mobileDiscoverKindsLine,
          route: _library,
        ),
        (
          title: l.playlists,
          line: l.mobileDiscoverPlaylistsLine,
          route: _playlists,
        ),
        (
          title: l.desktopDiscoverChoose,
          line: l.mobileDiscoverChooseLine,
          route: null,
        ),
      ],
    ),
    (
      l.desktopDiscoverWatching,
      [
        (
          title: l.subtitles,
          line: l.mobileDiscoverSubtitlesLine,
          route: playback,
        ),
        (
          title: l.transcript,
          line: l.mobileDiscoverTranscriptLine,
          route: null,
        ),
        (title: l.shortsFilter, line: l.mobileDiscoverShortsLine, route: null),
        (
          title: l.mobileDiscoverMusic,
          line: l.mobileDiscoverMusicLine,
          route: null,
        ),
        (
          title: l.continueAsAudio,
          line: l.mobileDiscoverAsAudioLine,
          route: null,
        ),
        (
          title: l.pictureInPicture,
          line: l.mobileDiscoverPipLine,
          route: playback,
        ),
        (
          title: l.compatiblePlayback,
          line: l.mobileDiscoverCompatLine,
          route: playback,
        ),
        (
          title: l.externalPlayerShort,
          line: l.mobileDiscoverPlayerLine,
          route: null,
        ),
      ],
    ),
    (
      l.pcTab,
      [
        // The pairing page, not the Computer tab: the tab is there only
        // once a computer is paired, and this line is read before that.
        (
          title: l.mobileDiscoverPc,
          line: l.mobileDiscoverPcLine,
          route: SettingsPane.pc.route,
        ),
        (title: l.pcLibrary, line: l.mobileDiscoverPcLibraryLine, route: null),
        (
          title: l.mobileDiscoverPcAway,
          line: l.mobileDiscoverPcAwayLine,
          route: null,
        ),
      ],
    ),
    (
      l.mobileDiscoverCare,
      [
        (
          title: l.mobileSettingsEngine,
          line: l.mobileDiscoverEngineLine,
          route: SettingsPane.engine.route,
        ),
        (
          title: l.settingsBackup,
          line: l.mobileDiscoverBackupLine,
          route: SettingsPane.backup.route,
        ),
        (
          title: l.updates,
          line: l.mobileDiscoverUpdatesLine,
          route: SettingsPane.updates.route,
        ),
        (
          title: l.appearanceAndLanguage,
          line: l.mobileDiscoverLanguagesLine,
          route: SettingsPane.appearance.route,
        ),
        (
          title: l.diagnosticLogs,
          line: l.mobileDiscoverLogsLine,
          route: SettingsPane.logs.route,
        ),
        (
          title: l.mobileDiscoverPrivate,
          line: l.mobileDiscoverPrivateLine,
          route: null,
        ),
      ],
    ),
  ];
}
