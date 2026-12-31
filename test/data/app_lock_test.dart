import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:obol/data/app_lock.dart';
import 'package:obol/data/prefs.dart';
import 'package:obol/data/storage.dart';

import '../fake_auth.dart';

void main() {
  late FakeAuth auth;
  late Prefs prefs;
  late DateTime now;

  setUp(() {
    auth = FakeAuth();
    prefs = const Prefs(lock: true);
    now = DateTime(2026, 11, 10, 9);
  });

  AppLock newLock() => AppLock(auth: auth, prefs: () => prefs, clock: () => now);

  Future<void> leave(AppLock lock, Duration time) async {
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      lock.onLifecycle(s);
    }
    now = now.add(time);
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      lock.onLifecycle(s);
    }
    await pumpEventQueue();
  }

  test('starts locked only when the lock is on', () async {
    expect(newLock().locked, isTrue);
    expect(auth.hidden, isTrue);
    prefs = const Prefs();
    expect(newLock().locked, isFalse);
    expect(auth.hidden, isFalse);
  });

  test('opens when the phone’s lock is given, not when it is cancelled', () async {
    final lock = newLock();
    auth.next = AuthOutcome.cancelled;
    await lock.unlock();
    expect(lock.locked, isTrue);
    auth.next = AuthOutcome.ok;
    await lock.unlock();
    expect(lock.locked, isFalse);
  });

  test('never shuts the owner out when the phone has no screen lock left', () async {
    final lock = newLock();
    auth.next = AuthOutcome.noScreenLock;
    await lock.unlock();
    expect(lock.locked, isFalse);
  });

  test('locks again after the chosen time away', () async {
    final lock = newLock();
    await lock.unlock();
    auth.next = AuthOutcome.cancelled;
    await leave(lock, const Duration(seconds: 59));
    expect(lock.locked, isFalse);
    await leave(lock, const Duration(seconds: 60));
    expect(lock.locked, isTrue);
  });

  test('straight away means any time away', () async {
    prefs = const Prefs(lock: true, lockAfter: LockAfter.now);
    final lock = newLock();
    await lock.unlock();
    auth.next = AuthOutcome.cancelled;
    await leave(lock, Duration.zero);
    expect(lock.locked, isTrue);
  });

  test('turning the clock back does not keep it open', () async {
    final lock = newLock();
    await lock.unlock();
    auth.next = AuthOutcome.cancelled;
    await leave(lock, const Duration(hours: -2));
    expect(lock.locked, isTrue);
  });

  test('is locked before the app is seen again', () async {
    final lock = newLock();
    await lock.unlock();
    lock.onLifecycle(AppLifecycleState.paused);
    now = now.add(const Duration(minutes: 2));
    lock.onLifecycle(AppLifecycleState.inactive);
    expect(lock.locked, isTrue);
  });

  test('asks once on return, and not again because its own prompt covered the app', () async {
    final lock = newLock();
    await lock.unlock();
    auth
      ..asked = 0
      ..next = AuthOutcome.cancelled
      ..during = () {
        lock
          ..onLifecycle(AppLifecycleState.paused)
          ..onLifecycle(AppLifecycleState.resumed);
      };
    await leave(lock, const Duration(minutes: 2));
    expect(auth.asked, 1);
    expect(lock.locked, isTrue);
  });

  test('turning it on or off needs the phone’s lock', () async {
    prefs = const Prefs();
    final lock = newLock();
    Future<void> save(bool on) async => prefs = prefs.copyWith(lock: on);

    auth.next = AuthOutcome.noScreenLock;
    expect(await lock.change(true, () => save(true)), AuthOutcome.noScreenLock);
    expect(prefs.lock, isFalse);

    auth.next = AuthOutcome.ok;
    await lock.change(true, () => save(true));
    expect(prefs.lock, isTrue);
    expect(auth.hidden, isTrue);
    expect(lock.locked, isFalse);

    auth.next = AuthOutcome.cancelled;
    await lock.change(false, () => save(false));
    expect(prefs.lock, isTrue);

    auth.next = AuthOutcome.ok;
    await lock.change(false, () => save(false));
    expect(prefs.lock, isFalse);
    expect(auth.hidden, isFalse);
  });

  test('the choices are saved, and older saved choices still load', () async {
    final store = MemoryStore({prefsKey: '{"theme":"dark"}'});
    final old = loadPrefs(store);
    expect(
      (old.theme, old.lock, old.hideAmounts, old.lockAfter),
      (ThemePreference.dark, false, false, LockAfter.oneMinute),
    );
    await savePrefs(store, old.copyWith(lock: true, hideAmounts: true, lockAfter: LockAfter.fiveMinutes));
    final p = loadPrefs(store);
    expect(
      (p.theme, p.lock, p.hideAmounts, p.lockAfter),
      (ThemePreference.dark, true, true, LockAfter.fiveMinutes),
    );
  });
}
