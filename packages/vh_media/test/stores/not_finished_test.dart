import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_core/vh_core.dart';
import 'package:vh_media/vh_media.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../playback/fake_player_port.dart';
import '../playback/fake_video_platform.dart';

/// **"Not finished"**: the clips left partway, the latest played first.
/// The rule reuses the store's own thresholds, and every clip it lists
/// must open at its saved place in the player that plays it.
typedef _Clip = ({String key, Duration? length});

_Clip _clip(String key, [Duration? length]) => (key: key, length: length);

List<String> _keys(
  List<_Clip> library,
  Map<String, ResumePoint> points, {
  Duration shortest = Duration.zero,
}) => [
  for (final c in notFinishedOf<_Clip>(
    library,
    points,
    keyOf: (c) => c.key,
    lengthOf: (c) => c.length,
    shortestResumed: (_) => shortest,
  ))
    c.key,
];

ResumePoint _at(int seconds, [DateTime? stamp]) =>
    (position: Duration(seconds: seconds), stamp: stamp);

/// A fake video platform that records where each clip was sought to.
class _SeekingPlatform extends FakeVideoPlatform {
  _SeekingPlatform() : super(size: const Size(1920, 1080));

  final List<Duration> seeks = [];

  @override
  Future<void> seekTo(int playerId, Duration position) async =>
      seeks.add(position);
}

void main() {
  // The video player test needs the platform channels' binding.
  TestWidgetsFlutterBinding.ensureInitialized();
  const minute = Duration(minutes: 1);
  final monday = DateTime.utc(2026, 11, 30, 9);

  group('the rule', () {
    test('a clip started and not finished is listed', () {
      expect(_keys([_clip('a', minute * 20)], {'a': _at(300)}), ['a']);
    });

    test('a clip never played, or played to its end, is not', () {
      expect(_keys([_clip('a', minute * 20)], {}), isEmpty);
      // Within the last stretch: the store clears such a position, and one
      // saved before the length was known is dropped here too.
      expect(_keys([_clip('a', minute * 20)], {'a': _at(1195)}), isEmpty);
    });

    test('a clip barely started is not', () {
      expect(_keys([_clip('a', minute * 20)], {'a': _at(3)}), isEmpty);
    });

    test('a clip of unknown length counts, since nothing says it ended', () {
      expect(_keys([_clip('a')], {'a': _at(300)}), ['a']);
    });

    test('a clip deleted from the library never appears', () {
      expect(
        _keys(
          [_clip('a', minute * 20)],
          {'a': _at(300), 'gone': _at(300, monday)},
        ),
        ['a'],
      );
    });

    test('a clip the player opens from the top is not offered', () {
      expect(
        _keys(
          [_clip('song', minute * 4), _clip('talk', minute * 40)],
          {'song': _at(90), 'talk': _at(600)},
          shortest: const Duration(minutes: 10),
        ),
        ['talk'],
      );
    });

    test('the latest played comes first; unstamped ones follow in library '
        'order', () {
      final library = [
        _clip('old', minute * 20),
        _clip('a', minute * 20),
        _clip('b', minute * 20),
        _clip('older', minute * 20),
      ];
      expect(
        _keys(library, {
          'old': _at(60),
          'a': _at(60, monday),
          'b': _at(60, monday.add(const Duration(hours: 2))),
          'older': _at(60),
        }),
        ['b', 'a', 'old', 'older'],
      );
    });
  });

  group('the store', () {
    late MemoryKeyValueStore store;
    late PrefsMutex mutex;
    late PlaybackPositionStore positions;

    setUp(() {
      store = MemoryKeyValueStore();
      mutex = PrefsMutex();
      positions = PlaybackPositionStore(
        store: store,
        mutex: mutex,
        clock: () => monday,
      );
    });

    test(
      'reads every position with its stamp, and none that was cleared',
      () async {
        await positions.save('a', const Duration(seconds: 42));
        await positions.save('b', const Duration(seconds: 50));
        await positions.save(
          'b',
          const Duration(minutes: 9, seconds: 55),
          duration: const Duration(minutes: 10),
        );
        expect(await positions.readAll(), {
          'a': (position: const Duration(seconds: 42), stamp: monday),
        });
      },
    );

    test('says when any instance writes or clears a position', () async {
      var heard = 0;
      final sub = PlaybackPositionStore.changes.listen((_) => heard++);
      addTearDown(sub.cancel);
      final other = PlaybackPositionStore(store: store, mutex: mutex);
      await positions.save('a', const Duration(seconds: 42));
      await other.clear('a');
      await positions.clearAll();
      await Future<void>.delayed(Duration.zero);
      expect(heard, 3);
    });
  });

  group('opening a listed clip starts from its place', () {
    late MemoryKeyValueStore store;
    late PrefsMutex mutex;

    setUp(() async {
      store = MemoryKeyValueStore();
      mutex = PrefsMutex();
      final positions = PlaybackPositionStore(store: store, mutex: mutex);
      await positions.save('https://x/song', const Duration(seconds: 90));
      await positions.save('https://x/talk', const Duration(minutes: 7));
    });

    PlaylistItem item(String id, Duration length, {bool audio = true}) =>
        PlaylistItem(
          canonicalUrl: 'https://x/$id',
          title: id,
          localPath: '/media/$id.${audio ? 'mp3' : 'mp4'}',
          isAudio: audio,
          duration: length,
        );

    PlaybackSourceResolver resolver() => PlaybackSourceResolver(
      endpoint: ServerStreamEndpoint.none,
      fileExists: (_) => true,
    );

    Future<List<PlaylistItem>> listed(
      List<PlaylistItem> library,
      Duration shortest,
    ) async => notFinishedOf<PlaylistItem>(
      library,
      await PlaybackPositionStore(store: store, mutex: mutex).readAll(),
      keyOf: (i) => i.canonicalUrl,
      lengthOf: (i) => i.duration,
      shortestResumed: (_) => shortest,
    );

    final library = [
      item('song', const Duration(minutes: 4)),
      item('talk', const Duration(minutes: 40)),
    ];

    test('in the Windows player', () async {
      final port = FakePlayerPort();
      final player = VhSessionPlayer(
        port: port,
        resolver: resolver(),
        positions: PlaybackPositionStore(store: store, mutex: mutex),
        prefs: PlaybackPrefs(store: store, mutex: mutex),
        stateStore: AudioStateStore(store: store, mutex: mutex),
        saveInterval: const Duration(hours: 1),
      );
      addTearDown(player.dispose);
      final list = await listed(library, VhSessionPlayer.resumeMinimumLength);
      expect(list, isNotEmpty);
      for (final clip in list) {
        await player.playItems([clip]);
        expect(port.position, const Duration(minutes: 7), reason: clip.title);
      }
    });

    test(
      'in the Windows player, a short video too but no short song',
      () async {
        final positions = PlaybackPositionStore(store: store, mutex: mutex);
        await positions.save('https://x/clip', const Duration(seconds: 70));
        final port = FakePlayerPort();
        final player = VhSessionPlayer(
          port: port,
          resolver: resolver(),
          positions: positions,
          prefs: PlaybackPrefs(store: store, mutex: mutex),
          stateStore: AudioStateStore(store: store, mutex: mutex),
          saveInterval: const Duration(hours: 1),
        );
        addTearDown(player.dispose);
        final clip = item('clip', const Duration(minutes: 3), audio: false);
        final list = notFinishedOf<PlaylistItem>(
          [...library, clip],
          await positions.readAll(),
          keyOf: (i) => i.canonicalUrl,
          lengthOf: (i) => i.duration,
          shortestResumed: (i) =>
              VhSessionPlayer.shortestResumed(isAudio: i.isAudio),
        );
        expect(list.map((i) => i.title), unorderedEquals(['talk', 'clip']));
        const saved = {
          'talk': Duration(minutes: 7),
          'clip': Duration(seconds: 70),
        };
        for (final listed in list) {
          await player.playItems([listed]);
          expect(port.position, saved[listed.title], reason: listed.title);
        }
      },
    );

    test('in the phone audio player', () async {
      final port = FakePlayerPort();
      final handler = VhAudioHandler(
        player: port,
        resolver: resolver(),
        positions: PlaybackPositionStore(store: store, mutex: mutex),
        prefs: PlaybackPrefs(store: store, mutex: mutex),
        stateStore: AudioStateStore(store: store, mutex: mutex),
        saveInterval: const Duration(hours: 1),
        pausedAutoStop: const Duration(hours: 1),
      );
      addTearDown(handler.dispose);
      final list = await listed(library, VhAudioHandler.resumeMinimumLength);
      expect(list, isNotEmpty);
      for (final clip in list) {
        await handler.playItems([clip]);
        expect(port.position, const Duration(minutes: 7), reason: clip.title);
      }
    });

    test('in the phone video player, whatever its length', () async {
      final platform = _SeekingPlatform();
      VideoPlayerPlatform.instance = platform;
      await PlaybackPositionStore(
        store: store,
        mutex: mutex,
      ).save('https://x/clip', const Duration(seconds: 12));
      final session = VhVideoSession(
        resolver: resolver(),
        positions: PlaybackPositionStore(store: store, mutex: mutex),
        prefs: PlaybackPrefs(store: store, mutex: mutex),
        saveInterval: const Duration(hours: 1),
      );
      addTearDown(session.dispose);
      final clip = item('clip', const Duration(seconds: 30), audio: false);
      final list = await listed([clip], Duration.zero);
      expect(list, [clip]);
      await session.open(list);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(platform.seeks, contains(const Duration(seconds: 12)));
    });
  });
}
