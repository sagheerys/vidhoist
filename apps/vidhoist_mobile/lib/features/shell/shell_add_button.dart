import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vh_ui/vh_ui.dart';

import '../home/add_flow.dart';
import '../home/quick_download.dart';
import '../home/reception.dart';

/// The clipboard link turned away from, for the rest of this session: by
/// closing the sheet the add button opened on it. It is not offered again
/// until another link is copied.
final dismissedClipboardUrlProvider = StateProvider<String?>((ref) => null);

/// The link offered for pasting: the clipboard's, unless it was dismissed.
final offeredClipboardUrlProvider = Provider<String?>((ref) {
  final url = ref.watch(clipboardUrlProvider);
  return url == ref.watch(dismissedClipboardUrlProvider) ? null : url;
});

/// The round add button, on a phone and a tablet alike, with the
/// clipboard's link when one waits
/// (see [VhAddButton]). [bubbleAllowed] is false where the bubble would
/// stand over nothing it belongs to, as in Settings.
class ShellAddButton extends ConsumerWidget {
  const ShellAddButton({super.key, this.bubbleAllowed = true});

  final bool bubbleAllowed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.vhl;
    return VhAddButton(
      label: l10n.addLinkFab,
      pasteLabel: l10n.clipboardLinkReady,
      bubbleTitle: l10n.clipboardFound,
      pasteUrl: ref.watch(offeredClipboardUrlProvider),
      bubbleAllowed: bubbleAllowed,
      onPressed: () => unawaited(pressAdd(context, ref)),
    );
  }
}

/// A press on the round button. The link waiting goes at once when quick
/// download takes it, with the snack bar that offers another quality;
/// otherwise the sheet opens on it, with its preview, its qualities and
/// what the library already has. **Closing that sheet settles the link for
/// this session**, downloaded or not, so the button turns back into "+"
/// rather than offering again a link the user just looked at and left.
/// With nothing waiting, the empty sheet opens.
Future<void> pressAdd(BuildContext context, WidgetRef ref) async {
  final url = ref.read(offeredClipboardUrlProvider);
  if (url == null) return openAddSheet(context, ref);
  if (startQuickDownload(context, ref, url)) {
    ref.read(clipboardUrlProvider.notifier).state = null;
    return;
  }
  final dismissed = ref.read(dismissedClipboardUrlProvider.notifier);
  await openAddSheet(context, ref, initialUrl: url);
  dismissed.state = url;
}
