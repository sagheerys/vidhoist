import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:vh_ui/vh_ui.dart';
import 'package:video_player/video_player.dart';

import 'vh_caption_blocks.dart';
import 'vh_caption_clock.dart';

export 'vh_caption_blocks.dart' show VhCaptionBlock;
export 'vh_caption_clock.dart';

part 'vh_caption_sentence.dart';

/// One word of a caption line, from the moment it is said.
class VhCaptionWord {
  const VhCaptionWord(this.start, this.text);

  final Duration start;
  final String text;
}

/// A timed line the app hands a player to draw over the picture. This
/// package knows nothing of where it came from (a transcript, in the apps).
class VhCaptionLine {
  const VhCaptionLine({
    required this.start,
    required this.end,
    required this.text,
    this.words,
  });

  final Duration start;
  final Duration end;
  final String text;

  /// When each word is said, where the subtitles tell it; null shows the
  /// line whole.
  final List<VhCaptionWord>? words;
}

/// What sits behind the words: a dark capsule, a faint one, or nothing but
/// a shadow around the letters, which keeps them legible over a bright
/// picture.
enum VhCaptionBackground { solid, faint, none }

/// Captions for the clip on screen: its lines, whether they are shown, how
/// large, and over what. [shown] and [language] belong to the app, which
/// keeps the choices.
class VhCaptions {
  const VhCaptions({
    required this.lines,
    required this.shown,
    this.scale = 1,
    this.background = VhCaptionBackground.solid,
    this.tracks = const {},
    this.language,
    this.onOptions,
  });

  /// The lines shown when no other language is chosen.
  final List<VhCaptionLine> lines;
  final ValueNotifier<bool> shown;
  final double scale;
  final VhCaptionBackground background;

  /// Every language the clip has, by code, in the order the switch walks
  /// them, the first being [lines]. Empty for a clip with one.
  final Map<String, List<VhCaptionLine>> tracks;

  /// The language chosen with the switch, kept by the app from clip to
  /// clip. Null, or a language this clip lacks, shows [lines].
  final ValueNotifier<String?>? language;

  /// Opened by a long press on CC: the app's own choices for the subtitles
  /// (on the phone, their size, their background and the transcript).
  /// Null leaves CC a plain switch.
  final void Function(BuildContext context)? onOptions;

  /// The language on screen, for the switch's label.
  String? get current {
    final chosen = language?.value;
    if (chosen != null && tracks.containsKey(chosen)) return chosen;
    return tracks.isEmpty ? null : tracks.keys.first;
  }

  /// The lines on screen.
  List<VhCaptionLine> get onScreen => tracks[current] ?? lines;

  /// Whether the switch has anything to switch to.
  bool get switchable => language != null && tracks.length > 1;

  /// The next language round the clip's list.
  void nextLanguage() {
    if (!switchable) return;
    final codes = tracks.keys.toList();
    language!.value = codes[(codes.indexOf(current!) + 1) % codes.length];
  }
}

/// The captions over a playing video, above its controls when they show.
///
/// **On time, not half a second late**: the player reports its position
/// about twice a second, so the moment between two reports is worked out
/// from the last one and the speed, and the word lights as it is said.
class VhCaptionsLayer extends StatefulWidget {
  const VhCaptionsLayer({
    super.key,
    this.controller,
    this.clock,
    required this.captions,
    required this.lift,
    this.clearStart = 0,
    this.clearCenter = false,
    this.tapToSwitch = false,
  });

  /// The phones' player; or any [clock], as the Windows app's. One of
  /// the two.
  final VideoPlayerController? controller;
  final VhCaptionClock? clock;
  final VhCaptions captions;

  /// The room kept free at the bottom, for the controls when they show.
  final double lift;

  /// The room kept free at the start edge, for a column of buttons beside
  /// the picture: the shorts' side buttons stand as high as the sentence
  /// does while they show, and a sentence across the whole width ran
  /// under them.
  final double clearStart;

  /// The play button sits in the middle while the controls show: the
  /// sentence keeps below it, in fewer lines, or waits for the controls to
  /// fade where a small player leaves no room between the two.
  final bool clearCenter;

  /// **The sentence itself switches the language**, with the language's
  /// code beside it. For the shorts alone,
  /// which have no CC bar to hold a button; everywhere else the layer lets
  /// every touch through to the player beneath.
  final bool tapToSwitch;

  @override
  State<VhCaptionsLayer> createState() => _VhCaptionsLayerState();
}

class _VhCaptionsLayerState extends State<VhCaptionsLayer>
    with SingleTickerProviderStateMixin {
  late VhCaptionClock _time = _clockOf(widget);
  late List<VhCaptionBlock> _blocks = VhCaptionBlock.group(
    widget.captions.onScreen,
  );
  late final Ticker _ticker = createTicker((_) => _update());
  final _clock = Stopwatch()..start();
  Duration _anchor = Duration.zero;
  Duration _anchoredAt = Duration.zero;
  int _block = -1;
  int _word = -1;

  /// Never runs further than this past the last report: a stall the
  /// player has not reported yet must not race the words ahead.
  static const _reach = Duration(milliseconds: 900);

  /// Half the height of the play button and its seek neighbours, with a
  /// little air.
  static const _centerHalf = 44.0;

  @override
  void initState() {
    super.initState();
    _time.addListener(_onPlayer);
    widget.captions.shown.addListener(_onPlayer);
    widget.captions.language?.addListener(_onLanguage);
    _onPlayer();
  }

  /// Another language: its sentences, from the same moment. Redrawn
  /// whatever [_update] finds, since the old sentence is on screen even
  /// when the new language has nothing at this moment.
  void _onLanguage() {
    setState(() {
      _blocks = VhCaptionBlock.group(widget.captions.onScreen);
      _block = -1;
      _word = -1;
    });
    _update();
  }

  @override
  void didUpdateWidget(VhCaptionsLayer old) {
    super.didUpdateWidget(old);
    if (!identical(old.captions.onScreen, widget.captions.onScreen)) {
      _blocks = VhCaptionBlock.group(widget.captions.onScreen);
    }
    if (old.captions.language != widget.captions.language) {
      old.captions.language?.removeListener(_onLanguage);
      widget.captions.language?.addListener(_onLanguage);
    }
    final time = _clockOf(widget);
    if (time != _time) {
      _time.removeListener(_onPlayer);
      _time = time..addListener(_onPlayer);
    }
    if (old.captions.shown != widget.captions.shown) {
      old.captions.shown.removeListener(_onPlayer);
      widget.captions.shown.addListener(_onPlayer);
    }
    _onPlayer();
  }

  @override
  void dispose() {
    _time.removeListener(_onPlayer);
    widget.captions.shown.removeListener(_onPlayer);
    widget.captions.language?.removeListener(_onLanguage);
    _ticker.dispose();
    super.dispose();
  }

  static VhCaptionClock _clockOf(VhCaptionsLayer layer) =>
      layer.clock ?? VideoCaptionClock(layer.controller!);

  void _onPlayer() {
    _anchor = _time.position;
    _anchoredAt = _clock.elapsed;
    final moving = _time.running && widget.captions.shown.value;
    if (moving && !_ticker.isActive) _ticker.start();
    if (!moving && _ticker.isActive) _ticker.stop();
    _update();
  }

  Duration get _now {
    if (!_time.running) return _anchor;
    final since = _clock.elapsed - _anchoredAt;
    final ahead = since * _time.speed;
    return _anchor + (ahead > _reach ? _reach : ahead);
  }

  void _update() {
    if (!mounted) return;
    final at = _now;
    final block = VhCaptionBlock.indexAt(_blocks, at);
    final word = block < 0 ? -1 : _blocks[block].wordAt(at);
    if (block != _block || word != _word) {
      setState(() {
        _block = block;
        _word = word;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: widget.captions.shown,
    builder: (context, shown, _) => IgnorePointer(
      // Only the sentence takes a touch; the space around it is empty and
      // lets taps reach the player.
      ignoring: !(widget.tapToSwitch && widget.captions.switchable),
      child: LayoutBuilder(
        builder: (context, box) {
          // In step with the picture: larger on a tablet and in full screen.
          final size =
              (box.maxWidth * 0.038).clamp(13.0, 22.0) * widget.captions.scale;
          final line =
              MediaQuery.textScalerOf(context).scale(size) * _Sentence.height;
          var lines = _Sentence.maxLines;
          if (widget.clearCenter) {
            final room =
                box.maxHeight / 2 - _centerHalf - widget.lift - 2 * VhSpace.xs;
            lines = math.min(lines, room ~/ line);
          }
          return AnimatedPadding(
            duration: VhMotion.fast,
            curve: VhMotion.ease,
            padding: EdgeInsetsDirectional.only(
              bottom: widget.lift,
              start: VhSpace.lg + widget.clearStart,
              end: VhSpace.lg,
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: AnimatedSwitcher(
                duration: VhMotion.fast,
                child: !shown || _block < 0 || lines < 1
                    ? const SizedBox.shrink()
                    : _SentenceSwitch(
                        key: ValueKey(_block),
                        captions: widget.captions,
                        enabled: widget.tapToSwitch,
                        size: size,
                        child: _Sentence(
                          key: ValueKey(_block),
                          block: _blocks[_block],
                          word: _word,
                          width: box.maxWidth,
                          size: size,
                          lines: lines,
                          background: widget.captions.background,
                        ),
                      ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
