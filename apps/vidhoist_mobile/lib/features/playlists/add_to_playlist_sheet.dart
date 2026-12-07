import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_ui/vh_ui.dart';

import '../../di.dart';
import '../downloads_library/local_item.dart';
import 'playlist_dialogs.dart';
import 'playlists_providers.dart';

/// "Add to a playlist": a single item or a multi-selection, with
/// playlist creation from here.
void showAddToPlaylistSheet(
  BuildContext context,
  WidgetRef ref,
  List<LocalItem> items,
) {
  if (items.isEmpty) return;
  showVhSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _AddToPlaylistSheet(items: items),
  );
}

class _AddToPlaylistSheet extends ConsumerWidget {
  const _AddToPlaylistSheet({required this.items});

  final List<LocalItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.vhl;
    final playlists = ref.watch(playlistsProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(VhSpace.pagePad),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VhSectionHeader(
                title: l10n.addToPlaylist,
                trailing: l10n.queueItemsCount(items.length),
              ),
              const SizedBox(height: VhSpace.sm),
              Flexible(
                child: playlists.when(
                  loading: () => const Center(child: VhSpinner()),
                  error: (_, _) => Text(l10n.tryAgain),
                  data: (all) => ListView(
                    shrinkWrap: true,
                    children: [
                      for (final playlist in all) _tile(context, ref, playlist),
                      if (all.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(VhSpace.lg),
                          child: Text(
                            l10n.noPlaylistsMessage,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: VhSpace.sm),
              OutlinedButton.icon(
                onPressed: () => _createAndAdd(context, ref),
                icon: const VhIcon(VhIcons.plus, size: 18),
                label: Text(l10n.newPlaylistAction),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// **An "already added" mark**: the sheet
  /// showed every playlist alike, so there was no way to know where you had
  /// put the clip a moment ago short of opening each one. The store already
  /// prevented duplicates; what was missing was saying so.
  Widget _tile(BuildContext context, WidgetRef ref, SavedPlaylist playlist) {
    final l10n = context.vhl;
    final palette = VhThemeX.of(context).palette;
    final present = {for (final entry in playlist.items) entry.canonicalUrl};
    // The criterion: **all** of the selection is present. Otherwise the tap
    // still has something to add.
    final already = items.every(
      (item) => present.contains(toPlaylistEntry(item).canonicalUrl),
    );
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: VhIcon(
        playlist.pinned ? VhIcons.pinOn : VhIcons.queue,
        color: palette.ink2,
      ),
      title: Text(playlist.name),
      subtitle: Text(
        already
            ? l10n.alreadyInPlaylist
            : l10n.queueItemsCount(playlist.items.length),
      ),
      trailing: already ? VhIcon(VhIcons.check, color: palette.accent) : null,
      onTap: () => _add(context, ref, playlist, already: already),
    );
  }

  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    SavedPlaylist playlist, {
    bool already = false,
  }) async {
    // Taken before the sheet closes: once it has, its `ref` throws and its
    // context is gone, so a write that outlasted the closing animation left
    // the playlists showing their old contents and said nothing.
    final store = ref.read(playlistsStoreProvider);
    final app = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.vhl;
    Navigator.pop(context);
    await store.addItems(playlist.id, [
      for (final item in items) toPlaylistEntry(item),
    ]);
    app
      ..invalidate(playlistsProvider)
      ..invalidate(playlistItemsProvider(playlist.id));
    showVhSnackOn(
      messenger,
      already
          ? l10n.alreadyInPlaylist
          : (items.length == 1
                ? l10n.videoAdded
                : l10n.addedToPlaylistCount(items.length)),
      type: VhSnackType.success,
    );
  }

  Future<void> _createAndAdd(BuildContext context, WidgetRef ref) async {
    final name = await promptPlaylistName(context);
    if (name == null || name.isEmpty) return;
    final playlist = await ref
        .read(playlistsStoreProvider)
        .create(name, items: [for (final item in items) toPlaylistEntry(item)]);
    ref.invalidate(playlistsProvider);
    if (context.mounted) {
      Navigator.pop(context);
      showVhSnack(
        context,
        context.vhl.playlistCreated,
        type: VhSnackType.success,
      );
    }
    // A new playlist can be opened straight from the tab; there is no
    // automatic navigation.
    ref.invalidate(playlistItemsProvider(playlist.id));
  }
}
