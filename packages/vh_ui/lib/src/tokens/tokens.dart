import 'package:flutter/widgets.dart';

export 'dock.dart';
export 'palette.dart';
export 'shadows.dart';

/// **Three corners, not nine**: 8 on what is touched
/// or shown small (a thumbnail, a field, a chip, a button), 16 on what
/// floats or gathers (a sheet, a dialog, a settings group, a floating card)
/// and full pills on round controls; 4 on the small badges. Nine near
/// values between 6 and 28 read as "everything medium", one of the marks of
/// a generated screen.
abstract final class VhRadius {
  static const double sheet = 16;
  static const double card = 16;
  static const double cardLg = 16;
  static const double field = 8;
  static const double iconButton = 8;
  static const double thumb = 8;
  static const double chip = 8;
  static const double fab = 16;
  static const double badge = 4;
  static const double pill = 999;
}

/// The spacing scale, taken from the rhythm of the design references: page
/// gutter 18, content gap 13.
abstract final class VhSpace {
  static const double xxs = 4;
  static const double xs = 7;
  static const double sm = 10;
  static const double md = 13;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 26;
  static const double pagePad = 18;
  static const double gap = 13;
}

/// The side rail that replaces the bottom bar from medium width.
abstract final class VhRail {
  /// Wide enough for the longest label in either language under its icon.
  static const double width = 88;
}

/// Motion: the app's single curve.
abstract final class VhMotion {
  static const Curve ease = Cubic(0.32, 0.72, 0, 1);
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration medium = Duration(milliseconds: 320);
  static const Duration slow = Duration(milliseconds: 640);

  // Motion. **Softened on request: "unbalanced, calm it down and make it
  // smoother".**
  //
  // The principle: **quick on the way out, calm on the way in**. Motion is
  // glimpsed, not watched. The app's is a calm editorial identity, not a
  // game interface.
  //
  // The lesson from the first attempt: **distance tires the eye, not
  // duration.** A 14-point card slide and a page slide of 0.22 of the
  // screen width both read as a jump. The values are now roughly half of
  // that, and the work is carried mostly by the fade.

  /// A confident entrance: accelerates, then settles without overshoot.
  static const Curve entrance = Cubic(0.2, 0, 0, 1);

  /// A decisive exit. What is leaving does not deserve attention.
  static const Curve exit = Cubic(0.3, 0, 1, 1);

  /// A small element's pulse: badge, button, chip.
  static const Duration tap = Duration(milliseconds: 160);

  /// Half a breath of a placeholder while the first answer is awaited:
  /// slow enough to read as waiting, not as an alarm.
  static const Duration wait = Duration(milliseconds: 900);

  /// A full screen transition.
  static const Duration page = Duration(milliseconds: 240);

  /// Content appearing inside a screen.
  static const Duration reveal = Duration(milliseconds: 220);

  /// The way back, and anything closing that came up in [medium]: out
  /// faster than it came in.
  static const Duration leave = Duration(milliseconds: 200);

  /// How small the page underneath gets while another is pushed over it,
  /// and the size a dialog grows from.
  static const double recede = 0.96;

  /// Slide offset for an element inside a screen, in points. Small on
  /// purpose.
  static const double slideNudge = 7;

  /// Page slide distance as a fraction of the page width.
  static const double pageSlide = 0.06;

  // How far an element shrinks while pressed. Glimpsed, not watched.

  /// A screen that rises like a sheet from the bottom, such as the audio
  /// page opened from a tablet's player card: at a sheet's pace, longer
  /// than [page] because it travels the full distance. It goes down in
  /// [leave].
  static const Duration sheetPage = medium;

  /// How far an element shrinks while pressed. Glimpsed, not watched.
  static const double pressScale = 0.97;

  /// How far the outgoing icon shrinks when two icons swap.
  static const double iconSwapScale = 0.6;

  /// A downward drag past this distance closes the audio screen, in points.
  static const double dismissDragDistance = 120;

  /// Or a velocity past this, in points per second: a short flick is
  /// enough.
  static const double dismissFlingVelocity = 700;

  // The phone's music player, opening out of the floating card and going
  // back into it (see `VhPlayerSheet`).
  //
  // **A deliberate exception to "glimpsed, not watched".** Everywhere else
  // motion is short and mostly fade. Here the eye is meant to follow the
  // card becoming the player and the player going back into the card, so
  // the player is understood as the card itself, opened, rather than a
  // page that arrived. A fixed curve of the usual length was 78% of the
  // way there in the first 120 ms and read as a jump; these springs take
  // about 210 ms to cover the same share, and a drag hands its speed to
  // them so letting go never changes pace. They are springs, not
  // durations, because the sheet may start anywhere: under a finger, from
  // a stretch, or caught on the way.

  /// A tap on the card: about 36% of the way at 100 ms, 73% at 200, 91% at
  /// 300 and 97% at 400, with no visible carry past the top. A firmer
  /// spring, at 80% by 200 ms, still read as quick.
  static final SpringDescription sheetTapOpen =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 150, ratio: 0.94);

  /// Let go of a drag toward open: a touch less damped, so a hard flick
  /// carries the player a little past the top, which the rubber band
  /// takes up.
  static final SpringDescription sheetReleaseOpen =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 150, ratio: 0.9);

  /// Going back into the card: slightly firmer than opening, quick on the
  /// way out as the rest of the app is, yet still seen.
  static final SpringDescription sheetClose =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 220, ratio: 0.92);

  /// No carry at all, and quicker: under reduced motion, letting go of a
  /// stretch, and settling after the sheet was caught mid-way.
  static final SpringDescription sheetSettle =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 380);

  /// How far each part of the player rises as it comes in, in points:
  /// about three times [slideNudge], enough to be seen as the parts arrive
  /// one after another from the bottom up.
  static const double sheetRise = 22;

  /// The share of the screen's height the open player lifts at most when
  /// pulled further up.
  static const double sheetStretch = 0.12;

  /// The share of the way after which the panel's corners square off.
  static const double sheetSquareFrom = 0.94;

  /// The share of the way within which the card's blur gives way to the
  /// player's opaque ground.
  static const double sheetHandover = 0.15;

  /// Past this share of the way the flying cover gives way to the real
  /// one: under two points short on the tallest phone, so nothing snaps.
  static const double sheetHandoff = 0.999;

  /// Below this the player is not drawn and its tickers rest.
  static const double sheetShown = 0.01;

  /// A slow release opens the player past this share of the way.
  static const double sheetOpenPast = 0.72;

  /// A flick up faster than this opens it, in points per second; a flick
  /// down faster than [sheetCloseFling] closes it.
  static const double sheetOpenFling = 200;
  static const double sheetCloseFling = 150;

  /// The card pulled below its place stops playback past this, in points
  /// of finger travel, or on a flick past [dismissFlingVelocity].
  static const double sheetStopDistance = 70;

  /// The open player follows a downward drag after this much travel, in
  /// points: less than the platform's usual 18, so a quick swipe down is
  /// not taken by a control inside the player first.
  static const double sheetDragSlop = 10;

  // A title longer than its line scrolls across so all of it can be read
  // (see `VhMarquee`).

  /// The scrolling speed, in points per second: slow enough to read a word
  /// as it passes, quick enough that a long title is through in seconds.
  static const double marqueeSpeed = 34;

  /// The rest before a pass. Where a title is glanced at, such as the
  /// floating card, it waits for the eye to arrive and then makes one pass;
  /// where it is looked at, the full player, it rests a little longer at
  /// the start of every pass, so the beginning can always be read.
  static const Duration marqueeOncePause = Duration(milliseconds: 1500);
  static const Duration marqueeRepeatPause = Duration(seconds: 2);

  /// The space between the title's end and its start coming round again,
  /// in points: wide enough that the two never read as one sentence.
  static const double marqueeGap = 40;

  /// How wide the soft fade is at an edge where the title runs on unseen,
  /// in points.
  static const double marqueeFade = 16;

  /// The floating card's one demonstration of the pull that stops
  /// playback, in points of finger travel: it sinks about half of that,
  /// held back as a real pull is, and springs back.
  static const double hintNudge = 18;
  static const Duration hintNudgeDown = Duration(milliseconds: 260);

  /// How long the hint over the card stays when nothing is touched.
  static const Duration hintTime = Duration(seconds: 6);
}

/// The approved typography: Noto Kufi Arabic for headings (700/500) and
/// Tajawal for body text.
abstract final class VhType {
  static const String display = 'NotoKufiArabic';
  static const String body = 'Tajawal';

  /// The fonts live inside the vh_ui package, so every TextStyle has to
  /// pass `package`.
  static const String package = 'vh_ui';

  /// The text font for [language]: Tajawal for the scripts it has, a Noto
  /// face where it lacks letters the language needs (Turkish g-breve and
  /// s-cedilla, Cyrillic, the Persian and Urdu letters, Devanagari).
  /// Falling back glyph by glyph instead would mix two fonts in one word.
  static String bodyFor(String language) => switch (language) {
    'fa' || 'ur' => 'NotoNaskhArabic',
    'tr' || 'ru' => 'NotoSans',
    'hi' => 'NotoSansDevanagari',
    _ => body,
  };

  /// The heading font for [language]: Noto Kufi Arabic carries Latin with
  /// Turkish and the Persian and Urdu letters, but not Cyrillic or
  /// Devanagari.
  static String displayFor(String language) => switch (language) {
    'ru' => 'NotoSans',
    'hi' => 'NotoSansDevanagari',
    _ => display,
  };

  /// For text in another script than the interface's, such as a Russian
  /// title in the Arabic app: the app's own faces rather than whatever the
  /// system has.
  static const List<String> fallback = [
    'NotoSans',
    'NotoNaskhArabic',
    'NotoSansDevanagari',
  ];
}

/// The corner scale a theme is built with.
///
/// The phones keep [VhRadius] exactly. The Windows app steps every corner
/// down: on a large screen at arm's length, Material's soft corners read
/// as a phone app blown up.
class VhCorners {
  const VhCorners({
    required this.sheet,
    required this.card,
    required this.dialog,
    required this.field,
    required this.thumb,
    required this.fab,
    required this.chip,
    required this.iconButton,
    required this.tooltip,
    required this.box,
    required this.button,
  });

  final double sheet;
  final double card;
  final double dialog;
  final double field;
  final double thumb;
  final double fab;
  final double chip;
  final double iconButton;
  final double tooltip;

  /// Checkboxes and count badges.
  final double box;

  /// A filled button with a label.
  final double button;

  static const mobile = VhCorners(
    sheet: VhRadius.sheet,
    card: VhRadius.card,
    dialog: VhRadius.card,
    field: VhRadius.field,
    thumb: VhRadius.thumb,
    fab: VhRadius.fab,
    chip: VhRadius.chip,
    iconButton: VhRadius.iconButton,
    tooltip: 8,
    box: 2,
    button: VhRadius.field,
  );

  /// **Two corners, not nine**: 8 on everything that rests and 12 on what
  /// floats over it (a dialog, a sheet), stepping down as they nest; the
  /// filled actions are full pills. Nine near values between 6 and 20 read
  /// as "everything medium", one of the marks of a generated screen.
  static const desktop = VhCorners(
    sheet: 12,
    card: 8,
    dialog: 12,
    field: 8,
    thumb: 8,
    fab: VhRadius.pill,
    chip: 8,
    iconButton: 8,
    tooltip: 6,
    box: 4,
    button: VhRadius.pill,
  );
}

/// The three type sizes that differ between the phone and the computer.
///
/// A desktop screen is read from further away but with a finer pointer, so
/// body text is a step smaller and secondary text a step larger than on a
/// phone, where it sits a hand's length from the eye.
class VhTypeScale {
  const VhTypeScale({
    required this.headline,
    required this.body,
    required this.secondary,
  });

  /// Screen titles, in the heading font at 700.
  final double headline;

  /// Running text, in the body font at 400.
  final double body;

  /// Captions and metadata under a title.
  final double secondary;

  /// The phones' scale, exactly the sizes they always had.
  static const mobile = VhTypeScale(headline: 24, body: 15, secondary: 11.5);

  /// The Windows app's scale.
  static const desktop = VhTypeScale(headline: 24, body: 14, secondary: 12.5);
}

/// What a screen puts first (design round 2026-11-11): the one number it
/// is about, its one main action, and the paragraph that explains a choice.
/// Used only on the screens drawn around it, so the rest of the app keeps
/// the sizes above.
abstract final class VhEmphasis {
  /// The number a sheet is about: a percent while something downloads.
  static const double figure = 56;

  /// The same inside a card, or where other text shares the line: a version.
  static const double figureInCard = 40;

  /// The main action's height, full width: one shape wherever it appears.
  static const double action = 56;

  /// A paragraph that decides something, a step above [VhTypeScale.secondary]
  /// so it is read rather than skimmed.
  static const double explain = 13;
}

/// Spacing for a pointer rather than a finger: rows a mouse can still hit
/// comfortably at a third less height than a thumb needs.
class VhDensity {
  const VhDensity({
    required this.row,
    required this.icon,
    required this.iconButton,
    required this.gap,
    required this.scrollbar,
    required this.focusRing,
  });

  /// The height of a list or table row.
  final double row;

  /// An icon on its own in a bar or a list: a little larger than the
  /// body text, so a glyph reads at a glance.
  final double icon;

  /// The square an icon button occupies, its hit area included.
  final double iconButton;

  /// The space between neighbouring controls.
  final double gap;

  /// How thick a scrollbar's thumb is: a thin line, not Windows' bar.
  final double scrollbar;

  /// How thick the keyboard focus ring is.
  final double focusRing;

  /// The Windows app. The phones keep their own spacing (`VhSpace`).
  static const desktop = VhDensity(
    row: 36,
    icon: 18,
    iconButton: 32,
    gap: 12,
    scrollbar: 6,
    focusRing: 2,
  );
}

/// **Fixed-width digits** for live counters.
///
/// **A documented trap:** adding `FontFeature.tabularFigures()` on its own
/// does nothing here. Inspecting the font binaries proved that **Tajawal
/// has no `tnum` table** while Noto Kufi Arabic does. A counter drawn in
/// the body font keeps dancing with every passing second, however loudly
/// the feature is requested.
///
/// So counters are drawn in the **heading** font, which actually supports
/// the feature, and only on changing numbers: time, size, speed. Never on
/// prose.
extension VhTabularFigures on TextStyle {
  TextStyle get tabular => copyWith(
    fontFamily: VhType.display,
    package: VhType.package,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

/// **Tracking for a small label, in Latin script only.** Spacing letters
/// apart pulls Arabic's joined letters away from each other (the Arabic
/// "Now playing" read as broken glyphs), so a right-to-left label is set
/// solid.
double vhLabelTracking(BuildContext context, double latin) =>
    Directionality.of(context) == TextDirection.rtl ? 0 : latin;
