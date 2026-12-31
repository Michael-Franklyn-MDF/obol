import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:local_auth/local_auth.dart';

import 'prefs.dart';

enum AuthOutcome {
  ok,
  cancelled,

  /// The phone has no screen lock, so there is nothing to ask for.
  noScreenLock,
  tooManyTries,
  failed,
}

/// The phone's own screen lock. An interface so the lock can be tested
/// without a phone.
abstract interface class DeviceAuth {
  Future<AuthOutcome> ask(String reason);

  /// Keeps the app's picture out of the phone's list of recent apps.
  Future<void> hideFromRecents(bool hide);
}

final class PhoneAuth implements DeviceAuth {
  const PhoneAuth();
  static const _channel = MethodChannel('obol/privacy');

  @override
  Future<AuthOutcome> ask(String reason) async {
    try {
      final ok = await LocalAuthentication().authenticate(
        localizedReason: reason,
        sensitiveTransaction: false,
      );
      return ok ? AuthOutcome.ok : AuthOutcome.failed;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.timeout => AuthOutcome.cancelled,
        LocalAuthExceptionCode.noCredentialsSet => AuthOutcome.noScreenLock,
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout => AuthOutcome.tooManyTries,
        _ => AuthOutcome.failed,
      };
    } catch (_) {
      return AuthOutcome.failed;
    }
  }

  @override
  Future<void> hideFromRecents(bool hide) async {
    try {
      await _channel.invokeMethod<void>('hideFromRecents', hide);
    } catch (_) {
      // Only Android has this; the lock works without it.
    }
  }
}

/// Decides when Obol is locked. Whoever can unlock the phone can unlock Obol,
/// so there is no Obol password to forget. It keeps people out of the app; it
/// does not encrypt what is stored.
class AppLock extends ChangeNotifier {
  AppLock({required this._auth, required this._prefs, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      _locked = _prefs().lock {
    _auth.hideFromRecents(_locked);
  }

  final DeviceAuth _auth;
  final Prefs Function() _prefs;
  final DateTime Function() _clock;

  bool _locked;
  bool get locked => _locked;

  AuthOutcome? _lastTry;

  /// How the latest try at unlocking ended, while still locked.
  AuthOutcome? get lastTry => _lastTry;

  bool _asking = false;
  bool _away = false;
  DateTime? _leftAt;

  /// Asks for the phone's lock and opens the app if it is given.
  Future<void> unlock() async {
    if (!_locked || _asking) return;
    final outcome = await _ask('Unlock to see your money');
    // Without a screen lock on the phone there is no way to ask, and keeping
    // the owner out for good would be worse.
    _locked = outcome != AuthOutcome.ok && outcome != AuthOutcome.noScreenLock;
    _lastTry = _locked ? outcome : null;
    // The prompt can itself count as leaving; don't ask again because of it.
    _leftAt = null;
    notifyListeners();
  }

  /// Checks the phone's lock before the setting changes, so that turning it on
  /// is known to work and only the owner can turn it off. [save] stores it.
  Future<AuthOutcome> change(bool on, Future<void> Function() save) async {
    if (_asking) return AuthOutcome.cancelled;
    final outcome = await _ask(on ? 'Check that the lock works' : 'Turn off the lock');
    if (outcome == AuthOutcome.ok || (!on && outcome == AuthOutcome.noScreenLock)) {
      _leftAt = null;
      unawaited(_auth.hideFromRecents(on));
      await save();
      return AuthOutcome.ok;
    }
    if (!_away) _lockIfLeftLongEnough();
    return outcome;
  }

  Future<AuthOutcome> _ask(String reason) async {
    _asking = true;
    try {
      return await _auth.ask(reason);
    } finally {
      _asking = false;
    }
  }

  void onLifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _away = true;
      _leftAt ??= _clock();
      return;
    }
    if (state == AppLifecycleState.resumed) _away = false;
    if (_asking) return;
    final left = _leftAt != null;
    // On the way back, before the first picture of the app is drawn.
    if (state != AppLifecycleState.resumed) {
      if (left && !_locked) _lockIfLeftLongEnough(forget: false);
      return;
    }
    _lockIfLeftLongEnough();
    if (left && _locked) unlock();
  }

  void _lockIfLeftLongEnough({bool forget = true}) {
    final left = _leftAt;
    if (forget) _leftAt = null;
    if (left == null || _locked || !_prefs().lock) return;
    final gone = _clock().difference(left);
    // A clock that went backwards says nothing about how long it was.
    if (!gone.isNegative && gone < _prefs().lockAfter.time) return;
    _locked = true;
    _lastTry = null;
    notifyListeners();
  }
}
