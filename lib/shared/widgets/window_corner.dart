import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../platform/device_idiom.dart';

/// Width of the window controls (close, minimize, arrange) iPadOS draws over
/// an app window's top-left corner, plus the gap Apple's apps leave after
/// them.
const iPadWindowControlsInset = 76.0;

/// Whether iPadOS draws its window controls over this window's top-left
/// corner: every iPad window has them, full screen or not.
bool hasIPadWindowControls(BuildContext context) =>
    defaultTargetPlatform == TargetPlatform.iOS &&
    deviceIsIPad &&
    MediaQuery.sizeOf(context).shortestSide >= 600;

/// How far a header's leading control below moves right to stay clear of
/// the iPadOS window controls, as Mail's header buttons do.
///
/// A page whose header starts at the window's top-left corner sits under
/// a nonzero inset; a pane beside a list sits under zero.
class WindowCornerInset extends InheritedWidget {
  const WindowCornerInset({
    required this.start,
    required super.child,
    super.key,
  });

  /// Clears the corner for [child] when it starts at the window's top-left
  /// corner on an iPad, and leaves it unset otherwise.
  static Widget corner(BuildContext context, {required Widget child}) =>
      WindowCornerInset(
        start: hasIPadWindowControls(context) ? iPadWindowControlsInset : 0,
        child: child,
      );

  /// Marks [child] as starting away from the window's left edge.
  static Widget clear({required Widget child}) =>
      WindowCornerInset(start: 0, child: child);

  final double start;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WindowCornerInset>()?.start ??
      0;

  @override
  bool updateShouldNotify(WindowCornerInset oldWidget) =>
      start != oldWidget.start;
}
