import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/theme_provider.dart';

// The window corner a leftmost pane keeps clear, beside the panes' widths.
export 'window_corner.dart';

/// Width the list pane takes after someone drags its divider, or null for
/// the default. Kept across launches, like a split view's column width.
final conversationListWidthProvider = NotifierProvider<PaneWidth, double?>(
  () => PaneWidth('pane-width-conversation-list'),
);

/// Width of a thread shown beside its conversation after someone drags its
/// divider, or null for the default.
final threadPanelWidthProvider = NotifierProvider<PaneWidth, double?>(
  () => PaneWidth('pane-width-thread-panel'),
);

/// A pane width chosen by dragging its divider.
class PaneWidth extends Notifier<double?> {
  PaneWidth(this._key);

  final String _key;

  @override
  double? build() => _prefs()?.getDouble(_key);

  SharedPreferences? _prefs() => _savedPrefs(ref);

  /// Shows [width] at once; [save] also keeps it for the next launch.
  void set(double width, {bool save = false}) {
    if (state != width) state = width;
    if (save) _prefs()?.setDouble(_key, width);
  }

  /// Returns to the default width.
  void reset() {
    state = null;
    _prefs()?.remove(_key);
  }
}

/// How far a pointer may sit from a 1-point divider and still drag it.
const paneDividerHitWidth = 16.0;

/// Saved preferences, or null where none are set up, such as in a widget
/// test of a single pane. Choices then last only while the app runs.
SharedPreferences? _savedPrefs(Ref ref) {
  try {
    return ref.read(savedPrefsProvider);
  } catch (_) {
    return null;
  }
}
