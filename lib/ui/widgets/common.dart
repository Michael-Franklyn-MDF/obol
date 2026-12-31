import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/format.dart';
import '../motion.dart';
import '../splash_scope.dart';
import '../theme/tokens.dart';

/// An amount as text, with a smaller, lighter `KSh` before the figures.
TextSpan moneySpan(
  double amount,
  TextStyle style, {
  String prefix = '',
  Color? symbolColor,
  bool show = false,
}) {
  final size = style.fontSize ?? 15;
  return TextSpan(
    style: style,
    children: [
      if (prefix.isNotEmpty) TextSpan(text: prefix),
      TextSpan(
        text: 'KSh ',
        style: TextStyle(
          color: symbolColor,
          fontSize: size > 20 ? size * 0.55 : size * 0.87,
          fontWeight: FontWeight.w400,
          fontVariations: const [FontVariation.weight(400)],
          letterSpacing: 0,
        ),
      ),
      TextSpan(text: formatMoney(amount, symbol: false, show: show)),
    ],
  );
}

/// Money with tabular figures. Shrinks to fit rather than wrapping.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.amount, {
    super.key,
    this.style,
    this.color,
    this.symbolColor,
    this.symbol = true,
    this.show = false,
    this.alignment = AlignmentDirectional.centerStart,
  });

  final double amount;

  /// Shows the figures even while amounts are hidden, for one being typed.
  final bool show;
  final TextStyle? style;
  final Color? color;
  final Color? symbolColor;

  /// Whether to lead with `KSh`; leave it out only where a line beside the
  /// amount says it.
  final bool symbol;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final s = (style ?? Styles.display).copyWith(color: color ?? context.colors.text);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text.rich(
        symbol
            ? moneySpan(amount, s, symbolColor: symbolColor, show: show)
            : TextSpan(
                text: formatMoney(amount, symbol: false, show: show),
                style: s,
              ),
        semanticsLabel: amountsHidden && !show ? spoken(hiddenAmount) : null,
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}

/// A [MoneyText] that counts to its new amount when it changes. On the first
/// page of a launch it counts up from zero as the splash lands on it.
class CountingMoney extends StatefulWidget {
  const CountingMoney(
    this.amount, {
    super.key,
    this.style,
    this.color,
    this.symbol = true,
    this.absolute = false,
    this.alignment = AlignmentDirectional.centerStart,
  });
  final double amount;

  /// Leaves out the minus sign, for a label that says it in words.
  final bool absolute;
  final bool symbol;
  final AlignmentGeometry alignment;
  final TextStyle? style;
  final Color? color;

  @override
  State<CountingMoney> createState() => _CountingMoneyState();
}

class _CountingMoneyState extends State<CountingMoney> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, value: 1, duration: _countDuration);
  static const _countDuration = Duration(milliseconds: 900);
  late double _from = widget.amount;
  SplashController? _splash;

  double get _shown {
    final t = Curves.easeOutQuart.transform(_controller.value);
    // Whole shillings on the way; the exact amount at the end.
    return t == 1 ? widget.amount : (_from + (widget.amount - _from) * t).roundToDouble();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final splash = SplashScope.maybeOf(context);
    if (_splash != null || splash == null || splash.leaving) return;
    _splash = splash..addListener(_onSplash);
    _from = 0;
    _controller.value = 0;
  }

  void _onSplash() {
    if (!_splash!.leaving) return;
    _splash!.removeListener(_onSplash);
    // As the navy lands on the card.
    _controller
      ..duration = const Duration(milliseconds: 1300)
      ..forward().whenComplete(() => _controller.duration = _countDuration);
  }

  @override
  void didUpdateWidget(CountingMoney old) {
    super.didUpdateWidget(old);
    if (old.amount == widget.amount) return;
    final t = Curves.easeOutQuart.transform(_controller.value);
    _from = (_from + (old.amount - _from) * t).roundToDouble();
    if (_splash != null && !_splash!.leaving) return;
    if (context.reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _splash?.removeListener(_onSplash);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => MoneyText(
      widget.absolute ? _shown.abs() : _shown,
      style: widget.style,
      color: widget.color,
      symbol: widget.symbol,
      alignment: widget.alignment,
    ),
  );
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
  const SectionHeader(this.title, {super.key, this.trailing, this.inset = false});

  /// Lines the text up with the rows of a flat [ListGroup] under it.
  final bool inset;
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(inset ? Space.l : 0, 0, inset ? Space.l : 0, inset ? Space.xs : Space.s),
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
              semanticsLabel: spoken(trailing!),
              textAlign: TextAlign.end,
              style: Styles.small.copyWith(color: context.colors.muted),
            ),
          ),
        ],
      ],
    ),
  );
}

/// A [TapSource] only for things that open something themselves, so that a
/// button inside a panel is what the next page grows from, not the panel.
Widget _maybeSource({
  required bool tappable,
  required Color color,
  required double radius,
  required Widget child,
}) => tappable ? TapSource(color: color, radius: radius, child: child) : child;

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
    return _maybeSource(
      tappable: onTap != null,
      color: soft ? c.surface2 : c.surface,
      radius: soft ? context.softRadius : context.cardRadius,
      child: Material(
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
      ),
    );
  }
}

/// Rows on one surface with hairlines between them, or, when [flat],
/// straight on the page.
class ListGroup extends StatelessWidget {
  const ListGroup({super.key, required this.children, this.empty, this.flat = false, this.indent});

  /// Where the hairlines start; by default, level with the rows' text.
  final double? indent;
  final bool flat;
  final List<Widget> children;
  final Widget? empty;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (flat) {
      return _OnPage(
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children.isEmpty && empty != null
                ? [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.s),
                      child: empty,
                    ),
                  ]
                : children,
          ),
        ),
      );
    }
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
                      indent: indent ?? (context.isWide ? Space.m + 2 + 42 : Space.l + 40),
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

/// Marks content that sits straight on the page rather than on a card, so
/// its tiles take the card colour and stand out.
class _OnPage extends InheritedWidget {
  const _OnPage({required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_OnPage>() != null;

  @override
  bool updateShouldNotify(_OnPage old) => false;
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
    // On a phone, large text leaves no room for an amount beside the name.
    final under = !wide && context.isLargeText;
    final figure = amount == null
        ? null
        : Text.rich(
            moneySpan(
              amount!,
              Styles.bodyStrong.copyWith(
                color: amountColor ?? (strike ? c.muted : c.text),
                fontFeatures: const [FontFeature.tabularFigures()],
                decoration: strike ? TextDecoration.lineThrough : null,
              ),
              prefix: amountPrefix,
              symbolColor: amountColor ?? c.muted,
            ),
            semanticsLabel: amountsHidden ? spoken(hiddenAmount) : null,
          );
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        label: semanticLabel,
        child: TapSource(
          color: _OnPage.of(context) ? c.bg : c.surface,
          radius: 0,
          child: InkWell(
            borderRadius: _OnPage.of(context) ? BorderRadius.circular(context.softRadius) : null,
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
                      IconTile(icon!, size: wide ? 32 : 40),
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
                          if (figure != null && under) ...[const SizedBox(height: 2), figure],
                        ],
                      ),
                    ),
                    if (figure != null && !under) ...[const SizedBox(width: Space.m), figure],
                    if (trailing != null) ...[const SizedBox(width: Space.s), trailing!],
                    if (onTap != null && amount == null && trailing == null)
                      Icon(Icons.chevron_right_rounded, color: c.muted),
                  ],
                ),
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
        color: _OnPage.of(context) ? context.colors.surface : context.colors.tint,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: size * 0.55, color: context.colors.onTint),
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
    this.intro,
    this.panel,
    required this.children,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
    this.bottomPadding = Space.xl,
  });

  final String title;

  /// A word above the title, where nothing else says where you are.
  final String? eyebrow;

  /// A sentence or two under the title.
  final String? intro;

  /// The page's main figure, shown on the blue panel.
  final Widget? panel;
  final List<Widget> children;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;

  /// Space under the last item, such as room for the phone dock.
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    if (!context.isWide) return _phone(context);
    const hPad = Space.xxl;
    // Keep the readable column at Space.content once padding is taken off.
    const maxWidth = Space.content + 2 * (hPad - Space.xl);
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: maxWidth),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(hPad, Space.l, hPad, bottomPadding),
                    children: [
                      // A page reached from the sidebar has nothing to go
                      // back to, so it shows no Back link.
                      if (showBack && (onBack != null || context.canPop()))
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: BackLink(onPressed: onBack),
                        )
                      else
                        const SizedBox(height: Space.s),
                      const SizedBox(height: Space.s),
                      // The toolbar may already name this page.
                      if (ToolbarTitle.of(context) != title) ...[
                        Rise(
                          0,
                          child: PageTitle(title: title, eyebrow: eyebrow),
                        ),
                        const SizedBox(height: Space.xl - 4),
                      ],
                      if (intro != null) ...[
                        Text(intro!, style: Styles.body.copyWith(color: context.colors.muted)),
                        const SizedBox(height: Space.l),
                      ],
                      if (panel != null) ...[HeroCard(child: panel!), const SizedBox(height: Space.xl)],
                      for (final (i, child) in children.indexed) Rise(i + 1, child: child),
                    ],
                  ),
                ),
                if (actions.isNotEmpty)
                  // A compact footer, primary action on the right.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(hPad, Space.m, hPad, Space.l),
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
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _phone(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Align(
        alignment: AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Space.content),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(Space.s, Space.xs, Space.s, bottomPadding),
                  children: [
                    Rise(0, child: _phonePanel(context)),
                    const SizedBox(height: Space.xl),
                    for (final (i, child) in children.indexed)
                      Rise(
                        i + 1,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: Space.s),
                          child: child,
                        ),
                      ),
                  ],
                ),
              ),
              if (actions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.l),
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

  /// Back, the title, and what the page has to say first.
  Widget _phonePanel(BuildContext context) {
    final c = context.colors;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!showBack && eyebrow != null)
          Text(eyebrow!.toUpperCase(), style: Styles.eyebrow.copyWith(color: c.heroMuted)),
        Semantics(
          header: true,
          child: Text(title, style: Styles.title.copyWith(color: c.onHero)),
        ),
      ],
    );
    final back = showBack ? PanelBack(onPressed: onBack) : null;
    const inset = EdgeInsets.symmetric(horizontal: Space.s);
    return HeroPanel(
      glow: false,
      padding: const EdgeInsets.all(Space.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Very large titles need the full width.
          if (back != null && context.isLargeText) ...[
            Align(alignment: AlignmentDirectional.centerStart, child: back),
            const SizedBox(height: Space.s),
            heading,
          ] else if (back != null)
            Row(
              children: [
                back,
                const SizedBox(width: Space.m),
                Expanded(child: heading),
              ],
            )
          else
            Padding(
              padding: inset + const EdgeInsets.only(top: Space.s),
              child: heading,
            ),
          if (intro != null)
            Padding(
              padding: inset + const EdgeInsets.only(top: Space.m, bottom: Space.s),
              child: Text(intro!, style: Styles.body.copyWith(color: c.heroMuted)),
            ),
          if (panel != null) ...[const SizedBox(height: Space.l), panel!],
        ],
      ),
    );
  }
}

class PageTitle extends StatelessWidget {
  const PageTitle({super.key, required this.title, this.eyebrow});
  final String title;
  final String? eyebrow;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (eyebrow != null) ...[Eyebrow(eyebrow!), const SizedBox(height: Space.xs)],
      Semantics(header: true, child: Text(title, style: Styles.title)),
    ],
  );
}

/// Back to the page before, or Home when there is none.
void _goBack(BuildContext context) => context.canPop() ? context.pop() : context.go('/home');

/// Back, as a round button on a blue panel.
class PanelBack extends StatelessWidget {
  const PanelBack({super.key, this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => HeroIconButton(
    icon: Icons.arrow_back_rounded,
    tooltip: 'Back',
    onPressed: onPressed ?? () => _goBack(context),
  );
}

class BackLink extends StatelessWidget {
  const BackLink({super.key, this.onPressed, this.label = 'Back'});
  final VoidCallback? onPressed;
  final String label;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    style: TextButton.styleFrom(padding: const EdgeInsets.only(left: 4, right: 12)),
    onPressed: onPressed ?? () => _goBack(context),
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
  Widget build(BuildContext context) {
    final name = Text(
      label,
      style: (strong ? Styles.bodyStrong : Styles.body).copyWith(
        color: strong ? context.colors.text : context.colors.muted,
      ),
    );
    final amount = Text(
      formatMoney(value),
      semanticsLabel: spoken(formatMoney(value)),
      style: Styles.bodyStrong.copyWith(
        color: color ?? context.colors.text,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s),
      // Large text puts the amount on its own line when both don't fit.
      child: context.isLargeText
          ? Wrap(alignment: WrapAlignment.spaceBetween, spacing: Space.m, children: [name, amount])
          : Row(
              children: [
                Expanded(child: name),
                amount,
              ],
            ),
    );
  }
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

/// Opens a scrollable sheet with a title, sized to its content. It grows
/// from what was tapped: to the bottom of the screen on phones, to a centred
/// dialog on desktop, as a Mac app would show a sheet.
Future<T?> showObolSheet<T>(
  BuildContext context, {
  required String title,
  String? eyebrow,
  required WidgetBuilder builder,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final wide = context.isWide;
  final body = _SheetBody(title: title, eyebrow: eyebrow, builder: builder);
  return navigator.push(
    GrowPopupRoute<T>(
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      builder: (context, animation) => themes.wrap(
        wide
            ? _DialogSheet(animation: animation, child: body)
            : _BottomSheet(animation: animation, label: title, child: body),
      ),
    ),
  );
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({required this.title, required this.eyebrow, required this.builder});
  final String title;
  final String? eyebrow;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      PageTitle(title: title, eyebrow: eyebrow),
      const SizedBox(height: Space.l),
      Builder(builder: builder),
    ],
  );
}

class _DialogSheet extends StatelessWidget {
  const _DialogSheet({required this.animation, required this.child});
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.surface;
    final radius = BorderRadius.circular(context.cardRadius);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(Space.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: GrowSurface(
          animation: animation,
          color: color,
          borderRadius: radius,
          child: Material(
            color: color,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(padding: const EdgeInsets.all(Space.xl), child: child),
          ),
        ),
      ),
    );
  }
}

/// A sheet at the bottom of the screen that can be dragged down to close.
class _BottomSheet extends StatefulWidget {
  const _BottomSheet({required this.animation, required this.label, required this.child});
  final Animation<double> animation;
  final String label;
  final Widget child;

  @override
  State<_BottomSheet> createState() => _BottomSheetState();
}

class _BottomSheetState extends State<_BottomSheet> {
  double _drag = 0;
  bool _dragging = false;

  void _onDragEnd(DragEndDetails details) {
    final height = context.size?.height ?? 0;
    if ((details.primaryVelocity ?? 0) > 700 || _drag > height * 0.2) {
      Navigator.pop(context);
    } else {
      setState(() {
        _drag = 0;
        _dragging = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const radius = BorderRadius.vertical(top: Radius.circular(Radii.card));
    final sheet = GrowSurface(
      animation: widget.animation,
      color: c.bg,
      borderRadius: radius,
      child: Material(
        color: c.bg,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
              button: true,
              onTap: () => Navigator.pop(context),
              child: SizedBox(
                height: 48,
                child: Center(
                  child: Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(color: c.separator, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xl),
                child: widget.child,
              ),
            ),
          ],
        ),
      ),
    );
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Space.content),
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              explicitChildNodes: true,
              label: widget.label,
              child: GestureDetector(
                excludeFromSemantics: true,
                onVerticalDragStart: (_) => _dragging = true,
                onVerticalDragUpdate: (d) =>
                    setState(() => _drag = (_drag + (d.primaryDelta ?? 0)).clamp(0, double.infinity)),
                onVerticalDragEnd: _onDragEnd,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: _drag),
                  duration: _dragging || context.reduceMotion ? Duration.zero : motionBase,
                  curve: Curves.easeOutCubic,
                  builder: (context, y, child) => Transform.translate(offset: Offset(0, y), child: child),
                  child: sheet,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
    return TapSource(
      color: c.pop,
      radius: context.softRadius,
      child: icon == null
          ? FilledButton(style: style, onPressed: onPressed, child: child)
          : FilledButton.icon(style: style, onPressed: onPressed, icon: icon, label: child),
    );
  }
}

/// The blue panel behind a screen's headline: deep at the top, lighter
/// towards the bottom. With [glow] its lower edge is bright; only put tiles
/// there, as plain text would not stand out enough.
class HeroPanel extends StatelessWidget {
  const HeroPanel({
    super.key,
    required this.child,
    this.glow = true,
    this.shadow = true,
    this.padding,
    this.radius,
    this.onTap,
  });
  final Widget child;
  final bool glow;

  /// The soft light around a main panel in the dark theme.
  final bool shadow;
  final EdgeInsetsGeometry? padding;

  /// Corners other than the usual ones for the window's width.
  final double? radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final corner = this.radius ?? (context.isWide ? Radii.desktopHero : Radii.hero);
    final radius = BorderRadius.circular(corner);
    return _maybeSource(
      tappable: onTap != null,
      color: c.hero,
      radius: corner,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: shadow
              ? [BoxShadow(color: c.heroShadow, blurRadius: 60, offset: const Offset(0, 20))]
              : null,
        ),
        child: Material(
          color: c.hero,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(gradient: _gradient(c)),
            child: InkWell(
              onTap: onTap,
              child: Padding(padding: padding ?? const EdgeInsets.all(22), child: child),
            ),
          ),
        ),
      ),
    );
  }

  Gradient _gradient(ObolColors c) => RadialGradient(
    center: const Alignment(0, 1.16),
    radius: 1,
    colors: [glow ? c.heroGlow : c.heroMid, c.heroMid, c.hero, c.heroTop],
    stops: const [0, 0.38, 0.72, 1],
    transform: const _Oval(1.2, 0.66),
  );
}

/// Stretches a radial gradient to fractions of the box it fills.
class _Oval extends GradientTransform {
  const _Oval(this.x, this.y);
  final double x;
  final double y;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final centre = Offset(bounds.center.dx, bounds.top + bounds.height * 1.08);
    final sx = bounds.width * x / bounds.shortestSide;
    final sy = bounds.height * y / bounds.shortestSide;
    return Matrix4.identity()
      ..translateByDouble(centre.dx, centre.dy, 0, 1)
      ..scaleByDouble(sx, sy, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
  }
}

/// A smaller blue card for one headline, safe for text all over.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => HeroPanel(glow: false, shadow: false, onTap: onTap, child: child);
}

/// A pill button on a blue panel. [selected] fills it white; [dark] suits
/// the bright lower edge.
class HeroPill extends StatelessWidget {
  const HeroPill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.selected,
    this.dark = false,
    this.semanticLabel,
  });
  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  /// Null for a plain button; otherwise one of a set of choices.
  final bool? selected;
  final bool dark;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = selected ?? false;
    final fg = on ? c.heroTop : c.onHero;
    final bg = on ? c.onHero : (dark ? c.heroTile : c.heroPill);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: semanticLabel ?? label,
      onTap: onTap,
      excludeSemantics: true,
      child: TapSource(
        color: on ? c.onHero : c.hero,
        radius: 24,
        child: Material(
          color: bg,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.l),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[Icon(icon, size: 19, color: fg), const SizedBox(width: Space.s)],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.label.copyWith(fontSize: 14, color: fg),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A round icon button on a blue panel.
class HeroIconButton extends StatelessWidget {
  const HeroIconButton({super.key, required this.icon, required this.tooltip, required this.onPressed});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TapSource(
      color: c.hero,
      radius: 24,
      child: IconButton(
        tooltip: tooltip,
        style: IconButton.styleFrom(
          backgroundColor: c.heroPill,
          foregroundColor: c.onHero,
          fixedSize: const Size(48, 48),
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: 21),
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

/// A dark tile on a blue panel: a label over an [amount] or a [value] in
/// words, with an optional note.
class HeroTile extends StatelessWidget {
  const HeroTile({
    super.key,
    required this.label,
    this.amount,
    this.value,
    this.note,
    this.color,
    this.radius,
    this.onTap,
  }) : assert((amount == null) != (value == null));
  final String label;
  final double? amount;
  final String? value;
  final String? note;
  final Color? color;

  /// Corners other than the usual ones for the window's width.
  final double? radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final corner = this.radius ?? (context.isWide ? Radii.desktopSoft : 26.0);
    final radius = BorderRadius.circular(corner);
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: _maybeSource(
          tappable: onTap != null,
          color: Color.alphaBlend(c.heroTile, c.heroMid),
          radius: corner,
          child: Material(
            color: c.heroTile,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: Styles.small.copyWith(color: c.heroMuted)),
                    const SizedBox(height: Space.xs),
                    if (value != null)
                      Text(value!, style: Styles.bodyStrong.copyWith(color: color ?? c.onHero))
                    else
                      MoneyText(
                        amount!,
                        style: money(20, weight: FontWeight.w500),
                        color: color ?? c.onHero,
                        symbolColor: color ?? c.heroMuted,
                      ),
                    if (note != null) ...[
                      const SizedBox(height: 2),
                      Text(note!, style: Styles.small.copyWith(color: c.heroMuted)),
                    ],
                  ],
                ),
              ),
            ),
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
        decoration: BoxDecoration(
          color: _OnPage.of(context) ? c.surface : c.surface2,
          borderRadius: BorderRadius.circular(14),
        ),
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

/// Two or more [HeroTile]s side by side, or stacked for very large text.
class HeroTiles extends StatelessWidget {
  const HeroTiles({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (context.isLargeText) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Space.s, children: children);
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s,
        children: [for (final child in children) Expanded(child: child)],
      ),
    );
  }
}

/// The two halves of a wide page, one above the other when the text is too
/// large for the window.
class TwoColumns extends StatelessWidget {
  const TwoColumns({
    super.key,
    required this.left,
    required this.right,
    this.leftFlex = 1,
    this.rightFlex = 1,
  });
  final Widget left;
  final Widget right;
  final int leftFlex;
  final int rightFlex;

  @override
  Widget build(BuildContext context) => context.fitsColumns
      ? Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: leftFlex, child: left),
            const SizedBox(width: 40),
            Expanded(flex: rightFlex, child: right),
          ],
        )
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            left,
            const SizedBox(height: Space.xxl),
            right,
          ],
        );
}

/// Small print under a control or a group, level with the text inside it.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: context.isWide ? 0 : Space.l),
    child: Text(text, style: Styles.small.copyWith(color: color ?? context.colors.muted)),
  );
}

/// One choice out of a few, side by side on a track. Full width on phones,
/// as wide as its words on desktop, stacked for very large text.
class Segments<T> extends StatelessWidget {
  const Segments({super.key, required this.options, required this.value, required this.onChanged});
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = context.isWide;
    final stacked = wide ? !context.fitsColumns : context.isLargeText;
    final dark = Theme.of(context).brightness == Brightness.dark;

    BorderRadius corners(double outer) => BorderRadius.circular(stacked ? Radii.soft : outer);
    final chosen = corners(wide ? Radii.desktopControl - 2 : Radii.pill);

    Widget segment(T v, String label) {
      final on = v == value;
      return Semantics(
        container: true,
        button: true,
        selected: on,
        inMutuallyExclusiveGroup: true,
        label: label,
        onTap: () => onChanged(v),
        excludeSemantics: true,
        child: Material(
          color: on ? (dark ? c.active : c.surface) : Colors.transparent,
          borderRadius: chosen,
          child: InkWell(
            borderRadius: chosen,
            onTap: () => onChanged(v),
            child: Container(
              constraints: BoxConstraints(minHeight: wide ? 28 : 48),
              padding: EdgeInsets.symmetric(horizontal: wide ? Space.l : Space.s),
              alignment: wide ? null : Alignment.center,
              child: wide ? Center(widthFactor: 1, child: _label(label, on, c)) : _label(label, on, c),
            ),
          ),
        ),
      );
    }

    return Material(
      color: dark ? c.surface : c.surface2,
      borderRadius: corners(wide ? Radii.desktopControl : Radii.pill),
      child: Padding(
        padding: EdgeInsets.all(wide ? 2 : Space.xs),
        child: Flex(
          direction: stacked ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (v, label) in options)
              if (wide || stacked) segment(v, label) else Expanded(child: segment(v, label)),
          ],
        ),
      ),
    );
  }

  Widget _label(String text, bool on, ObolColors c) => Text(
    text,
    textAlign: TextAlign.center,
    style: Styles.label.copyWith(color: on ? c.text : c.muted),
  );
}
