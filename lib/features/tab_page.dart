import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/motion.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/common.dart';
import 'shell.dart';

/// A main tab: a scrolling column that starts with its blue panel, clear of
/// the dock on phones and at a readable width on desktop.
class TabPage extends StatelessWidget {
  const TabPage({super.key, required this.children, this.maxWidth = Space.content});
  final List<Widget> children;

  /// Width of the column on desktop, without its margins.
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: wide ? AlignmentDirectional.topStart : AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? maxWidth + 2 * Space.xxl : Space.content),
          child: ListView(
            padding: wide
                ? const EdgeInsets.fromLTRB(Space.xxl, Space.xl, Space.xxl, 40)
                : const EdgeInsets.fromLTRB(Space.s, Space.xs, Space.s, dockClearance),
            children: [for (final (i, child) in children.indexed) Rise(i, child: child)],
          ),
        ),
      ),
    );
  }
}

/// The blue panel at the top of a main tab. It has no bright edge, so text
/// is safe anywhere on it. On phones it leads with the [title] and Settings;
/// on desktop the toolbar and sidebar show those.
class TabPanel extends StatelessWidget {
  const TabPanel({super.key, required this.title, this.titleActions = const [], required this.child});
  final String title;

  /// Buttons between the title and Settings.
  final List<Widget> titleActions;
  final Widget child;

  @override
  Widget build(BuildContext context) => HeroPanel(
    glow: false,
    padding: EdgeInsets.all(context.isWide ? Space.xl : Space.l),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!context.isWide || titleActions.isNotEmpty) ...[
          Row(
            children: [
              const SizedBox(width: Space.s),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    header: true,
                    liveRegion: titleActions.isNotEmpty,
                    child: Text(title, style: Styles.title.copyWith(color: context.colors.onHero)),
                  ),
                ),
              ),
              ...titleActions,
              if (!context.isWide) ...[
                const SizedBox(width: Space.xs),
                HeroIconButton(
                  icon: Icons.settings_outlined,
                  tooltip: 'Settings',
                  onPressed: () => context.push('/settings'),
                ),
              ],
            ],
          ),
          const SizedBox(height: Space.m),
        ],
        child,
      ],
    ),
  );
}
