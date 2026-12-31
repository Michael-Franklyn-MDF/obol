/// Pieces shared by the pages of the desktop overview.
library;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/headlines.dart';
import '../../ui/theme/tokens.dart';
import 'desktop_gate.dart';

/// Keeps `KSh` on the same line as its amount.
String keepTogether(String text) => text.replaceAll('KSh ', 'KSh\u00a0');

/// The sentence that opens a page, with a line or two under it.
class PageHeading extends StatelessWidget {
  const PageHeading(this.headline, {super.key, this.live = false});
  final Headline headline;

  /// Set where the sentence changes while the page is used: it is read out
  /// again, and keeps room for two lines so nothing below it jumps.
  final bool live;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size = context.isLargeText || MediaQuery.sizeOf(context).width < 1000 ? 36.0 : 48.0;
    final title = geist(size, FontWeight.w600, height: 1.1, letterSpacing: -size * 0.04);
    final body = Styles.body.copyWith(fontSize: 17, height: 1.5, color: c.muted);
    Widget words(String first, String second) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(first, style: title)),
        const SizedBox(height: Space.m),
        Text(second, style: body),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.xl, 18, Space.xl, 32),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Stack(
            children: [
              if (live)
                ExcludeSemantics(child: Visibility.maintain(visible: false, child: words('\n', '\n'))),
              Semantics(
                container: true,
                liveRegion: live,
                child: words(keepTogether(headline.title), keepTogether(headline.text)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A white card for a chart or a table.
class PageCard extends StatelessWidget {
  const PageCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surface,
    borderRadius: BorderRadius.circular(Radii.card),
    child: Padding(padding: const EdgeInsets.all(Space.xl), child: child),
  );
}

/// A button's words with an arrow after them.
class ArrowLabel extends StatelessWidget {
  const ArrowLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 10,
    children: [
      Flexible(child: Text(text)),
      const Icon(Icons.arrow_forward_rounded, size: 16),
    ],
  );
}

/// Ends a page by leading to the next one in the menu.
class NextPage extends StatelessWidget {
  const NextPage({super.key, required this.after});
  final OverviewPage after;

  @override
  Widget build(BuildContext context) {
    final (text, label) = switch (after) {
      OverviewPage.overview ||
      OverviewPage.payday => ('That’s where you’re heading. Next, what you’ve spent it on.', 'Where it goes'),
      OverviewPage.spending => ('That’s where it went. Next, how it’s changing.', 'What’s changing'),
      OverviewPage.trends => ('That’s this cycle. Next, how it compares with the others.', 'Past pay cycles'),
      OverviewPage.cycles => ('That’s the whole story for today.', 'Back to the start'),
    };
    final next = OverviewPage.values[(after.index + 1) % OverviewPage.values.length];
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.xl, 28, Space.xl, 0),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Space.xl,
        runSpacing: Space.m,
        children: [
          Text(text, style: Styles.body.copyWith(color: context.colors.muted)),
          FilledButton(onPressed: () => context.go(next.path), child: ArrowLabel(label)),
        ],
      ),
    );
  }
}

/// Names a card, with a short note on the other side.
class CardTitle extends StatelessWidget {
  const CardTitle(this.title, {super.key, this.note});
  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: Space.m,
    children: [
      Semantics(header: true, child: Text(title, style: Styles.headline)),
      if (note != null) Text(note!, style: Styles.small.copyWith(color: context.colors.muted)),
    ],
  );
}

/// Two cards side by side at the same height, or stacked when there is less
/// room.
class CardPair extends StatelessWidget {
  const CardPair(this.first, this.second, {super.key, required this.flex});
  final Widget first;
  final Widget second;
  final (int, int) flex;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < 860 || context.isLargeText) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.m,
          children: [first, second],
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.m,
          children: [
            Expanded(flex: flex.$1, child: first),
            Expanded(flex: flex.$2, child: second),
          ],
        ),
      );
    },
  );
}
