import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obol/ui/theme/tokens.dart';

double _luminance(Color c) {
  double channel(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final (name, c) in [('light', ObolColors.light), ('dark', ObolColors.dark)]) {
    test('$name theme text pairs meet WCAG AA (4.5:1)', () {
      final pairs = {
        'text/bg': (c.text, c.bg),
        'text/surface': (c.text, c.surface),
        'text/surface2': (c.text, c.surface2),
        'muted/bg': (c.muted, c.bg),
        'muted/surface': (c.muted, c.surface),
        'muted/surface2': (c.muted, c.surface2),
        'onAccent/accent': (c.onAccent, c.accent),
        'danger/bg': (c.danger, c.bg),
        'danger/surface': (c.danger, c.surface),
        'danger/surface2': (c.danger, c.surface2),
        'bg/danger (danger button)': (c.bg, c.danger),
        'onDock/dock': (c.onDock, c.dock),
        'onActive/active': (c.onActive, c.active),
        'onPop/pop': (c.onPop, c.pop),
        'pop/hero (citron on navy)': (c.pop, c.hero),
        'onHero/hero': (c.onHero, c.hero),
        'heroMuted/hero': (c.heroMuted, c.hero),
        'onHero/heroTile': (c.onHero, Color.alphaBlend(c.heroTile, c.hero)),
        'heroMuted/heroTile': (c.heroMuted, Color.alphaBlend(c.heroTile, c.hero)),
        'heroDanger/hero': (c.heroDanger, c.hero),
        'onTint/tint (operator keys)': (c.onTint, c.tint),
        'onTint/surface (list icons)': (c.onTint, c.surface),
        'snackbar': (c.bg, c.text),
        // A panel runs from heroTop to heroMid behind text.
        for (final (where, bg) in [('heroTop', c.heroTop), ('heroMid', c.heroMid)]) ...{
          'onHero/$where': (c.onHero, bg),
          'heroMuted/$where': (c.heroMuted, bg),
          'heroDanger/$where': (c.heroDanger, bg),
          'pop/$where': (c.pop, bg),
          'onHero/heroPill on $where': (c.onHero, Color.alphaBlend(c.heroPill, bg)),
        },
        // Below that only tiles carry text.
        'onHero/heroTile on heroGlow': (c.onHero, Color.alphaBlend(c.heroTile, c.heroGlow)),
        'heroMuted/heroTile on heroGlow': (c.heroMuted, Color.alphaBlend(c.heroTile, c.heroGlow)),
        'heroDanger/heroTile on heroGlow': (c.heroDanger, Color.alphaBlend(c.heroTile, c.heroGlow)),
        'heroTop/onHero (chosen pill)': (c.heroTop, c.onHero),
      };
      final marks = {
        'chart/surface': (c.chart, c.surface),
        'chartPast/surface': (c.chartPast, c.surface),
        for (final (where, bg) in [('heroTop', c.heroTop), ('hero', c.hero)]) ...{
          'heroChart/$where': (c.heroChart, bg),
          'heroChartPast/$where': (c.heroChartPast, bg),
        },
      };
      // Each shade of the day grid stands further from the card than the last.
      final steps = [for (final shade in c.heat) contrast(shade, c.surface)];
      for (var i = 1; i < steps.length; i++) {
        expect(steps[i], greaterThan(steps[i - 1] * 1.15), reason: '$name heat $i');
      }
      for (final MapEntry(:key, value: (a, b)) in marks.entries) {
        expect(contrast(a, b), greaterThanOrEqualTo(3), reason: '$name chart mark $key');
      }
      for (final MapEntry(:key, value: (fg, bg)) in pairs.entries) {
        expect(
          contrast(fg, bg),
          greaterThanOrEqualTo(4.5),
          reason: '$name $key = ${contrast(fg, bg).toStringAsFixed(2)}',
        );
      }
    });
  }
}
