import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/backup.dart';
import '../../data/desktop_store.dart';
import '../../data/prefs.dart';
import '../../domain/cycle.dart';
import '../../domain/format.dart';
import '../../domain/headlines.dart';
import '../../domain/insights.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../ui/motion.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../onboarding/onboarding_frame.dart';
import 'charts.dart';
import 'desktop_gate.dart';

/// Picks a backup and shows it, or says why it can't.
Future<void> openBackupFlow(BuildContext context) async {
  final desktop = DesktopScope.read(context)!;
  try {
    final file = await desktop.pickFile();
    if (file == null) return;
    final kept = await desktop.open(file);
    if (!kept && context.mounted) {
      showMessage(
        context,
        'This browser has no room to keep the backup. You’ll need to open it again next time.',
      );
    }
  } on InvalidBackupException catch (e) {
    if (context.mounted) showMessage(context, e.message);
  } catch (e) {
    if (context.mounted) showMessage(context, 'The file could not be opened: $e');
  }
}

Future<void> removeBackupFlow(BuildContext context) async {
  final ok = await confirmAction(
    context,
    title: 'Remove this backup?',
    message: 'It is deleted from this browser only. Your phone and the backup file are not touched.',
    confirmLabel: 'Remove',
  );
  if (!ok || !context.mounted) return;
  final removed = await DesktopScope.read(context)!.close();
  if (context.mounted) {
    showMessage(
      context,
      removed ? 'Backup removed from this computer' : 'The backup could not be removed. Try again.',
    );
  }
}

/// `today, 08:40`, `yesterday`, `Tue 10 Nov`.
String backupAge(OpenedBackup backup, String today) {
  final day = formatRelativeDate(backup.asOf, today);
  final date = day == 'Today' || day == 'Yesterday' ? day.toLowerCase() : formatShortDate(backup.asOf);
  return backup.time == null ? date : '$date, ${backup.time}';
}

/// The pages in the side menu. The first is at [overviewPath], the others
/// under it by name.
enum OverviewPage {
  overview('Overview', Icons.space_dashboard_outlined),
  payday('To payday', Icons.trending_down_rounded),
  spending('Spending', Icons.donut_large_rounded),
  trends('Trends', Icons.show_chart_rounded),
  cycles('Pay cycles', Icons.history_rounded);

  const OverviewPage(this.label, this.icon);
  final String label;
  final IconData icon;

  String get path => this == overview ? overviewPath : '$overviewPath/$name';
}

/// The desktop overview: a phone backup, or the data in this browser, to look
/// at. Without either it explains how to get a backup here.
class OverviewScreen extends StatelessWidget {
  const OverviewScreen({super.key, this.page = OverviewPage.overview});
  final OverviewPage page;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final backup = DesktopScope.watch(context)?.backup;
    if (backup == null && !store.hasCycle) return const _OpenFirst();
    final state = backup?.state ?? store.state;
    final today = backup?.asOf ?? store.today;
    final menu = _Menu(page: page, backup: backup);

    return Theme(
      data: _theme(context),
      child: Builder(
        builder: (context) => Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: context.isLargeText ? 280 : 224, child: menu),
              Expanded(
                // A new page starts at the top.
                child: SingleChildScrollView(
                  key: ValueKey(page),
                  primary: true,
                  padding: const EdgeInsets.fromLTRB(0, 20, 20, 48),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1400),
                      child: RiseScope(
                        child: _Content(page: page, state: state, today: today, backup: backup),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Round 44px buttons, between the phone's and the full app's.
  static ThemeData _theme(BuildContext context) {
    final base = Theme.of(context);
    final style = ButtonStyle(
      visualDensity: VisualDensity.standard,
      minimumSize: const WidgetStatePropertyAll(Size(64, 44)),
      shape: const WidgetStatePropertyAll(StadiumBorder()),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 18, vertical: 10)),
      textStyle: WidgetStatePropertyAll(Styles.label.copyWith(fontSize: 14)),
    );
    return base.copyWith(
      filledButtonTheme: FilledButtonThemeData(style: style.merge(base.filledButtonTheme.style)),
      outlinedButtonTheme: OutlinedButtonThemeData(style: style.merge(base.outlinedButtonTheme.style)),
      textButtonTheme: TextButtonThemeData(style: style.merge(base.textButtonTheme.style)),
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({required this.page, required this.backup});
  final OverviewPage page;
  final OpenedBackup? backup;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final backup = this.backup;
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget link(IconData icon, String label, VoidCallback onPressed) => TextButton.icon(
      style: const ButtonStyle(alignment: AlignmentDirectional.centerStart),
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );

    // Scrolls when the window is short.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(Space.s, 4, 0, 0),
            child: Align(alignment: AlignmentDirectional.centerStart, child: ObolBrand()),
          ),
          const SizedBox(height: Space.xl),
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: 'Main navigation',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.xs,
              children: [for (final p in OverviewPage.values) _MenuItem(page: p, selected: p == page)],
            ),
          ),
          Divider(height: 44, indent: Space.m, endIndent: Space.m, color: c.separator),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.l),
            child: Text(
              backup == null
                  ? 'Data in this browser'
                  : 'Phone backup from ${backupAge(backup, context.store.today)}',
              style: Styles.small.copyWith(color: c.muted),
            ),
          ),
          FilledButton(
            onPressed: () => openBackupFlow(context),
            child: Text(backup == null ? 'Open a phone backup' : 'Open a newer backup'),
          ),
          const SizedBox(height: Space.s),
          link(
            dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            dark ? 'Light' : 'Dark',
            () => context.storeRead.setTheme(dark ? ThemePreference.light : ThemePreference.dark),
          ),
          link(
            Icons.open_in_full_rounded,
            'Open the full app',
            () => DesktopScope.read(context)!.showApp(true),
          ),
          if (backup != null)
            link(Icons.delete_outline_rounded, 'Remove backup', () => removeBackupFlow(context)),
        ],
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({required this.page, required this.selected});
  final OverviewPage page;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.surface : Colors.transparent,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => context.go(page.path),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: Space.s),
              child: Row(
                spacing: Space.m,
                children: [
                  Icon(page.icon, size: 19, color: selected ? c.onTint : c.muted),
                  Expanded(child: Text(page.label, style: selected ? Styles.bodyStrong : Styles.body)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.page, required this.state, required this.today, required this.backup});
  final OverviewPage page;
  final AppState state;

  /// The day the figures are for.
  final String today;
  final OpenedBackup? backup;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final payday = state.cycle!.nextPayday;
    final paydayPassed =
        backup != null && today.compareTo(payday) < 0 && context.store.today.compareTo(payday) >= 0;
    final others = OverviewPage.values.skip(1);

    return LayoutBuilder(
      builder: (context, box) {
        // Text beside its chart, or above it when there is less room.
        final beside = box.maxWidth >= 860 && !context.isLargeText;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (paydayPassed)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.l),
                child: ObolCard(
                  child: Text(
                    'You’ve been paid since then. Open a newer backup to see this cycle.',
                    style: Styles.bodyStrong,
                  ),
                ),
              ),
            Rise(0, child: _panel(context, box.maxWidth)),
            if (page == OverviewPage.overview)
              for (final (i, p) in others.indexed) ...[
                if (i > 0) Divider(height: 1, color: c.separator),
                Rise(
                  i + 1,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 44),
                    child: _section(context, p, beside),
                  ),
                ),
              ]
            else
              Padding(
                padding: const EdgeInsets.only(top: Space.xl),
                child: Rise(1, child: _chart(context, page, height: 280)),
              ),
          ],
        );
      },
    );
  }

  /// Keeps `KSh` on the same line as its amount.
  static String _together(String text) => text.replaceAll('KSh ', 'KSh\u00a0');

  Headline _headline(OverviewPage page) => switch (page) {
    OverviewPage.overview => overviewHeadline(state, today),
    OverviewPage.payday => paydayHeadline(state, today),
    OverviewPage.spending => spendingHeadline(state, today),
    OverviewPage.trends => trendsHeadline(state, today),
    OverviewPage.cycles => cyclesHeadline(state, today),
  };

  Widget _panel(BuildContext context, double width) {
    final c = context.colors;
    final headline = _headline(page);
    final first = page == OverviewPage.overview;
    final size = context.isLargeText || width < 760 ? 40.0 : (first ? 60.0 : 48.0);
    final text = Text(
      _together(headline.text),
      style: Styles.body.copyWith(fontSize: 16, color: c.heroMuted),
    );
    return HeroPanel(
      radius: 36,
      glow: first,
      padding: const EdgeInsets.fromLTRB(32, 34, 32, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (first) ...[text, const SizedBox(height: Space.s)],
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: size * (first ? 12 : 15)),
            child: Semantics(
              header: true,
              child: Text(
                _together(headline.title),
                style: geist(
                  size,
                  FontWeight.w600,
                  height: 1.06,
                  letterSpacing: -size * 0.04,
                ).copyWith(color: c.onHero),
              ),
            ),
          ),
          if (first)
            Padding(padding: const EdgeInsets.only(top: 36), child: _figures(context, width))
          else
            Padding(
              padding: const EdgeInsets.only(top: Space.m, bottom: Space.s),
              child: text,
            ),
        ],
      ),
    );
  }

  Widget _figures(BuildContext context, double width) {
    final c = context.colors;
    final a = allowance(state, today);
    final cycle = state.cycle!;
    final day = forecast(state, today)!.day;
    final bills = a.bills.fold(0.0, (n, b) => n + b.amount);
    Widget tile(String label, double amount, String note) => HeroTile(
      radius: 22,
      label: label,
      amount: roundMoney(amount),
      note: note,
      color: amount < 0 ? c.heroDanger : null,
    );
    final tiles = [
      if (!a.expired)
        tile('Safe today', a.safe, a.daily > 0 ? 'of ${formatMoney(a.daily)}' : 'Nothing left to spend'),
      tile('Spent so far', currentSpending(state, today)!.total, 'in ${plural(day, 'day')}'),
      tile(
        cycle.reserveBills ? 'Set aside for bills' : 'Bills before payday',
        bills,
        a.bills.isEmpty
            ? 'No bills to come'
            : cycle.reserveBills
            ? '${plural(a.bills.length, 'bill')} to come'
            : 'Already left out',
      ),
      tile(
        a.expired ? 'Left over' : 'Free until payday',
        a.free,
        a.expired
            ? (today == cycle.nextPayday
                  ? 'Payday is today'
                  : 'Payday was ${formatShortDate(cycle.nextPayday)}')
            : '${plural(a.days, 'day')} to go',
      ),
    ];
    if (width >= 760) return HeroTiles(children: tiles);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s,
      children: [
        for (var i = 0; i < tiles.length; i += 2)
          HeroTiles(children: tiles.sublist(i, math.min(i + 2, tiles.length))),
      ],
    );
  }

  Widget _section(BuildContext context, OverviewPage page, bool beside) {
    final c = context.colors;
    final headline = _headline(page);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            _together(headline.title),
            style: geist(28, FontWeight.w600, height: 1.18, letterSpacing: -0.9),
          ),
        ),
        const SizedBox(height: Space.m),
        Text(
          _together(headline.text),
          style: Styles.body.copyWith(fontSize: 16, height: 1.55, color: c.muted),
        ),
        const SizedBox(height: 20),
        FilledButton(
          style: ButtonStyle(
            backgroundColor: WidgetStatePropertyAll(c.surface),
            foregroundColor: WidgetStatePropertyAll(c.text),
          ),
          onPressed: () => context.go(page.path),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              Flexible(
                child: Text(switch (page) {
                  OverviewPage.payday => 'See the way to payday',
                  OverviewPage.spending => 'See spending',
                  OverviewPage.trends => 'See trends',
                  _ => 'See pay cycles',
                }),
              ),
              const Icon(Icons.arrow_forward_rounded, size: 16),
            ],
          ),
        ),
      ],
    );
    final chart = _chart(context, page);
    if (!beside) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.xl,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s),
            child: words,
          ),
          chart,
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Padding(
            padding: const EdgeInsets.only(left: Space.xl),
            child: words,
          ),
        ),
        const SizedBox(width: 56),
        Expanded(flex: 3, child: chart),
      ],
    );
  }

  Widget _chart(BuildContext context, OverviewPage page, {double height = 200}) {
    if (page == OverviewPage.cycles) {
      return HeroPanel(
        glow: false,
        shadow: false,
        radius: Radii.card,
        padding: const EdgeInsets.fromLTRB(24, 19, 24, 24),
        child: CycleBars(rows: cycleRows(state, today)),
      );
    }
    final f = forecast(state, today)!;
    return Material(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(Radii.card),
      child: Padding(
        padding: const EdgeInsets.all(Space.xl),
        child: switch (page) {
          OverviewPage.payday => BalanceChart(forecast: f, height: height),
          OverviewPage.spending => CategoryBars(totals: categoryTotals(state, today)),
          _ => PaceChart(
            current: currentSpending(state, today)!,
            previous: previousSpending(state),
            day: f.day,
            height: height,
          ),
        },
      ),
    );
  }
}

class _OpenFirst extends StatelessWidget {
  const _OpenFirst();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return OnboardingFrame(
      eyebrow: 'Obol on your computer',
      title: 'Open your phone’s backup',
      intro: 'It takes three steps, and you only look: nothing here changes what’s on your phone.',
      panel: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'See the whole story of your money.',
            style: money(34, letterSpacing: -0.8).copyWith(color: c.onHero, height: 1.2),
          ),
          const SizedBox(height: Space.xl),
          Text(
            'Where it goes, how your spending is changing, whether you’ll make it to payday, and how your pay '
            'cycles compare.',
            style: Styles.body.copyWith(color: c.heroMuted),
          ),
          const SizedBox(height: 40),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lock_outline_rounded, size: 18, color: c.heroMuted),
              const SizedBox(width: Space.s),
              Expanded(
                child: Text(
                  'The backup stays in this browser. It is not uploaded anywhere.',
                  style: Styles.small.copyWith(color: c.heroMuted),
                ),
              ),
            ],
          ),
        ],
      ),
      primary: PopButton(
        height: 54,
        onPressed: () => openBackupFlow(context),
        child: const Text('Open backup'),
      ),
      secondary: TextButton(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: () => DesktopScope.read(context)!.showApp(true),
        child: const Text('Use Obol on this computer instead'),
      ),
      children: [
        for (final (icon, title, text) in const [
          (
            Icons.ios_share_rounded,
            '1. Export it on your phone',
            'In Obol, go to Settings, then Your data, and tap Export a backup.',
          ),
          (
            Icons.send_to_mobile_rounded,
            '2. Send it to this computer',
            'Save it to Drive, or email it to yourself, then download it here.',
          ),
          (
            Icons.folder_open_rounded,
            '3. Open it here',
            'Choose the file that starts with obol-backup. Open a newer one whenever you want fresh numbers.',
          ),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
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
          ),
      ],
    );
  }
}
