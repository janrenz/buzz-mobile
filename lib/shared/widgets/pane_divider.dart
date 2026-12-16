import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/theme.dart';
import 'pane_widths.dart';

/// A thin split-view divider that people can drag to resize the pane on its
/// leading side, as iPad split views allow.
///
/// It paints a 1-point line in the middle of a wider, invisible hit area.
/// Double tap returns to the default width.
class PaneDivider extends HookWidget {
  const PaneDivider({
    super.key,
    required this.label,
    required this.onDragStart,
    required this.onDrag,
    required this.onDragEnd,
    required this.onReset,
  });

  /// What the divider resizes, for screen readers.
  final String label;
  final VoidCallback onDragStart;

  /// The horizontal distance moved since the drag started.
  final ValueChanged<double> onDrag;
  final VoidCallback onDragEnd;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final start = useRef(0.0);
    final active = useState(false);
    final hovered = useState(false);
    final color = active.value || hovered.value
        ? context.colors.primary
        : context.colors.outlineVariant;
    return Semantics(
      label: label,
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          dragStartBehavior: DragStartBehavior.down,
          onDoubleTap: () {
            HapticFeedback.selectionClick();
            onReset();
          },
          onHorizontalDragStart: (details) {
            start.value = details.globalPosition.dx;
            active.value = true;
            onDragStart();
          },
          onHorizontalDragUpdate: (details) =>
              onDrag(details.globalPosition.dx - start.value),
          onHorizontalDragEnd: (_) {
            active.value = false;
            onDragEnd();
          },
          onHorizontalDragCancel: () {
            active.value = false;
            onDragEnd();
          },
          child: SizedBox(
            width: paneDividerHitWidth,
            child: Center(
              child: SizedBox(
                width: active.value ? 2 : 1,
                child: ColoredBox(color: color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
