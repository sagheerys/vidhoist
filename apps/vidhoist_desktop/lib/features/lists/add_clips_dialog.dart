import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/library.dart';
import 'package:vh_media/vh_media.dart';
import 'package:vh_ui/vh_ui.dart';

import '../../data/library_data.dart';
import '../../data/lists_data.dart';
import '../../shell/desktop_dialog.dart';
import '../../shell/pill.dart';
import '../../shell/shell_metrics.dart';
import '../library/artwork.dart';

/// Chooses clips from the library for one saved list: a search, the kind
/// of clip, and a tick per clip. What the list holds is marked and cannot
/// be ticked; the rest comes back in the order ticked, or null when the
/// dialog is closed without adding. The list's page adds them, so the
/// undo is offered where the result is seen.
Future<List<PlaylistItem>?> showAddClipsDialog(
  BuildContext context,
  String listId,
) => showDesktopDialog<List<PlaylistItem>>(
  context: context,
  builder: (_) => AddClipsDialog(listId: listId),
);

class AddClipsDialog extends ConsumerStatefulWidget {
  const AddClipsDialog({super.key, required this.listId});

  final String listId;

  @override
  ConsumerState<AddClipsDialog> createState() => _AddClipsDialogState();
}

class _AddClipsDialogState extends ConsumerState<AddClipsDialog> {
  String _query = '';
  MediaTypeFilter _type = MediaTypeFilter.all;

  /// Keyed by canonicalUrl, in the order ticked, which is the order they
  /// are added in; ticking one again sends it to the end.
  final _chosen = <String, LibraryItem>{};

  void _toggle(LibraryItem item) => setState(() {
    if (_chosen.remove(item.canonicalUrl) == null) {
      _chosen[item.canonicalUrl] = item;
    }
  });

  @override
  Widget build(BuildContext context) {
    final l = context.vhl;
    final list = (ref.watch(playlistsProvider).valueOrNull ?? const [])
        .where((p) => p.id == widget.listId)
        .firstOrNull;
    final held = {
      for (final entry in list?.items ?? const <PlaylistEntry>[])
        entry.canonicalUrl,
    };
    return AlertDialog(
      // The dialog is as wide as its widest part, and a title asks for its
      // whole length on one line: held to the content's width, a long list
      // name wraps instead of stretching the dialog across the window.
      title: SizedBox(
        width: DesktopShellSize.addDialog,
        child: Text(
          l.playlistAddClipsTo(vhName(list?.name)),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      content: SizedBox(
        width: DesktopShellSize.addDialog,
        // The dialog's column lets this give way in a short window.
        height: MediaQuery.sizeOf(context).height * _heightShare,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VhSearchField(
              hint: l.searchVideos,
              autofocus: true,
              onChanged: (q) => setState(() => _query = q),
            ),
            const SizedBox(height: VhSpace.sm),
            Wrap(
              spacing: VhSpace.xs,
              runSpacing: VhSpace.xs,
              children: [
                for (final (type, label) in [
                  (MediaTypeFilter.all, l.filterAll),
                  (MediaTypeFilter.video, l.filterVideo),
                  (MediaTypeFilter.audio, l.filterAudio),
                  (MediaTypeFilter.shorts, l.shortsFilter),
                ])
                  DesktopPill(
                    label: label,
                    selected: _type == type,
                    onTap: () => setState(() => _type = type),
                  ),
              ],
            ),
            const SizedBox(height: VhSpace.sm),
            Expanded(child: _list(context, held)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton.icon(
          onPressed: _chosen.isEmpty
              ? null
              : () => Navigator.of(context).pop([
                  for (final item in _chosen.values) toPlaylistItem(item),
                ]),
          icon: const VhIcon(VhIcons.plus, size: VhSpace.lg),
          label: Text(l.playlistAddCount(_chosen.length)),
        ),
      ],
    );
  }

  Widget _list(BuildContext context, Set<String> held) {
    final l = context.vhl;
    final asked = ref.watch(libraryItemsProvider);
    final all = asked.valueOrNull;
    Widget note(String title, String message) => Center(
      child: SingleChildScrollView(
        child: VhEmptyFrame(title: title, message: message),
      ),
    );
    if (all == null) {
      return asked.hasError
          ? note(l.failed, l.errorGeneric('${asked.error}'))
          : const Center(child: VhSpinner());
    }
    if (all.isEmpty) {
      return note(l.noVideosFound, l.desktopEmptyLibraryMessage);
    }
    final shown = buildLibraryView(all, type: _type, query: _query);
    if (shown.isEmpty) return note(l.noResults, l.noResultsMessage);
    final order = _chosen.keys.toList();
    return ListView.builder(
      itemCount: shown.length,
      itemBuilder: (context, i) {
        final item = shown[i];
        final there = held.contains(item.canonicalUrl);
        final place = order.indexOf(item.canonicalUrl);
        final chosen = !there && place >= 0;
        return VhMediaCard(
          key: ValueKey('pick-${item.canonicalUrl}'),
          title: item.title,
          subtitle: there
              ? l.alreadyInPlaylist
              : vhMetaLine([
                  item.uploader,
                  if (item.timestamp != null)
                    vhTimeAgo(context, item.timestamp!),
                ]),
          thumbnail: artworkFor(
            ref,
            context,
            item.thumbnail,
            width: _thumbWidth,
            height: _thumbHeight,
          ),
          duration: item.duration == null
              ? null
              : vhFormatDuration(item.duration!),
          favorite: item.favorite,
          audio: item.isAudio,
          selected: chosen,
          onTap: there ? null : () => _toggle(item),
          trailing: VhPickMark(
            order: chosen ? place + 1 : null,
            already: there,
          ),
        );
      },
    );
  }

  /// How much of the window's height the list of clips may take.
  static const double _heightShare = 0.6;

  /// The cover box of a full `VhMediaCard`, for decoding at the size drawn.
  static const double _thumbWidth = 98;
  static const double _thumbHeight = 62;
}
