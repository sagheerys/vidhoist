import 'dart:async';

import 'features/pc/pc_pairing_store.dart';
import 'features/pc/pc_destination.dart';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'di.dart';
import 'features/accounts/accounts_state.dart';
import 'features/background/background_main.dart';
import 'features/background/background_state.dart';
import 'features/downloads_library/local_item.dart';
import 'features/storage/media_folder_rename.dart';
import 'features/storage/phone_volumes.dart';
import 'features/settings/settings_state.dart';
import 'features/shared/error_report.dart';
import 'features/shared/stores.dart';
import 'features/update/update_state.dart';
import 'features/player/square_art.dart';

/// Bootstrap only: storage, the settings snapshot, the background audio
/// player, runApp.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerVhLicenses(VhNoticeSet.android);
  // **On a phone the app is portrait and only the player rotates**;
  // `VhRotationScope` releases this lock while the
  // video player is open. A tablet is left free.
  VhOrientation.start();
  initVhL10n();

  final prefs = await SharedPreferences.getInstance();
  final store = SharedPrefsKeyValueStore(prefs);
  const secrets = SecureSecretStore();
  final initialSettings = await PhoneSettings.load(store);

  // One lock for all storage, passed to everyone rather than
  // created twice. It was created above, before the seeding.
  final logsDir = await getApplicationSupportDirectory();
  final logger = VhLogger(filePath: '${logsDir.path}/logs/vidhoist_mobile.log');
  logEveryError(logger);

  // One lock for all storage, passed to everyone rather than
  // created twice.
  final mutex = PrefsMutex();

  // **The folder's new spelling** (VidHoist, 2026-11-09), before anything
  // reads a saved path or loads a playback position. The rename may be
  // refused; the saved paths then follow the old spelling, which keeps the
  // data and the library.
  final renamed = await renameMediaFolder();
  if (renamed != null) unawaited(logger.log(renamed, tag: 'storage'));
  // The spelling the disk really has, renamed or not: the only one Android
  // lists files under.
  settlePhoneMediaDir(await findMediaDir());
  final rewritten = await rewriteStoredPaths(store, mutex);
  if (rewritten > 0) {
    unawaited(logger.log('media folder: $rewritten entries', tag: 'storage'));
  }
  final volumes = await const ChannelVolumeSource().volumes();
  // Read before the first frame, so the computer's tab is there or not
  // from the start rather than appearing a moment later.
  final pcPairing = await loadPcPairing(store, secrets);
  final sendToPc = await readSendToPc(store);

  // The phone's own clips are files, so the golden rule ends at the local
  // file; a clip on the paired computer plays through the link's proxy,
  // whose endpoint is set when the first one is played (`pc_stream.dart`).
  final resolver = PlaybackSourceResolver(endpoint: ServerStreamEndpoint.none);
  final handler = await AudioService.init(
    builder: () => VhAudioHandler(
      player: JustAudioPort(),
      resolver: resolver,
      // Stamped like the video player's (see `playbackPositionsProvider`).
      positions: PlaybackPositionStore(
        store: store,
        mutex: mutex,
        clock: DateTime.now,
      ),
      prefs: PlaybackPrefs(store: store, mutex: mutex),
      stateStore: AudioStateStore(store: store, mutex: mutex),
    ),
    config: AudioServiceConfig(
      androidNotificationChannelId: 'com.yasir.vidhoist.audio',
      // In the phone's language, as Android's settings list it.
      androidNotificationChannelName: VhMediaLabels.system().channel,
      // **`false` is forced by the package**, whose own assertion says an
      // ongoing flag "will make no effect with androidStopForegroundOnPause
      // set to false": a live foreground service already makes its
      // notification ongoing, so the flag only ever mattered in the paused,
      // unprotected state we are leaving behind.
      androidNotificationOngoing: false,
      // The white status-bar silhouette, as in the download notifications.
      androidNotificationIcon: 'drawable/ic_stat_vidhoist',
      // **`false`, against the package's default of `true`, after the
      // measurement of 2026-09-19.** It used to be `true`, which leaves the
      // foreground service on every pause and releases the wake lock with
      // it. A phone call is the trap: the pause drops the app to `CAC`
      // (cached), and when the call ends and playback resumes the service
      // has to be started again **from the background** — which Android 12+
      // forbids outright (`ForegroundServiceStartNotAllowedException`).
      // Playback then carried on unprotected, the process was frozen, the
      // next item timed out and the session stopped itself a minute after
      // the call.
      //
      // The cost, accepted on purpose: the notification stays while
      // paused (dismissible on Android 13+, sticky below it) and the wake
      // lock is held — which is why a paused session now stops itself after
      // [VhAudioHandler.pausedAutoStop].
      androidStopForegroundOnPause: false,
    ),
  );
  handler.squareArt = squareArtFor;
  await handler.loadPreferences();

  unawaited(logger.log('app started', tag: 'app'));
  final abis = await readDeviceAbis();

  // **Sweeping orphaned partials:** a download nobody will resume leaves
  // its pieces, and the library scan ignores them on purpose, so the space
  // is lost unseen. Three days, not hours: a paused download goes on from
  // its partial file. Startup never waits on a cleanup.
  for (final dir in libraryDirsFor(volumes)) {
    unawaited(
      sweepPartialFiles(dir, olderThan: const Duration(days: 3)).then(
        (count) => count == 0 ? null : logger.log('swept $count partials'),
      ),
    );
  }

  // While the app is alive out of sight, the scheduler's check runs here
  // rather than in a second engine.
  const BackgroundScheduler().answerRuns();

  runApp(
    ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        secretStoreProvider.overrideWithValue(secrets),
        prefsMutexProvider.overrideWithValue(mutex),
        initialSettingsProvider.overrideWithValue(initialSettings),
        playbackResolverProvider.overrideWithValue(resolver),
        audioHandlerProvider.overrideWithValue(handler),
        loggerProvider.overrideWithValue(logger),
        deviceAbisProvider.overrideWithValue(abis),
        initialVolumesProvider.overrideWithValue(volumes),
        initialPcPairingProvider.overrideWithValue(pcPairing),
        initialSendToPcProvider.overrideWithValue(sendToPc),
        // The sign-ins, in the same private folder as the log: no backup
        // and no other app reads it.
        cookiesFileProvider.overrideWithValue('${logsDir.path}/cookies.txt'),
      ],
      child: const PhoneApp(),
    ),
  );
}

/// **The channel check while the app is closed**, in the engine Android's
/// scheduler starts for it (`BackgroundCheck.kt` names this function).
@pragma('vm:entry-point')
Future<void> backgroundCheck() => runBackgroundCheck();
