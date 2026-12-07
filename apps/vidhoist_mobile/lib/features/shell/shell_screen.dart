import '../pc/pc_follow.dart';
import '../pc/pc_link_state.dart';
import '../pc/pc_pairing_store.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_ui/vh_ui.dart';

import '../../di.dart';
import '../audio/audio_route.dart';
import '../downloads_library/cover_keeping.dart';
import '../downloads_library/item_reveal.dart';
import '../downloads_library/library_enricher.dart';
import '../downloads_library/library_providers.dart';
import '../downloads_library/pending_recovery.dart';
import '../downloads_library/local_item.dart' show MediaTypeFilter;
import '../home/add_flow.dart';
import '../home/app_shortcuts.dart';
import '../home/library_copy.dart';
import '../home/quick_download.dart';
import '../home/download_watcher.dart';
import '../home/network_gate.dart';
import '../home/reception.dart';
import '../channels/channels_state.dart';
import '../settings/restore_prompt.dart';
import '../transcripts/said_index.dart';
import '../update/update_sheet.dart';
import '../update/update_state.dart';
import '../update/whats_new_prompt.dart';
import 'keyboard_trace.dart';
import 'share_landing.dart';
import 'shared_links.dart';
import 'shell_frame.dart';
import 'shell_tabs.dart';

/// The shell: three bottom destinations plus the floating layer holding
/// the smart add button, which appears in the library and the playlists
/// and hides in settings.
class ShellScreen extends ConsumerStatefulWidget {
  const ShellScreen({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends ConsumerState<ShellScreen>
    with WidgetsBindingObserver {
  ShareReceiver? _shareReceiver;

  /// **It is never shown while anything is open above the shell**: the
  /// share sheet or the restore dialog may be on screen the moment the
  /// check finishes, and stacking a sheet over a sheet swallows the user's
  /// touch and hides what they were doing.
  ///
  /// Once per run: for anyone who closed the sheet, the update stays
  /// offered by a dot on Settings and a row at the top of it.
  bool _updatePrompted = false;

  /// "What's new" comes first, and an update offer waits for the next
  /// resume rather than stacking on top of it.
  bool _whatsNewDone = false;

  Future<void> _maybeShowUpdate() async {
    if (!_whatsNewDone) {
      final outcome = await maybeShowWhatsNew(context, ref);
      if (outcome != WhatsNewOutcome.later) _whatsNewDone = true;
      if (outcome != WhatsNewOutcome.nothing || !mounted) return;
    }
    if (_updatePrompted) return;
    await ref.read(updateControllerProvider.notifier).checkSilently();
    if (!mounted || _updatePrompted) return;
    if (ref.read(updateControllerProvider).phase != UpdatePhase.available) {
      return;
    }
    if (VhRouteDepth.depth.value != 0 || playerSheet.isOpen) return;
    _updatePrompted = true;
    unawaited(ref.read(loggerProvider).log('update sheet shown', tag: 'ui'));
    showUpdateSheet(context);
  }

  /// Probing migrated files for covers and dimensions, for the life of the
  /// app. It is watched here rather than in the library screen so it does
  /// not stop when that screen is left.
  void _watchEnrichment() {
    ref.watch(libraryEnrichmentProvider);
    // Keeps the online covers on the phone, so a clip taken down at its
    // source keeps its face.
    ref.watch(coverKeepingProvider);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _shareReceiver = ShareReceiver(
      onUrls: (urls) => unawaited(_onSharedUrls(urls)),
      onLog: (message) =>
          unawaited(ref.read(loggerProvider).log(message, tag: 'share')),
    );
    _shareReceiver!.start();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      ref.read(clipboardRefresherProvider)();
      // Revives the saved audio session, without autoplaying.
      ref.read(audioHandlerProvider).restoreSession();
      await initDownloadNotifications(ref);
      // The engine readied in the background: quick after the first run,
      // and yt-dlp updated once a week. Its state shows in the settings.
      if (mounted) {
        unawaited(
          ref.read(enginePreparerProvider).ensure().catchError((Object _) {}),
        );
      }
      // **What the last run left unfinished** goes on from its partial
      // file.
      if (mounted) unawaited(ref.read(pendingRecoveryProvider)());
      if (mounted) await maybeOfferAutoRestore(context, ref);
      if (mounted) await _handleShortcut();
      if (mounted) unawaited(_maybeShowUpdate());
      // A download running on the computer is followed from the start.
      if (mounted) unawaited(ref.read(pcViewProvider.notifier).glance());
    });
  }

  late final _keyboard = KeyboardTrace(
    (line) => unawaited(ref.read(loggerProvider).log(line, tag: 'ui')),
  );

  /// The keyboard coming up is written to the diagnostic log with the
  /// screen in front, so one that rises unasked can be traced.
  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final matches = GoRouter.of(context).routerDelegate.currentConfiguration;
    _keyboard.metricsChanged(
      context,
      matches.isEmpty ? '/' : matches.last.matchedLocation,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The computer is followed only while the app is in front.
    final front = state == AppLifecycleState.resumed;
    if (front || state == AppLifecycleState.paused) {
      ref.read(pcForegroundProvider.notifier).state = front;
    }
    if (state == AppLifecycleState.resumed) {
      ref.read(clipboardRefresherProvider)();
      // A shortcut arrives as a new intent on a running app, not as a fresh
      // start.
      ref.invalidate(localMediaProvider);
      // A shortcut arrives as a new intent on a running app, not as a fresh
      // start.
      unawaited(_handleShortcut());
      unawaited(_maybeShowUpdate());
    }
  }

  /// Executing a launcher shortcut. **The clipboard is read now rather than
  /// from saved state**: the user copied the link and pressed the icon
  /// immediately, and the `clipboardUrlProvider` snapshot may predate the
  /// copy by seconds.
  Future<void> _handleShortcut() async {
    final shortcut = await const AppShortcuts().consume();
    if (shortcut == null || !mounted) return;
    switch (shortcut) {
      case AppShortcut.paste:
        await ref.read(clipboardRefresherProvider)();
        if (!mounted) return;
        final url = ref.read(clipboardUrlProvider);
        await landOnLibrary(widget.navigationShell);
        if (!mounted) return;
        if (url == null) {
          openAddSheet(context, ref);
        } else if (downloadOrAsk(context, ref, url)) {
          ref.read(clipboardUrlProvider.notifier).state = null;
        }
      case AppShortcut.shorts:
        widget.navigationShell.goBranch(0);
        ref.read(libraryViewProvider.notifier).setType(MediaTypeFilter.shorts);
      case AppShortcut.audio:
        widget.navigationShell.goBranch(0);
        ref.read(libraryViewProvider.notifier).setType(MediaTypeFilter.audio);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shareReceiver?.dispose();
    super.dispose();
  }

  /// An external share opens `/` and starts the add flow (several links are
  /// asked about once, then started together).
  Future<void> _onSharedUrls(List<String> shared) async {
    if (!mounted || shared.isEmpty) return;
    // Each step is logged, without the link: a share that showed nothing
    // can then be traced to where it stopped.
    final logger = ref.read(loggerProvider);
    void note(String step) => unawaited(logger.log(step, tag: 'share'));
    final started = DateTime.now();
    // **The decision is made on the final URL, not the shared one**:
    // SoundCloud's share button gives
    // `on.soundcloud.com/…` with no `/sets/`, so an album counted as a
    // single clip and all twenty downloaded with no selection screen. A
    // link that is not short costs no wait.
    final resolver = ref.read(shortLinkResolverProvider);
    final capped = shared.length > maxSharedLinks;
    final waits =
        shared.length > 1 ||
        shareWaitsForLink(
          shared.first,
          quick: ref.read(settingsProvider).quickDownload,
        );
    final urls = [
      for (final url in shared.take(maxSharedLinks))
        waits ? await resolver.resolveForRouting(url) : url,
    ];
    note(
      'share checked in ${DateTime.now().difference(started).inMilliseconds}ms',
    );
    if (!mounted) return note('share dropped: the screen is gone');
    await landOnLibrary(widget.navigationShell);
    if (!mounted) return note('share dropped: the screen is gone');
    if (urls.length == 1) {
      if (_isPurePlaylistLink(urls.first)) {
        note('share to the playlist screen');
        GoRouter.of(context).push('/batch', extra: urls.first);
        return;
      }
      // "Quick download" makes the default quality an effective setting: a
      // shared link downloads immediately with no sheet, and the snack bar
      // offers an undo. The gate lives inside `startQuickDownload` itself,
      // so it is not repeated here. A share often starts the app, so a
      // download at once waits for the library's first scan: a clip already
      // there opens the sheet saying so instead of downloading twice. The
      // sheet itself is not held up; it notices the clip when the scan ends.
      if (ref.read(settingsProvider).quickDownload) {
        await libraryScanned(ref);
        if (!mounted) return note('share dropped: the screen is gone');
      }
      if (downloadOrAsk(context, ref, urls.first)) {
        return note('share downloaded at once');
      }
      return note('share to the add sheet');
    }
    await submitSharedLinks(context, ref, urls, capped: capped, note: note);
  }

  /// A playlist **in its own right**, not a video inside a playlist.
  static bool _isPurePlaylistLink(String url) =>
      PlaylistDetector.isPlaylist(url) && UrlKit.youtubeVideoId(url) == null;

  @override
  Widget build(BuildContext context) {
    final branch = widget.navigationShell.currentIndex;
    final tabs = shellTabs(paired: ref.watch(pcPairingProvider) != null);
    if (!tabs.contains(branch)) {
      // Unpaired while on the computer's tab: back to the library.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => widget.navigationShell.goBranch(ShellBranch.library),
      );
    }

    ref.watch(downloadWatcherProvider);
    ref.watch(autoRetryProvider);
    ref.watch(batchDropWatcherProvider);
    // "Wi-Fi only": losing Wi-Fi pauses a download, and its return resumes
    // it.
    ref.watch(wifiPauseProvider);
    // Followed channels are checked as they fall due.
    ref.watch(channelTickerProvider);
    // Links sent while the computer was away go when it answers.
    ref.watch(pcOutboxRetryProvider);
    // What was said in each clip, read from its subtitle files for the
    // library's search.
    ref.watch(saidIndexingProvider);
    listenPcDone(ref, context);
    _watchEnrichment();
    // A tap on a "download complete" notification brings the library to
    // the front, wherever the user was; the library then finds the item.
    ref.listen<ItemReveal?>(itemRevealProvider, (_, next) {
      if (next == null) return;
      // The player folds too: it would stand over the clip being shown.
      playerSheet.close();
      openLibraryForReveal(GoRouter.of(context));
    });

    return ShellFrame(
      branch: branch,
      onBranch: widget.navigationShell.goBranch,
      child: widget.navigationShell,
    );
  }
}

/// The clipboard check, callable from the shell.
final clipboardRefresherProvider = Provider<Future<void> Function()>(
  (ref) =>
      () => refreshClipboardUrl(ref),
);
