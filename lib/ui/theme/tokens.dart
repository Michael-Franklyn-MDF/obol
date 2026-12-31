import 'package:material_ui/material_ui.dart';

/// Fixed brand colours, the same in both themes: the logo and the splash.
/// Everything else uses [ObolColors]. The native launch screens and
/// `web/index.html` repeat the navy.
abstract final class Brand {
  static const navy = Color(0xFF102C46);
  static const paper = Color(0xFFF2F5F7);
  static const citron = Color(0xFFD4F05A);
  static const mist = Color(0xFFADBECC);
}

/// Obol colour roles (round 3 of the design), light and dark.
@immutable
class ObolColors extends ThemeExtension<ObolColors> {
  const ObolColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.text,
    required this.muted,
    required this.separator,
    required this.accent,
    required this.onAccent,
    required this.danger,
    required this.tint,
    required this.onTint,
    required this.dock,
    required this.onDock,
    required this.active,
    required this.onActive,
    required this.pop,
    required this.onPop,
    required this.hero,
    required this.heroTop,
    required this.heroMid,
    required this.heroGlow,
    required this.heroShadow,
    required this.onHero,
    required this.heroMuted,
    required this.heroTile,
    required this.heroPill,
    required this.heroTrack,
    required this.heroDanger,
    required this.chart,
    required this.chartPast,
    required this.heat,
    required this.heroChart,
    required this.heroChartPast,
  });

  static const light = ObolColors(
    bg: Color(0xFFEAEEF4),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFD9E1EC),
    text: Color(0xFF0A2349),
    muted: Color(0xFF4A5870),
    separator: Color(0xFFD9E1EC),
    accent: Color(0xFF0F3873),
    onAccent: Color(0xFFFFFFFF),
    danger: Color(0xFFB42525),
    tint: Color(0xFFD6E2F1),
    onTint: Color(0xFF1D57A8),
    dock: Color(0xFFFFFFFF),
    onDock: Color(0xFF4A5870),
    active: Color(0xFF0F3873),
    onActive: Color(0xFFFFFFFF),
    pop: Color(0xFFD4F05A),
    onPop: Color(0xFF0A2349),
    hero: Color(0xFF0F3873),
    heroTop: Color(0xFF0A2349),
    heroMid: Color(0xFF205AAC),
    heroGlow: Color(0xFF4C93E6),
    heroShadow: Color(0x00000000),
    onHero: Color(0xFFFFFFFF),
    heroMuted: Color(0xFFDCE9F9),
    heroTile: Color(0x8C061838),
    heroPill: Color(0x1AFFFFFF),
    heroTrack: Color(0x47FFFFFF),
    heroDanger: Color(0xFFFFCFC9),
    chart: Color(0xFF1D57A8),
    chartPast: Color(0xFF8292AB),
    heat: [Color(0xFFE3EBF5), Color(0xFFBBD0EA), Color(0xFF7FA8DA), Color(0xFF3F76BE), Color(0xFF12407F)],
    heroChart: Color(0xFF9CCBFF),
    heroChartPast: Color(0xFF7488A6),
  );

  static const dark = ObolColors(
    bg: Color(0xFF121315),
    surface: Color(0xFF232528),
    surface2: Color(0xFF33373D),
    text: Color(0xFFFFFFFF),
    muted: Color(0xFFB4B8BF),
    separator: Color(0xFF33373D),
    accent: Color(0xFFD4F05A),
    onAccent: Color(0xFF0A2349),
    danger: Color(0xFFFFB4AB),
    tint: Color(0xFF17335C),
    onTint: Color(0xFFA9D2FF),
    dock: Color(0xFF232528),
    onDock: Color(0xFFB4B8BF),
    active: Color(0xFF3B3F45),
    onActive: Color(0xFFFFFFFF),
    pop: Color(0xFFD4F05A),
    onPop: Color(0xFF0A2349),
    hero: Color(0xFF0D3061),
    heroTop: Color(0xFF0A1F3F),
    heroMid: Color(0xFF1E57A8),
    heroGlow: Color(0xFF3F86DB),
    heroShadow: Color(0x5C2F74CC),
    onHero: Color(0xFFFFFFFF),
    heroMuted: Color(0xFFDCE9F9),
    heroTile: Color(0x8C061838),
    heroPill: Color(0x1AFFFFFF),
    heroTrack: Color(0x47FFFFFF),
    heroDanger: Color(0xFFFFCFC9),
    chart: Color(0xFF6FA8F0),
    chartPast: Color(0xFF7D858F),
    heat: [Color(0xFF2E3238), Color(0xFF23426B), Color(0xFF2F62A3), Color(0xFF5590DA), Color(0xFFA9D2FF)],
    heroChart: Color(0xFF9CCBFF),
    heroChartPast: Color(0xFF7488A6),
  );

  final Color bg;
  final Color surface;
  final Color surface2;
  final Color text;
  final Color muted;
  final Color separator;
  final Color accent;
  final Color onAccent;
  final Color danger;

  /// Tinted keys, and [onTint] for the icons in lists.
  final Color tint;
  final Color onTint;

  /// The bar of tabs on phones.
  final Color dock;
  final Color onDock;
  final Color active;
  final Color onActive;

  /// The citron pop: primary actions and highlights, with [onPop] on it.
  final Color pop;
  final Color onPop;

  /// The blue panels: [hero] where one flat colour is needed, otherwise
  /// [heroTop] deepening to [heroMid]. Text is safe on all of those.
  final Color hero;
  final Color heroTop;
  final Color heroMid;

  /// The bright lower edge of a panel. Too light for text: put a tile on it.
  final Color heroGlow;

  /// The light a panel throws on the page behind it (dark theme).
  final Color heroShadow;
  final Color onHero;
  final Color heroMuted;

  /// Dark see-through tiles, pale see-through buttons and the unlit part of
  /// a gauge, all on a panel.
  final Color heroTile;
  final Color heroPill;
  final Color heroTrack;

  /// Negative amounts on a hero card.
  final Color heroDanger;

  /// Chart marks on [surface]: this cycle, and the last one behind it.
  final Color chart;
  final Color chartPast;

  /// Shades for one day's spending, from nothing to a lot.
  final List<Color> heat;

  /// Chart marks on a panel, beside [pop].
  final Color heroChart;
  final Color heroChartPast;

  @override
  ObolColors copyWith() => this;

  @override
  ObolColors lerp(ObolColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return ObolColors(
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      surface2: l(surface2, other.surface2),
      text: l(text, other.text),
      muted: l(muted, other.muted),
      separator: l(separator, other.separator),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      danger: l(danger, other.danger),
      tint: l(tint, other.tint),
      onTint: l(onTint, other.onTint),
      dock: l(dock, other.dock),
      onDock: l(onDock, other.onDock),
      active: l(active, other.active),
      onActive: l(onActive, other.onActive),
      pop: l(pop, other.pop),
      onPop: l(onPop, other.onPop),
      hero: l(hero, other.hero),
      heroTop: l(heroTop, other.heroTop),
      heroMid: l(heroMid, other.heroMid),
      heroGlow: l(heroGlow, other.heroGlow),
      heroShadow: l(heroShadow, other.heroShadow),
      onHero: l(onHero, other.onHero),
      heroMuted: l(heroMuted, other.heroMuted),
      heroTile: l(heroTile, other.heroTile),
      heroPill: l(heroPill, other.heroPill),
      heroTrack: l(heroTrack, other.heroTrack),
      heroDanger: l(heroDanger, other.heroDanger),
      chart: l(chart, other.chart),
      chartPast: l(chartPast, other.chartPast),
      heat: [for (final (i, shade) in heat.indexed) l(shade, other.heat[i])],
      heroChart: l(heroChart, other.heroChart),
      heroChartPast: l(heroChartPast, other.heroChartPast),
    );
  }
}

/// The title the desktop toolbar is showing, so a page can leave out a
/// heading that would only repeat it. Absent on phones.
class ToolbarTitle extends InheritedWidget {
  const ToolbarTitle({super.key, required this.title, required super.child});
  final String title;

  static String? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ToolbarTitle>()?.title;

  @override
  bool updateShouldNotify(ToolbarTitle oldWidget) => title != oldWidget.title;
}

/// Spacing (4px grid), radii and sizes.
abstract final class Space {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// Readable column width on phones and tablets.
  static const content = 560.0;

  /// Wide layouts switch to a navigation rail and two panes from here.
  static const wide = 840.0;
}

abstract final class Radii {
  static const card = 28.0;
  static const soft = 22.0;
  static const hero = 40.0;
  static const pill = 999.0;

  /// Desktop (wide) corners, closer to macOS controls and grouped lists.
  static const desktopCard = 12.0;
  static const desktopHero = 20.0;
  static const desktopSoft = 10.0;
  static const desktopControl = 8.0;
}

const motionBase = Duration(milliseconds: 250);

TextStyle geist(double size, FontWeight weight, {double height = 1.4, double letterSpacing = 0}) => TextStyle(
  fontFamily: 'Geist',
  fontSize: size,
  fontWeight: weight,
  fontVariations: [FontVariation.weight(weight.value.toDouble())],
  height: height,
  letterSpacing: letterSpacing,
);

/// Amounts: figures of equal width, so they line up and count smoothly.
TextStyle money(double size, {FontWeight weight = FontWeight.w600, double? letterSpacing}) => geist(
  size,
  weight,
  height: 1.12,
  letterSpacing: letterSpacing ?? -size * 0.03,
).copyWith(fontFeatures: const [FontFeature.tabularFigures(), FontFeature.liningFigures()]);

/// Named text styles. Money uses tabular figures.
abstract final class Styles {
  static final hero = money(72);
  static final display = money(44);
  static final displaySmall = money(28);
  static final title = geist(26, FontWeight.w600, height: 1.28, letterSpacing: -0.8);
  static final headline = geist(17, FontWeight.w600, height: 1.35);
  static final body = geist(15, FontWeight.w400, height: 1.45);
  static final bodyStrong = geist(15, FontWeight.w600, height: 1.4);
  static final small = geist(13, FontWeight.w400, height: 1.4);
  static final label = geist(13, FontWeight.w600, height: 1.35);
  static final eyebrow = geist(12, FontWeight.w600, height: 1.3, letterSpacing: 0.6);
  static final key = geist(27, FontWeight.w500, height: 1.1);
}

extension ObolTheme on BuildContext {
  ObolColors get colors => Theme.of(this).extension<ObolColors>()!;
  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;

  /// Text large enough that things side by side must stack.
  bool get isLargeText => MediaQuery.textScalerOf(this).scale(1) > 1.3;
  bool get isWide => MediaQuery.sizeOf(this).width >= Space.wide;

  /// Wide enough for two columns at this text size.
  bool get fitsColumns => MediaQuery.sizeOf(this).width >= MediaQuery.textScalerOf(this).scale(Space.wide);

  /// Card and tile corners: softer on phones, tighter Mac-style on desktop.
  double get cardRadius => isWide ? Radii.desktopCard : Radii.card;
  double get softRadius => isWide ? Radii.desktopSoft : Radii.soft;
}
