import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/tick_arc.dart';
import '../desktop/desktop_gate.dart';
import '../settings/data_screen.dart';
import 'onboarding_frame.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasPlan = context.store.state.hasAnyData;
    final wide = context.isWide;
    return OnboardingFrame(
      eyebrow: 'Welcome to Obol',
      title: 'Know what’s safe to spend today',
      intro: hasPlan
          ? 'Your existing plan is here. Add your payday and what you have until then, and Obol works out a daily amount.'
          : 'Obol turns your pay into a daily amount you can spend without worrying about bills. Setup takes about a minute.',
      hero: const _ExampleGauge(),
      panel: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your pay, turned into one calm number a day.',
            style: money(34, letterSpacing: -0.8).copyWith(color: c.onHero, height: 1.2),
          ),
          const SizedBox(height: 40),
          const _Example(),
          const SizedBox(height: 40),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lock_outline_rounded, size: 18, color: c.heroMuted),
              const SizedBox(width: Space.s),
              Expanded(
                child: Text(
                  'Everything stays on this device. No account, no tracking.',
                  style: Styles.small.copyWith(color: c.heroMuted),
                ),
              ),
            ],
          ),
        ],
      ),
      primary: PopButton(
        height: 54,
        onPressed: () => context.push('/setup'),
        child: const Text('Get started'),
      ),
      secondary: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () async {
              final restored = await importBackupFlow(context);
              if (restored && context.mounted && context.storeRead.hasCycle) context.go('/home');
            },
            child: const Text('Restore a backup'),
          ),
          if (DesktopGate.fits(context))
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => DesktopScope.read(context)!.showApp(false),
              child: const Text('Just look at my phone’s backup'),
            ),
        ],
      ),
      children: [
        ListGroup(
          flat: true,
          children: [
            for (final (icon, title, text) in [
              (
                Icons.event_available_rounded,
                'Bills first',
                'Rent, loans and other bills due before payday are set aside.',
              ),
              (
                Icons.looks_one_rounded,
                'One number a day',
                'What’s left is spread over the days until you’re paid again.',
              ),
              (
                Icons.autorenew_rounded,
                'Unspent rolls over',
                'Spend less today and tomorrow’s amount goes up.',
              ),
              // On wide screens the navy panel already says this.
              if (!wide)
                (
                  Icons.lock_outline_rounded,
                  'Private',
                  'Everything stays on this device. No account, no tracking.',
                ),
            ])
              _Feature(icon: icon, title: title, text: text),
          ],
        ),
      ],
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.isWide ? 0 : Space.s, vertical: Space.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon, size: 40),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Styles.bodyStrong),
                Text(text, style: Styles.small.copyWith(color: c.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _exampleLabel = 'Example: KSh 2,350 safe to spend today, with rent set aside and payday in 18 days.';

const _exampleTiles = HeroTiles(
  children: [
    HeroTile(label: 'Set aside', value: 'Rent'),
    HeroTile(label: 'Payday', value: 'In 18 days'),
  ],
);

/// The word Example, so nobody takes the sample for their own money.
class _ExampleTag extends StatelessWidget {
  const _ExampleTag();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.xs),
      decoration: BoxDecoration(color: c.heroTile, borderRadius: BorderRadius.circular(Radii.pill)),
      child: Text('Example', style: Styles.small.copyWith(color: c.heroMuted)),
    );
  }
}

/// Home's gauge with sample figures, for the panel on phones.
class _ExampleGauge extends StatelessWidget {
  const _ExampleGauge();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // The ring needs room that very large text does not leave.
    if (context.isLargeText) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ObolBrand(onHero: true),
          SizedBox(height: Space.l),
          _Example(),
        ],
      );
    }
    final short = MediaQuery.sizeOf(context).height < 700;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: Space.xs),
          child: Row(
            children: [
              Expanded(
                child: Align(alignment: AlignmentDirectional.centerStart, child: ObolBrand(onHero: true)),
              ),
              ExcludeSemantics(child: _ExampleTag()),
            ],
          ),
        ),
        const SizedBox(height: Space.s),
        Semantics(
          container: true,
          label: _exampleLabel,
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: short ? 176 : 208,
                child: TickArc(
                  value: 0.7,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Safe to spend today',
                        style: Styles.small.copyWith(fontSize: 14, color: c.heroMuted),
                      ),
                      Text('2,350', style: money(short ? 48 : 60).copyWith(color: c.onHero)),
                      Text('KSh', style: Styles.body.copyWith(color: c.heroMuted)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.s),
              _exampleTiles,
            ],
          ),
        ),
      ],
    );
  }
}

/// The same sample as a plain number and bar, for desktop and large text.
class _Example extends StatelessWidget {
  const _Example();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: _exampleLabel,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Wrap(
            spacing: Space.s,
            runSpacing: Space.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [HeroLabel('Safe to spend today'), _ExampleTag()],
          ),
          const SizedBox(height: Space.s),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text('KSh 2,350', style: Styles.display.copyWith(color: c.onHero)),
          ),
          const SizedBox(height: Space.m),
          ProgressBar(value: 0.7, color: c.onHero, track: c.heroTrack, height: 8),
          const SizedBox(height: Space.l),
          _exampleTiles,
        ],
      ),
    );
  }
}
