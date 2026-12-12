import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/format.dart';
import '../theme/tokens.dart';

/// Money in Lora with tabular figures. Shrinks to fit rather than wrapping.
class MoneyText extends StatelessWidget {
  const MoneyText(this.amount, {super.key, this.style, this.color, this.suffix = '', this.fit = true});

  final double amount;
  final TextStyle? style;
  final Color? color;
  final String suffix;
  final bool fit;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      '${formatMoney(amount)}$suffix',
      maxLines: 1,
      softWrap: false,
      style: (style ?? Styles.display).copyWith(color: color ?? context.colors.text),
    );
    return fit
        ? FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: text)
        : text;
  }
}

/// Small uppercase label above titles and sections.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: Styles.eyebrow.copyWith(color: context.colors.muted));
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.s),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          flex: 3,
          child: Semantics(header: true, child: Text(title, style: Styles.headline)),
        ),
        if (trailing != null) ...[
          const SizedBox(width: Space.m),
          Expanded(
            flex: 2,
            child: Text(
              trailing!,
              textAlign: TextAlign.end,
              style: Styles.small.copyWith(color: context.colors.muted),
            ),
          ),
        ],
      ],
    ),
  );
}

/// A surface card. [soft] uses the tinted surface without a border.
class ObolCard extends StatelessWidget {
  const ObolCard({super.key, required this.child, this.soft = false, this.padding, this.onTap});
  final Widget child;
  final bool soft;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(soft ? context.softRadius : context.cardRadius);
    return Material(
      color: soft ? c.surface2 : c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: soft ? BorderSide.none : BorderSide(color: c.separator),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding ?? const EdgeInsets.all(Space.l), child: child),
      ),
    );
  }
}

/// Rows on one surface with hairlines between them.
class ListGroup extends StatelessWidget {
  const ListGroup({super.key, required this.children, this.empty});
  final List<Widget> children;
  final Widget? empty;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.cardRadius - 2)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: children.isEmpty && empty != null
            ? [Padding(padding: const EdgeInsets.all(Space.l), child: empty)]
            : [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Divider(
                      indent: context.isWide ? Space.m + 2 + 42 : Space.l + 40,
                      endIndent: 0,
                      color: c.separator,
                    ),
                  children[i],
                ],
              ],
      ),
    );
  }
}

/// A tappable row: icon tile, title, detail, and an amount or chevron.
class RowTile extends StatelessWidget {
  const RowTile({
    super.key,
    required this.title,
    this.detail,
    this.icon,
    this.leading,
    this.amount,
    this.amountColor,
    this.amountPrefix = '',
    this.trailing,
    this.onTap,
    this.strike = false,
    this.semanticLabel,
  });

  final String title;
  final String? detail;
  final IconData? icon;

  /// Shown in place of [icon], such as a date badge.
  final Widget? leading;
  final double? amount;
  final Color? amountColor;
  final String amountPrefix;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool strike;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = context.isWide;
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        label: semanticLabel,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: wide ? 48 : 60),
            child: Padding(
              padding: wide
                  ? const EdgeInsets.symmetric(horizontal: Space.m + 2, vertical: Space.s)
                  : const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.m - 2),
              child: Row(
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: Space.m),
                  ] else if (icon != null) ...[
                    IconTile(icon!, size: wide ? 30 : 36),
                    const SizedBox(width: Space.m),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: Styles.bodyStrong.copyWith(
                            decoration: strike ? TextDecoration.lineThrough : null,
                            color: strike ? c.muted : c.text,
                          ),
                        ),
                        if (detail != null && detail!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(detail!, style: Styles.small.copyWith(color: c.muted)),
                        ],
                      ],
                    ),
                  ),
                  if (amount != null) ...[
                    const SizedBox(width: Space.m),
                    Text(
                      '$amountPrefix${formatMoney(amount!)}',
                      style: Styles.bodyStrong.copyWith(
                        color: amountColor ?? (strike ? c.muted : c.text),
                        fontFeatures: const [FontFeature.tabularFigures()],
                        decoration: strike ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ],
                  if (trailing != null) ...[const SizedBox(width: Space.s), trailing!],
                  if (onTap != null && amount == null && trailing == null)
                    Icon(Icons.chevron_right_rounded, color: c.muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.size = 36});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.colors.surface2,
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: Icon(icon, size: size * 0.55, color: context.colors.text),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.message, this.action, this.icon});
  final String title;
  final String message;
  final Widget? action;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => ObolCard(
    soft: true,
    padding: EdgeInsets.all(context.isWide ? Space.l + 2 : Space.xl - 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[IconTile(icon!, size: 40), const SizedBox(height: Space.m)],
        Text(title, style: Styles.headline),
        const SizedBox(height: Space.xs),
        Text(message, style: Styles.body.copyWith(color: context.colors.muted)),
        if (action != null) ...[const SizedBox(height: Space.l), action!],
      ],
    ),
  );
}

/// A rounded bar showing [value] from 0 to 1.
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.value,
    this.semanticLabel,
    this.color,
    this.track,
    this.height = 10,
  });
  final double value;
  final String? semanticLabel;
  final Color? color;
  final Color? track;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = value.isFinite ? value.clamp(0.0, 1.0) : 0.0;
    return Semantics(
      label: semanticLabel,
      value: '${(v * 100).round()}%',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(child: ColoredBox(color: track ?? c.surface)),
              TweenAnimationBuilder<double>(
                tween: Tween(end: v),
                duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 600),
                curve: const Cubic(0.2, 0.7, 0.2, 1),
                builder: (context, w, _) => FractionallySizedBox(
                  widthFactor: w,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color ?? c.accent,
                      borderRadius: BorderRadius.circular(height / 2),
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
}

/// A page with a back button, eyebrow, title, scrolling content and
/// actions pinned at the bottom (thumb reach).
class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.title,
    this.eyebrow,
    required this.children,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
    this.trailing,
    this.bottomPadding = Space.xl,
  });

  final String title;
  final String? eyebrow;
  final List<Widget> children;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;
  final Widget? trailing;

  /// Space under the last item, such as room for the phone dock.
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    final hPad = wide ? Space.xxl : Space.xl;
    // Keep the readable column at Space.content once padding is taken off.
    final maxWidth = Space.content + 2 * (hPad - Space.xl);
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: wide ? AlignmentDirectional.topStart : AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(hPad, wide ? Space.l : Space.s, hPad, bottomPadding),
                    children: [
                      // On desktop a page reached from the sidebar has nothing
                      // to go back to, so it shows no Back link.
                      if (showBack && (!wide || onBack != null || context.canPop()))
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: BackLink(onPressed: onBack),
                        )
                      else
                        SizedBox(height: wide ? Space.s : Space.xl),
                      // On desktop the toolbar may already name this page.
                      if (wide && ToolbarTitle.of(context) == title) ...[
                        if (trailing != null)
                          Align(alignment: AlignmentDirectional.centerEnd, child: trailing),
                        const SizedBox(height: Space.s),
                      ] else ...[
                        const SizedBox(height: Space.s),
                        PageTitle(title: title, eyebrow: eyebrow, trailing: trailing),
                        const SizedBox(height: Space.xl - 4),
                      ],
                      ...children,
                    ],
                  ),
                ),
                if (actions.isNotEmpty && wide)
                  // Desktop: a compact footer, primary action on the right.
                  Padding(
                    padding: EdgeInsets.fromLTRB(hPad, Space.m, hPad, Space.l),
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: Space.s,
                        runSpacing: Space.s,
                        children: actions.reversed.toList(),
                      ),
                    ),
                  )
                else if (actions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Space.xl, Space.s, Space.xl, Space.l),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < actions.length; i++) ...[
                          if (i > 0) const SizedBox(height: Space.s),
                          actions[i],
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PageTitle extends StatelessWidget {
  const PageTitle({super.key, required this.title, this.eyebrow, this.trailing});
  final String title;
  final String? eyebrow;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (eyebrow != null) ...[Eyebrow(eyebrow!), const SizedBox(height: Space.xs)],
            Semantics(header: true, child: Text(title, style: Styles.title)),
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

class BackLink extends StatelessWidget {
  const BackLink({super.key, this.onPressed, this.label = 'Back'});
  final VoidCallback? onPressed;
  final String label;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    style: TextButton.styleFrom(padding: const EdgeInsets.only(left: 4, right: 12)),
    onPressed: onPressed ?? () => context.canPop() ? context.pop() : context.go('/home'),
    icon: const Icon(Icons.arrow_back_rounded, size: 20),
    label: Text(label, style: Styles.bodyStrong),
  );
}

/// A row of label and value used in breakdowns.
class ValueLine extends StatelessWidget {
  const ValueLine(this.label, this.value, {super.key, this.strong = false, this.color});
  final String label;
  final double value;
  final bool strong;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Space.s),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: (strong ? Styles.bodyStrong : Styles.body).copyWith(
              color: strong ? context.colors.text : context.colors.muted,
            ),
          ),
        ),
        Text(
          formatMoney(value),
          style: Styles.bodyStrong.copyWith(
            color: color ?? context.colors.text,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class DangerButton extends StatelessWidget {
  const DangerButton({super.key, required this.onPressed, required this.child, this.filled = false});
  final VoidCallback? onPressed;
  final Widget child;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return filled
        ? FilledButton(
            style: FilledButton.styleFrom(backgroundColor: c.danger, foregroundColor: c.bg),
            onPressed: onPressed,
            child: child,
          )
        : OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: c.danger),
            onPressed: onPressed,
            child: child,
          );
  }
}

/// Asks before a destructive or irreversible action. Returns true to proceed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool destructive = true,
}) async {
  final c = context.colors;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(cancelLabel)),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: destructive ? c.danger : c.text),
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Shows a short message with an optional Undo action.
void showMessage(BuildContext context, String message, {VoidCallback? onUndo}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: Duration(seconds: onUndo == null ? 3 : 6),
      action: onUndo == null ? null : SnackBarAction(label: 'Undo', onPressed: onUndo),
    ),
  );
}

/// Opens a scrollable bottom sheet with a title, sized to its content.
Future<T?> showObolSheet<T>(
  BuildContext context, {
  required String title,
  String? eyebrow,
  required WidgetBuilder builder,
}) {
  Widget body(BuildContext context, EdgeInsets padding) => SingleChildScrollView(
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PageTitle(title: title, eyebrow: eyebrow),
        const SizedBox(height: Space.l),
        Builder(builder: builder),
      ],
    ),
  );

  // Desktop: a centred dialog, as a Mac app would show a sheet.
  if (context.isWide) {
    return showDialog<T>(
      context: context,
      useRootNavigator: true,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(Space.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: body(context, const EdgeInsets.all(Space.xl)),
        ),
      ),
    );
  }

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: body(context, const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xl)),
    ),
  );
}

/// The citron button for the main action on a screen: navy text on citron.
class PopButton extends StatelessWidget {
  const PopButton({super.key, required this.onPressed, required this.child, this.icon, this.height = 52});
  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = FilledButton.styleFrom(
      backgroundColor: c.pop,
      foregroundColor: c.onPop,
      minimumSize: Size(48, height),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.softRadius)),
      textStyle: Styles.bodyStrong,
    );
    return icon == null
        ? FilledButton(style: style, onPressed: onPressed, child: child)
        : FilledButton.icon(style: style, onPressed: onPressed, icon: icon, label: child);
  }
}

/// A navy card that carries the headline number on Home and Plan.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(context.isWide ? Radii.desktopCard + 4 : 28);
    return Material(
      color: context.colors.hero,
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(22), child: child),
      ),
    );
  }
}

/// A small label inside a hero card, with a citron dot.
class HeroLabel extends StatelessWidget {
  const HeroLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: c.pop, shape: BoxShape.circle),
        ),
        const SizedBox(width: Space.s),
        Flexible(
          child: Text(text, style: Styles.label.copyWith(color: c.heroMuted)),
        ),
      ],
    );
  }
}

/// A tile inside a hero card: a muted label over a strong value.
class HeroTile extends StatelessWidget {
  const HeroTile({super.key, required this.label, required this.value, this.valueColor});
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: Space.m),
      decoration: BoxDecoration(color: c.heroTile, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Styles.small.copyWith(color: c.heroMuted)),
          const SizedBox(height: 2),
          Text(value, style: Styles.bodyStrong.copyWith(color: valueColor ?? c.onHero)),
        ],
      ),
    );
  }
}

/// A white tile with a small label and a Lora amount.
class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.label, required this.amount, this.color, this.onTap});
  final String label;
  final double amount;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.isWide ? Radii.desktopCard : 18),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Styles.small.copyWith(color: c.muted)),
              const SizedBox(height: Space.xs),
              MoneyText(amount, style: lora(22), color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// A date shown as a small block: weekday over day number.
class DateBadge extends StatelessWidget {
  const DateBadge({super.key, required this.weekday, required this.day, this.alert = false});
  final String weekday;
  final int day;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = alert ? c.danger : c.text;
    return ExcludeSemantics(
      child: Container(
        width: 42,
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(12)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                weekday.toUpperCase(),
                style: Styles.eyebrow.copyWith(fontSize: 10, color: alert ? c.danger : c.muted),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('$day', style: Styles.headline.copyWith(color: fg, height: 1.15)),
            ),
          ],
        ),
      ),
    );
  }
}
