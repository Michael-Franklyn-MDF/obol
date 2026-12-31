import 'package:material_ui/material_ui.dart';

import '../../data/app_lock.dart';
import '../../data/prefs.dart';
import '../../domain/format.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/fields.dart';
import '../lock.dart';

/// Hides every amount, or shows them again. The icon says what is true now.
IconData hideAmountsIcon(bool hidden) => hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined;
String hideAmountsLabel(bool hidden) => hidden ? 'Show amounts' : 'Hide amounts';

/// The lock and hiding amounts, in Settings and at the end of setup.
class PrivacySettings extends StatelessWidget {
  const PrivacySettings({super.key});

  Future<void> _setLock(BuildContext context, AppLock lock, bool on) async {
    final store = context.storeRead;
    final outcome = await lock.change(on, () => store.setPrefs(store.prefs.copyWith(lock: on)));
    if (!context.mounted) return;
    final problem = switch (outcome) {
      AuthOutcome.ok || AuthOutcome.cancelled => null,
      AuthOutcome.noScreenLock => 'Set a screen lock in your phone’s settings first, then turn this on.',
      AuthOutcome.tooManyTries => 'Too many tries. Wait a little, then try again.',
      AuthOutcome.failed => 'Your phone’s lock could not be checked. Try again.',
    };
    if (problem != null) showMessage(context, problem);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final prefs = store.prefs;
    final lock = LockScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lock != null) ...[
          SwitchCard(
            title: 'Lock Obol',
            detail: 'Asks for your fingerprint, face or phone PIN before it opens.',
            value: prefs.lock,
            onChanged: (on) => _setLock(context, lock, on),
          ),
          if (prefs.lock) ...[
            const SizedBox(height: Space.l),
            FieldLabel(
              'When I leave Obol, lock it',
              child: ChoiceList<LockAfter>(
                value: prefs.lockAfter,
                options: [for (final l in LockAfter.values) (l, l.label, null)],
                onChanged: (l) => store.setPrefs(store.prefs.copyWith(lockAfter: l)),
              ),
            ),
          ],
          const SizedBox(height: Space.l),
        ],
        SwitchCard(
          title: 'Hide amounts',
          detail: 'Shows $hiddenAmount in place of your money until you turn this off.',
          value: prefs.hideAmounts,
          onChanged: (_) => store.toggleAmounts(),
        ),
      ],
    );
  }
}
