import 'package:obol/data/app_lock.dart';

/// Stands in for the phone's screen lock.
class FakeAuth implements DeviceAuth {
  AuthOutcome next = AuthOutcome.ok;
  int asked = 0;
  bool? hidden;

  /// Runs while the prompt is showing.
  void Function()? during;

  @override
  Future<AuthOutcome> ask(String reason) async {
    asked++;
    await null;
    during?.call();
    return next;
  }

  @override
  Future<void> hideFromRecents(bool hide) async => hidden = hide;
}
