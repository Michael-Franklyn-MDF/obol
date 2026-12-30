import 'package:material_ui/material_ui.dart';

import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/obol_mark.dart';

/// Layout shared by the welcome screen and setup.
///
/// Phones: a blue panel, then one column, with the main buttons held at the
/// bottom. Setup puts its progress and title on the panel.
/// Wide screens: a navy panel on the left carries the brand and [panel];
/// the content sits in a centred column on the right with its buttons
/// directly under it, so nothing is stranded in a far corner.
class OnboardingFrame extends StatelessWidget {
  const OnboardingFrame({
    super.key,
    required this.panel,
    required this.title,
    required this.children,
    required this.primary,
    this.secondary,
    this.eyebrow,
    this.intro,
    this.hero,
    this.progress,
    this.onBack,
  });

  /// What the navy panel shows under the brand on wide screens.
  final Widget panel;

  /// The headline for the blue panel on phones. During setup, wide screens
  /// show it on a card; before that their navy panel has it.

  final Widget? hero;

  final String title;
  final String? eyebrow;
  final String? intro;

  /// Step progress as (current, total), 1-based.
  final (int, int)? progress;

  final List<Widget> children;
  final Widget primary;
  final Widget? secondary;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    return Scaffold(body: wide ? _wide(context) : _phone(context));
  }

  List<Widget> _header(BuildContext context) {
    final c = context.colors;
    final progress = this.progress;
    return [
      if (onBack != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: BackLink(onPressed: onBack),
        ),
      if (progress != null) ...[
        const SizedBox(height: Space.l),
        StepBar(current: progress.$1, total: progress.$2),
        const SizedBox(height: Space.l),
      ] else
        const SizedBox(height: Space.s),
      if (eyebrow != null) ...[Eyebrow(eyebrow!), const SizedBox(height: Space.xs)],
      Semantics(header: true, child: Text(title, style: Styles.title)),
      if (intro != null) ...[
        const SizedBox(height: Space.s),
        Text(intro!, style: Styles.body.copyWith(color: c.muted)),
      ],
      const SizedBox(height: Space.xl),
    ];
  }

  Widget _phone(BuildContext context) {
    final c = context.colors;
    final progress = this.progress;
    Widget inset(double by, List<Widget> children) => Padding(
      padding: EdgeInsets.symmetric(horizontal: by),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
    final panel = HeroPanel(
      glow: progress == null,
      padding: const EdgeInsets.all(Space.l),
      child: progress == null
          ? hero!
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    PanelBack(onPressed: onBack),
                    const SizedBox(width: Space.l),
                    Expanded(
                      child: StepBar(current: progress.$1, total: progress.$2, onHero: true),
                    ),
                    const SizedBox(width: Space.s),
                  ],
                ),
                const SizedBox(height: Space.l),
                inset(Space.s, [
                  if (eyebrow != null)
                    Text(eyebrow!, style: Styles.small.copyWith(fontSize: 14, color: c.heroMuted)),
                  Semantics(
                    header: true,
                    child: Text(title, style: Styles.title.copyWith(color: c.onHero)),
                  ),
                  if (hero != null) ...[const SizedBox(height: Space.l), hero!],
                  const SizedBox(height: Space.s),
                ]),
              ],
            ),
    );
    return SafeArea(
      child: Align(
        alignment: AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Space.content),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  // Each step starts at its top.
                  key: ValueKey(title),
                  padding: const EdgeInsets.fromLTRB(Space.s, Space.xs, Space.s, Space.xl),
                  children: [
                    panel,
                    const SizedBox(height: Space.xl),
                    if (progress == null) ...[
                      inset(Space.l, [
                        Semantics(header: true, child: Text(title, style: Styles.title)),
                        if (intro != null) ...[
                          const SizedBox(height: Space.s),
                          Text(intro!, style: Styles.body.copyWith(color: c.muted)),
                        ],
                      ]),
                      const SizedBox(height: Space.l),
                    ],
                    inset(Space.s, children),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.l),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    primary,
                    if (secondary != null) ...[const SizedBox(height: Space.s), secondary!],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wide(BuildContext context) {
    final c = context.colors;
    final width = MediaQuery.sizeOf(context).width;
    final panelWidth = (width * 0.4).clamp(340.0, 520.0);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: panelWidth,
          color: c.hero,
          child: SafeArea(
            right: false,
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.all(40),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: (box.maxHeight - 80).clamp(0, double.infinity)),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ObolBrand(onHero: true),
                        const SizedBox(height: 48),
                        const Spacer(),
                        panel,
                        const Spacer(flex: 2),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: SafeArea(
            left: false,
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 40),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: (box.maxHeight - 80).clamp(0, double.infinity)),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ..._header(context),
                          if (hero != null && progress != null) ...[
                            HeroCard(child: hero!),
                            const SizedBox(height: Space.m),
                          ],
                          ...children,
                          const SizedBox(height: Space.xxl),
                          Wrap(
                            alignment: WrapAlignment.end,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: Space.m,
                            runSpacing: Space.s,
                            children: [?secondary, primary],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The Obol name with its coin mark.
class ObolBrand extends StatelessWidget {
  const ObolBrand({super.key, this.onHero = false});
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'Obol',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ObolMark(size: 32, coin: onHero ? c.onHero : c.text),
          const SizedBox(width: Space.xs),
          Text(
            'Obol',
            style: Styles.headline.copyWith(
              fontSize: 20,
              letterSpacing: -0.3,
              color: onHero ? c.onHero : c.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// Setup progress as segments: done and current are filled. The step is also
/// written beside it, so screen readers skip the bar.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.current, required this.total, this.onHero = false});
  final bool onHero;
  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 1; i <= total; i++) ...[
            if (i > 1) const SizedBox(width: 6),
            Expanded(
              child: AnimatedContainer(
                duration: context.reduceMotion ? Duration.zero : motionBase,
                height: 6,
                decoration: BoxDecoration(
                  color: i <= current ? (onHero ? c.pop : c.accent) : (onHero ? c.heroTrack : c.surface2),
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The navy panel's list of setup steps, with the current one lit.
class StepList extends StatelessWidget {
  const StepList({super.key, required this.steps, required this.current});

  /// (title, detail) for each step.
  final List<(String, String)> steps;

  /// 0-based index of the current step.
  final int current;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.l),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < current ? c.pop : (i == current ? c.hero : c.heroTile),
                    border: i == current ? Border.all(color: c.pop, width: 2) : null,
                  ),
                  child: i < current
                      ? Icon(Icons.check_rounded, size: 16, color: c.onPop)
                      : Text(
                          '${i + 1}',
                          style: Styles.label.copyWith(color: i == current ? c.pop : c.heroMuted),
                        ),
                ),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 3),
                      Text(
                        steps[i].$1,
                        style: Styles.bodyStrong.copyWith(color: i == current ? c.onHero : c.heroMuted),
                      ),
                      if (i == current) Text(steps[i].$2, style: Styles.small.copyWith(color: c.heroMuted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
