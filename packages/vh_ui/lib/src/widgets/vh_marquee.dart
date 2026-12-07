import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/bidi.dart';
import '../theme/vh_theme_x.dart';
import '../tokens/tokens.dart';
import 'vh_foreign_text.dart';

/// How a [VhMarquee] moves when its text does not fit.
enum VhMarqueeMode {
  /// One pass after [VhMotion.marqueeOncePause], then at rest at the start,
  /// cut short with an ellipsis: for a line glanced at while doing
  /// something else, where endless motion at the edge of the eye would
  /// pull at it.
  once,

  /// Pass after pass, each after [VhMotion.marqueeRepeatPause] at the
  /// start, with soft edges where the text runs on unseen: for a line the
  /// eye is on.
  repeat,
}

/// **One line of text the app did not write, a title above all, that
/// scrolls across when it is longer than its room**, so the whole of it
/// can be read; when it fits it is plain text.
///
/// It reads in its own direction ([vhForeignLine]): a right-to-left title
/// starts at the right and moves toward it, its hidden end coming in from
/// the left, as Arabic is read. After a pass the start comes round again
/// behind a gap, so a pass ends where it began.
///
/// It keeps still, the text cut short as before, when the system asks for
/// less motion, and while a [VhMarqueeHold] above it says so (a card being
/// dragged, a sheet on its way); held, it waits at the start. A new text
/// starts again from the beginning, and in [VhMarqueeMode.once] earns its
/// pass again. A screen reader reads the text once, whatever moves.
class VhMarquee extends StatefulWidget {
  const VhMarquee(
    this.text, {
    super.key,
    this.style,
    this.mode = VhMarqueeMode.once,
    this.center = false,
  });

  final String text;
  final TextStyle? style;
  final VhMarqueeMode mode;

  /// Centred when it fits; a title that scrolls starts at its own start.
  final bool center;

  /// On the moving line, for tests.
  static const movingKey = ValueKey('marquee-moving');

  @override
  State<VhMarquee> createState() => _VhMarqueeState();
}

/// Holds every [VhMarquee] below it at its start while [held], as while
/// what carries it is being moved: text sliding inside something sliding
/// reads as a smear.
class VhMarqueeHold extends InheritedWidget {
  const VhMarqueeHold({super.key, required this.held, required super.child});

  final bool held;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<VhMarqueeHold>()?.held ??
      false;

  @override
  bool updateShouldNotify(VhMarqueeHold old) => old.held != held;
}

class _VhMarqueeState extends State<VhMarquee>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController(vsync: this)
    ..addStatusListener(_passed);

  /// The rest before the next pass. A timer rather than frames of a
  /// standing line: nothing is drawn again while the title waits.
  Timer? _wait;

  /// One pass: the text's width and the gap after it.
  double _span = 0;
  bool _overflows = false;
  bool _done = false;
  bool _held = false;
  bool _still = false;
  bool _queued = false;

  /// What was measured or shown changed since the pass was started.
  bool _stale = false;

  Duration get _pause => widget.mode == VhMarqueeMode.once
      ? VhMotion.marqueeOncePause
      : VhMotion.marqueeRepeatPause;

  /// A pass ended where it began, its start come round again: one pass is
  /// all a glanced-at line makes, and a repeating one rests again.
  void _passed(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (widget.mode == VhMarqueeMode.once) return setState(() => _done = true);
    _run.value = 0;
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _held = VhMarqueeHold.of(context);
    _still = MediaQuery.disableAnimationsOf(context);
    _queue();
  }

  @override
  void didUpdateWidget(VhMarquee old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text ||
        old.style != widget.style ||
        old.mode != widget.mode) {
      _done = false;
      _stale = true;
      _queue();
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _run.dispose();
    super.dispose();
  }

  /// Starts or stops after the frame, since what decides it is learnt while
  /// laying out.
  void _queue() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (mounted) _sync();
    });
  }

  void _sync() {
    if (_stale) {
      _stale = false;
      _halt();
    }
    final moves = _overflows && !_still && !_held;
    final wanted = moves && (widget.mode == VhMarqueeMode.repeat || !_done);
    if (!wanted) return _halt();
    if (_run.isAnimating || (_wait?.isActive ?? false)) return;
    _run.duration = Duration(
      microseconds: (_span / VhMotion.marqueeSpeed * 1e6).round(),
    );
    _wait = Timer(_pause, () {
      if (mounted) _run.forward(from: 0);
    });
  }

  /// Back to the start, and still.
  void _halt() {
    _wait?.cancel();
    _wait = null;
    if (_run.isAnimating || _run.value != 0) {
      _run.stop();
      _run.value = 0;
    }
  }

  void _measured(bool overflows, double span) {
    if (overflows == _overflows && span == _span) return;
    _overflows = overflows;
    _span = span;
    _stale = true;
    _queue();
  }

  @override
  Widget build(BuildContext context) {
    final (direction, _) = vhForeignLine(context, widget.text);
    final plain = VhForeignText(
      widget.text,
      style: widget.style,
      maxLines: 1,
      center: widget.center,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final style = DefaultTextStyle.of(context).style.merge(widget.style);
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          textDirection: direction,
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final width = painter.width;
        painter.dispose();
        final overflows = width > box.maxWidth + 0.5;
        _measured(overflows, width + VhMotion.marqueeGap);
        if (!overflows || _still) return plain;
        return AnimatedBuilder(
          animation: _run,
          builder: (context, _) {
            final offset = _run.value * _span;
            // At rest a glanced-at line is cut short as before; the line
            // that repeats keeps its soft edge between passes.
            final moving =
                widget.mode == VhMarqueeMode.repeat || _run.isAnimating;
            return Stack(
              children: [
                Opacity(
                  opacity: moving ? 0 : 1,
                  alwaysIncludeSemantics: true,
                  child: plain,
                ),
                if (moving)
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: _line(context, direction, style, offset),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  /// The text and its next start behind the gap, moved [offset] along and
  /// faded where it runs on past the edges.
  Widget _line(
    BuildContext context,
    TextDirection direction,
    TextStyle style,
    double offset,
  ) {
    final rtl = direction == TextDirection.rtl;
    final copy = Text(
      widget.text,
      textDirection: direction,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.visible,
      style: widget.style,
    );
    final ink = VhThemeX.of(context).palette.ink;
    // The fade at the start shows only once the start has moved off.
    final lead = (offset / VhMotion.marqueeFade).clamp(0.0, 1.0);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) {
        final edge = (VhMotion.marqueeFade / bounds.width).clamp(0.0, 0.5);
        return LinearGradient(
          begin: AlignmentDirectional.centerStart.resolve(direction),
          end: AlignmentDirectional.centerEnd.resolve(direction),
          colors: [
            ink.withValues(alpha: 1 - lead),
            ink,
            ink,
            ink.withValues(alpha: 0),
          ],
          stops: [0, edge, 1 - edge, 1],
        ).createShader(bounds);
      },
      child: ClipRect(
        child: OverflowBox(
          minWidth: 0,
          maxWidth: double.infinity,
          alignment: AlignmentDirectional.centerStart.resolve(direction),
          child: Transform.translate(
            key: VhMarquee.movingKey,
            offset: Offset(rtl ? offset : -offset, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              textDirection: direction,
              children: [
                copy,
                const SizedBox(width: VhMotion.marqueeGap),
                copy,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
