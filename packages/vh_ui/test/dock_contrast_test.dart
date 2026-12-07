import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vh_ui/vh_ui.dart';

/// **Guard: the floating bar's translucent surface keeps its text
/// readable over anything behind it.** The bar lets the content show
/// through a blur, so what its text stands on is the card colour laid over
/// whatever scrolls under it. The worst ground, blurred or not, is white at
/// night (light ink loses against it) and black by day. Over that ground
/// the quiet secondary text must still reach WCAG's 4.5:1, and the opacity
/// chosen is the least that does, so the surface stays as see-through as
/// readability allows.
void main() {
  double ratio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  Color over(Color card, double alpha, Color ground) =>
      Color.alphaBlend(card.withValues(alpha: alpha), ground);

  const white = Color(0xFFFFFFFF);
  const black = Color(0xFF000000);

  for (final (name, p, alpha, worst) in [
    ('night', VhPalette.phoneNight, VhDock.glassNight, white),
    ('day', VhPalette.phoneDay, VhDock.glassDay, black),
  ]) {
    group(name, () {
      test('the secondary text reads 4.5:1 over the worst ground', () {
        final surface = over(p.card, alpha, worst);
        expect(ratio(p.ink2, surface), greaterThanOrEqualTo(4.5));
      });

      test('and the opacity is the least that does it', () {
        final thinner = over(p.card, alpha - 0.01, worst);
        expect(ratio(p.ink2, thinner), lessThan(4.5));
      });

      test('the title and the chosen tab\'s name read too', () {
        final surface = over(p.card, alpha, worst);
        expect(ratio(p.ink, surface), greaterThanOrEqualTo(7));
        final capsule = Color.alphaBlend(p.accentSoft, surface);
        expect(ratio(p.accentInk, capsule), greaterThanOrEqualTo(4.5));
      });

      test('the outlined tab icons stand out at 3:1', () {
        final surface = over(p.card, alpha, worst);
        expect(ratio(p.ink3, surface), greaterThanOrEqualTo(3));
      });

      test('nothing is lost over the opposite ground', () {
        final other = worst == white ? black : white;
        final surface = over(p.card, alpha, other);
        expect(ratio(p.ink2, surface), greaterThanOrEqualTo(4.5));
      });

      test('the surface the bar draws is that colour', () {
        expect(VhDock.surface(p), p.card.withValues(alpha: alpha));
        expect(VhDock.surface(p, solid: true), p.card);
      });
    });
  }

  test('the measured figures in the comment hold', () {
    final night = over(VhPalette.phoneNight.card, VhDock.glassNight, white);
    final day = over(VhPalette.phoneDay.card, VhDock.glassDay, black);
    expect(ratio(VhPalette.phoneNight.ink2, night), closeTo(4.55, 0.03));
    expect(ratio(VhPalette.phoneDay.ink2, day), closeTo(4.61, 0.03));
  });
}
