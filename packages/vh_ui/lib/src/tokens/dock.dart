import 'dart:ui';

import 'palette.dart';

/// The phone's floating bar: a pill of tabs that floats over the content,
/// grows upward into a card holding the player while something plays, and
/// has the round add button riding above it. Every size it is drawn with,
/// and the tablet's floating player card, which is made of the same parts.
abstract final class VhDock {
  /// The pill's height, and the player row's above it in the card.
  static const double bar = 64;

  /// The card while something plays: the player row over the tabs.
  static const double card = 2 * bar;

  /// Clear of the screen's side edges.
  static const double side = 16;

  /// Above the system's gesture or button bar, so nothing in the floating
  /// bar is ever touched inside the system's own strip.
  static const double lift = 8;

  /// The widest the pill grows. A phone held sideways is far wider than
  /// four tabs need, and stretched across it they drift a hand apart.
  static const double maxWidth = 480;

  /// Space at either end of the tab row, inside the pill.
  static const double rowPad = 6;

  /// The tint behind the chosen tab.
  static const double capsule = 40;
  static const double capsulePad = 12;

  /// Between the chosen tab's icon and its name.
  static const double labelGap = 6;
  static const double labelSize = 13;

  /// The narrowest a tab may be: the smallest comfortable touch target.
  static const double tabMin = 48;

  /// The player's cover in the card, and inside the round item it folds
  /// into, with the round item's progress ring around it.
  static const double coverCard = 40;
  static const double coverRound = 36;
  static const double ring = 48;
  static const double ringStroke = 2.5;
  static const double progress = 2.5;

  /// The cover's distance from the card's start edge, and the round item's.
  static const double coverInset = 12;
  static const double ringInset = 6;

  /// The add button, its distance above the pill or card, and the bubble
  /// that rises from it when a link waits on the clipboard.
  static const double add = 56;
  static const double addGap = 16;
  static const double bubbleGap = 10;
  static const double bubbleMax = 252;

  /// On a tablet the rail holds the tabs, so the card is the player row
  /// alone, [bar] high, centred in the content column and never wider than
  /// the full player's controls spread. This much room is kept free at
  /// each side of it, so the add button stands beside the card at its
  /// height rather than above it: the button then never moves when
  /// playback starts, and the content's last row clears both by the same
  /// margin whatever plays.
  static const double beside = side + add + side;

  /// How long the bubble stays, and how long the player peeks out in
  /// Settings with nothing touched before it folds again.
  static const Duration bubbleTime = Duration(seconds: 4);
  static const Duration peekTime = Duration(seconds: 4);

  /// The blur behind the translucent surface.
  static const double blur = 20;

  /// The text in the bar stays at most this much larger than designed. The
  /// pill's height is fixed, so larger text would spill out of it; the
  /// screen's title already says where you are, and every tab keeps its
  /// full name for a long press and for a screen reader.
  static const double maxTextScale = 1.3;

  /// **How opaque the surface is, the least that keeps its quiet text
  /// readable over anything.** The secondary text ([VhPalette.ink2]) must
  /// reach 4.5:1 over the worst ground that can be behind the bar, blurred
  /// or not: white at night (the light ink loses against a bright cover)
  /// and black by day. With the card colour laid over that ground at
  /// opacity a, the ratio is, worked out with WCAG's formula:
  ///
  ///   night, ink2 #9E9B96 on #121212 over white: a 0.85 gives 4.39,
  ///   a 0.86 gives 4.55, so 0.86. The title reads 10.6:1 and the chosen
  ///   tab's name 5.7:1 on its tint; at the 0.72 first tried the secondary
  ///   text fell to 2.7:1 over white and 4.1:1 over bright covers.
  ///
  ///   day, ink2 #574F49 on white over black: a 0.76 gives 4.49, a 0.77
  ///   gives 4.61, so 0.77. The title reads 9.0:1 and the chosen tab's name
  ///   9.0:1 (its tint is opaque by day).
  ///
  /// `dock_contrast_test` redoes the sums from the palette.
  static const double glassNight = 0.86;
  static const double glassDay = 0.77;

  /// The surface colour: the card at [glassNight] or [glassDay], or solid
  /// when the system asks for higher contrast.
  static Color surface(VhPalette p, {bool solid = false}) => solid
      ? p.card
      : p.card.withValues(alpha: p.night ? glassNight : glassDay);
}
