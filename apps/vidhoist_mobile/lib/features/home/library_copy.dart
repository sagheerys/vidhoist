import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_ui/vh_ui.dart';

import '../../di.dart';
import '../downloads_library/library_providers.dart';
import '../downloads_library/local_item.dart';
import '../player/playback_providers.dart';
import 'handled_links.dart';
import 'reception.dart';

/// The clip in [library] that [url] would download again, or null.
///
/// Matched with [UrlKit.urlsMatch], the rule the Windows add dialog uses to
/// mark a link already in its library, so both apps agree on what counts:
/// a `youtu.be` link finds its `youtube.com/watch` or shorts copy, and a
/// tracking parameter changes nothing.
///
/// Two kinds of library entry do not count:
/// - a stretch of a video (its key ends in `#t=start,end`): the whole clip
///   is not on the phone, and playing the stretch is not what the link
///   asked for;
/// - an entry whose file is gone. The library is a scan of the folder, so
///   a deleted file normally drops out by itself, but the scan is only
///   redone when the app returns to the front; a clip removed from the
///   gallery meanwhile would offer a Play that fails.
LocalItem? libraryCopyOf(
  Iterable<LocalItem> library,
  String url, {
  bool Function(String path)? exists,
}) {
  if (!url.startsWith('http')) return null;
  final onDisk = exists ?? (path) => File(path).existsSync();
  for (final item in library) {
    final key = item.canonicalUrl;
    if (key == null || _isStretch(key)) continue;
    if (UrlKit.urlsMatch(key, url) && onDisk(item.path)) return item;
  }
  return null;
}

bool _isStretch(String key) =>
    Uri.tryParse(key)?.fragment.startsWith('t=') ?? false;

/// [libraryCopyOf] asked again only when the link or the library changes:
/// a sheet rebuilds on every tap, and a large library is a long walk.
class LibraryCopyLookup {
  String? _url;
  List<LocalItem>? _library;
  LocalItem? _found;

  LocalItem? find(List<LocalItem> library, String url) {
    if (url == _url && identical(library, _library)) return _found;
    _url = url;
    _library = library;
    return _found = libraryCopyOf(library, url);
  }
}

/// Waits briefly for the library's scan, so a link shared into an app that
/// was not running is checked against the library and not against nothing.
/// Past [wait], or when the folder cannot be read, the link goes on as if
/// the library were empty: a second copy is better than a lost share.
Future<void> libraryScanned(
  WidgetRef ref, {
  Duration wait = const Duration(seconds: 2),
}) async {
  try {
    await ref.read(localMediaProvider.future).timeout(wait);
  } catch (_) {
    // Checked against what is known; see above.
  }
}

/// Plays [item] alone, as a tap on it in the library does: sound in the
/// background, a video in the player, a short portrait clip in reels.
/// Playing it settles [link], the link it was found by, so the add button
/// stops offering to paste a clip the user has.
///
/// Everything is taken from [ref] now and the returned function uses none
/// of it, so it can run after the sheet that asked has closed.
VoidCallback playerFor(
  WidgetRef ref,
  GoRouter router,
  LocalItem item, {
  required String link,
}) {
  final entry = toPlaylistItem(item);
  final handled = ref.read(handledLinksProvider);
  final offered = ref.read(clipboardUrlProvider.notifier);
  final handler = item.isAudio ? ref.read(audioHandlerProvider) : null;
  final request = ref.read(playbackRequestProvider.notifier);
  return () {
    unawaited(handled.add(link));
    if (offered.state case final url? when UrlKit.urlsMatch(url, link)) {
      offered.state = null;
    }
    if (handler != null) {
      unawaited(handler.playItems([entry], startIndex: 0));
      return;
    }
    request.state = PlaybackRequest(items: [entry], startIndex: 0);
    unawaited(router.push(item.isShortForm ? '/reels' : '/player'));
  };
}

/// Said inside the add sheet, under the link: the library already has
/// this clip, named by the title it has there.
class LibraryCopyNotice extends StatelessWidget {
  const LibraryCopyNotice({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final p = VhThemeX.of(context).palette;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(VhSpace.md),
      decoration: BoxDecoration(
        color: p.accentSoft,
        borderRadius: BorderRadius.circular(VhRadius.card),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VhIcon(VhIcons.check, size: 18, color: p.accentInk),
          const SizedBox(width: VhSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.vhl.desktopLinkInLibrary,
                  style: text.bodyMedium!.copyWith(
                    color: p.accentInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall!.copyWith(color: p.ink2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
