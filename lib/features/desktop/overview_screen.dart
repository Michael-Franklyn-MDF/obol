import 'package:material_ui/material_ui.dart';

import '../../data/backup.dart';
import '../../data/desktop_store.dart';
import '../../domain/format.dart';
import '../../domain/headlines.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../onboarding/onboarding_frame.dart';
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

/// The desktop overview: a phone backup, or the data in this browser, to look
/// at. Without either it explains how to get a backup here.
class OverviewScreen extends StatelessWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final backup = DesktopScope.watch(context)?.backup;
    if (backup != null) {
      return _Overview(state: backup.state, today: backup.asOf, backup: backup);
    }
    if (store.hasCycle) return _Overview(state: store.state, today: store.today);
    return const _OpenFirst();
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.state, required this.today, this.backup});
  final AppState state;

  /// The day the figures are for.
  final String today;
  final OpenedBackup? backup;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final backup = this.backup;
    final now = context.store.today;
    final headline = overviewHeadline(state, today);
    final paydayPassed =
        backup != null &&
        today.compareTo(state.cycle!.nextPayday) < 0 &&
        now.compareTo(state.cycle!.nextPayday) >= 0;
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(Space.xl),
        children: [
          HeroPanel(
            padding: const EdgeInsets.all(Space.xxl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(headline.text, style: Styles.body.copyWith(color: c.heroMuted)),
                const SizedBox(height: Space.m),
                Semantics(
                  header: true,
                  child: Text(headline.title, style: Styles.display.copyWith(color: c.onHero)),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.xl),
          Text(
            backup == null ? 'Data in this browser' : 'Phone backup from ${backupAge(backup, now)}',
            style: Styles.body.copyWith(color: c.muted),
          ),
          if (paydayPassed)
            Padding(
              padding: const EdgeInsets.only(top: Space.xs),
              child: Text(
                'You’ve been paid since then. Open a newer backup to see this cycle.',
                style: Styles.bodyStrong,
              ),
            ),
          const SizedBox(height: Space.l),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              FilledButton(
                onPressed: () => openBackupFlow(context),
                child: Text(backup == null ? 'Open a phone backup' : 'Open a newer backup'),
              ),
              if (backup != null)
                OutlinedButton(
                  onPressed: () => removeBackupFlow(context),
                  child: const Text('Remove from this computer'),
                ),
              TextButton(
                onPressed: () => DesktopScope.read(context)!.showApp(true),
                child: const Text('Open the full app'),
              ),
            ],
          ),
        ],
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
