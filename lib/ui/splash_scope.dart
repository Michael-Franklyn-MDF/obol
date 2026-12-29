import 'package:material_ui/material_ui.dart';

/// Lets the page under the opening animation take part in it: the splash
/// shrinks into the page's [SplashTarget], and the page waits for [leaving].
class SplashController extends ChangeNotifier {
  BuildContext? _target;

  /// The card the splash turns into, if the first page has one.
  BuildContext? get target => _target;

  bool _leaving = false;

  /// True once the splash has started to clear.
  bool get leaving => _leaving;

  void leave() {
    if (_leaving) return;
    _leaving = true;
    notifyListeners();
  }
}

class SplashScope extends InheritedWidget {
  const SplashScope({super.key, required this.controller, required super.child});
  final SplashController controller;

  static SplashController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SplashScope>()?.controller;

  @override
  bool updateShouldNotify(SplashScope old) => controller != old.controller;
}

/// Marks the card the splash shrinks into.
class SplashTarget extends StatefulWidget {
  const SplashTarget({super.key, required this.child});
  final Widget child;

  @override
  State<SplashTarget> createState() => _SplashTargetState();
}

class _SplashTargetState extends State<SplashTarget> {
  SplashController? _splash;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _splash ??= SplashScope.maybeOf(context)?.._target = context;
  }

  @override
  void dispose() {
    if (_splash?._target == context) _splash!._target = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
