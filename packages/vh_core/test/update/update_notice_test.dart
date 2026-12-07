import 'dart:convert';

import 'package:test/test.dart';
import 'package:vh_core/vh_core.dart';

/// The record behind the "a newer version is out" notification: a version
/// is claimed once, whoever asks and however often, and the record stays
/// with the install it was made on.
void main() {
  late MemoryKeyValueStore store;
  late UpdatePrefs prefs;

  setUp(() {
    store = MemoryKeyValueStore();
    prefs = UpdatePrefs(store: store, mutex: PrefsMutex());
  });

  test('**the guard**: a version is claimed once, however many checks find '
      'it, and a newer one is claimed again', () async {
    expect(await prefs.notifiedVersion(), isNull);
    expect(await prefs.claimNotice('1.3.0'), isTrue);
    expect(await prefs.claimNotice('1.3.0'), isFalse);
    // A new run of the app: the record is in the store, not in memory.
    prefs = UpdatePrefs(store: store, mutex: PrefsMutex());
    expect(await prefs.claimNotice('1.3.0'), isFalse);

    expect(await prefs.claimNotice('1.10.0'), isTrue);
    expect(await prefs.notifiedVersion(), '1.10.0');
  });

  test('**the guard**: two checks finishing together claim it once, not '
      'twice', () async {
    final both = await Future.wait([
      prefs.claimNotice('1.3.0'),
      prefs.claimNotice('1.3.0'),
    ]);
    expect(both.where((claimed) => claimed), hasLength(1));
  });

  test('**the guard**: which version this install was told of stays out of a '
      'backup, and is not restored from one', () async {
    await store.setString('library_sort', 'newest');
    await prefs.claimNotice('1.3.0');
    final service = BackupService(
      store: store,
      mutex: PrefsMutex(),
      variant: 'desktop',
    );
    final exported = await service.exportToString();
    expect(exported, contains('library_sort'));
    expect(exported, isNot(contains(UpdatePrefs.notifiedVersionKey)));

    // A file from elsewhere that carries the record all the same.
    final planted = json.decode(exported) as Map<String, dynamic>;
    (planted['prefs'] as Map<String, dynamic>)[UpdatePrefs.notifiedVersionKey] =
        {'t': 's', 'v': '1.3.0'};
    final fresh = MemoryKeyValueStore();
    await BackupService(
      store: fresh,
      mutex: PrefsMutex(),
      variant: 'phone',
    ).importFromString(json.encode(planted));
    expect(await fresh.getString('library_sort'), 'newest');
    expect(await fresh.getString(UpdatePrefs.notifiedVersionKey), isNull);
    expect(
      await UpdatePrefs(store: fresh, mutex: PrefsMutex()).claimNotice('1.3.0'),
      isTrue,
    );
  });
}
