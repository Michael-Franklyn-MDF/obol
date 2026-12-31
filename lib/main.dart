import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/app_lock.dart';
import 'data/app_store.dart';
import 'data/desktop_store.dart';
import 'data/prefs.dart';
import 'data/storage.dart';
import 'features/recovery_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await SharedPrefsStore.open();
  final prefs = loadPrefs(store);
  // Browsers have no phone lock to ask for.
  AppLock? lock(Prefs Function() prefs) => kIsWeb ? null : AppLock(auth: const PhoneAuth(), prefs: prefs);
  switch (await loadState(store)) {
    case Loaded(:final state):
      final app = AppStore(store: store, initial: state, prefs: prefs);
      runApp(
        ObolApp(
          store: app,
          lock: lock(() => app.prefs),
          desktop: kIsWeb ? DesktopStore.load(store) : null,
          splash: true,
        ),
      );
    case LoadFailed(:final message, :final raw):
      runApp(
        RecoveryApp(store: store, lock: lock(() => prefs), message: message, raw: raw, onRecovered: main),
      );
  }
}
