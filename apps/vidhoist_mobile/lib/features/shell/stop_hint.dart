import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_ui/vh_ui.dart';

import '../../di.dart';

/// Whether this device has shown how to stop playback from the floating
/// card, the phone's or the tablet's (see `VhCardHint`). About this
/// install, not the person: kept out of backups, as a device the backup is
/// restored on has not shown it.
/// Never renamed: a renamed key shows the hint again.
const stopHintShownKey = 'dock_stop_hint_shown';

/// True until the hint has been shown once.
final stopHintPendingProvider = FutureProvider<bool>((ref) async {
  final store = ref.watch(keyValueStoreProvider);
  return !(await store.getBool(stopHintShownKey) ?? false);
});

/// Set the moment the hint shows, before the store has it, so it is
/// offered no more in this run.
final stopHintSpentProvider = StateProvider<bool>((ref) => false);

/// The hint for the floating card, or null once it has been shown
/// (and while that is still being read).
VhStopHint? stopHintFor(WidgetRef ref, VhLocalizations l10n) {
  if (ref.watch(stopHintSpentProvider)) return null;
  if (ref.watch(stopHintPendingProvider).valueOrNull != true) return null;
  return VhStopHint(
    text: l10n.dockStopHint,
    spoken: l10n.dockStopHintSpoken,
    onShown: () => unawaited(_shown(ref)),
  );
}

Future<void> _shown(WidgetRef ref) async {
  ref.read(stopHintSpentProvider.notifier).state = true;
  final store = ref.read(keyValueStoreProvider);
  await ref
      .read(prefsMutexProvider)
      .run(() => store.setBool(stopHintShownKey, true));
}
