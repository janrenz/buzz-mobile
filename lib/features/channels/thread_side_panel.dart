import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../shared/theme/theme.dart';
import '../../shared/widgets/adaptive_conversation_pane.dart';
import '../../shared/widgets/pane_divider.dart';
import '../../shared/widgets/pane_widths.dart';
import '../../shared/platform/device_idiom.dart';

/// The narrowest conversation that keeps a thread open beside it.
const threadSidePanelMinHostWidth = 760.0;

/// How long the thread panel takes to slide in or out.
const threadSidePanelMotion = Duration(milliseconds: 300);

/// The default width of a thread shown beside its conversation.
const threadSidePanelWidth = 360.0;

/// Narrowest a dragged thread panel gets.
const minThreadSidePanelWidth = 300.0;

/// Narrowest conversation a dragged thread panel leaves beside it.
const minThreadSidePanelConversationWidth = 400.0;

/// Keeps a dragged thread panel [width] usable in a host [hostWidth] wide.
double clampThreadPanelWidth(double width, double hostWidth) => width.clamp(
  minThreadSidePanelWidth,
  math.max(
    minThreadSidePanelWidth,
    math.min(
      hostWidth * 0.6,
      hostWidth - minThreadSidePanelConversationWidth - 1,
    ),
  ),
);

/// Shows a thread beside the conversation at [context] when that
/// conversation has room for it, as desktop Buzz does, and returns whether
/// it did. Otherwise the caller pushes the thread as a page.
///
/// [threadId] identifies the thread, so opening it again keeps its panel and
/// opening another replaces it.
bool showThreadBeside(
  BuildContext context, {
  required String threadId,
  required WidgetBuilder builder,
}) {
  final panel = _ThreadSidePanelScope.maybeOf(context);
  if (panel == null) return false;
  panel.show(threadId, builder);
  return true;
}

typedef _OpenThread = ({String id, WidgetBuilder builder});

/// Gives a conversation a side panel for its threads on wide windows.
///
/// The conversation keeps its place in the tree whether or not the panel is
/// shown, so opening or closing a thread never rebuilds it from scratch.
class ThreadSidePanelHost extends HookConsumerWidget {
  const ThreadSidePanelHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = useState<_OpenThread?>(null);
    final navigator = useMemoized(GlobalKey<NavigatorState>.new);
    final chosenWidth = ref.watch(threadPanelWidthProvider);
    final resizeOrigin = useRef(0.0);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    // The panel slides in from the trailing edge while the conversation
    // narrows beside it, and back out when it closes.
    final reveal = useAnimationController(
      duration: threadSidePanelMotion,
      initialValue: open.value == null ? 0 : 1,
    );
    final isOpen = open.value != null;
    useEffect(() {
      if (reducedMotion) {
        reveal.value = isOpen ? 1 : 0;
      } else if (isOpen) {
        unawaited(reveal.forward());
      } else {
        unawaited(reveal.reverse());
      }
      return null;
    }, [isOpen, reducedMotion]);
    final progress = Curves.easeInOutCubic.transform(useAnimation(reveal));
    return LayoutBuilder(
      builder: (context, constraints) {
        // An iPad only for now; other wide windows keep pushing threads.
        final fits =
            defaultTargetPlatform == TargetPlatform.iOS &&
            deviceIsIPad &&
            constraints.maxWidth >= threadSidePanelMinHostWidth &&
            usesConversationPanes(
              context,
              windowSize:
                  View.of(context).physicalSize /
                  View.of(context).devicePixelRatio,
            );
        final thread = fits ? open.value : null;
        // A panel sliding out shows its surface: its thread already left
        // with its own Back transition.
        final closing = fits && thread == null && progress > 0;
        final t = thread != null || closing ? progress : 0.0;
        final panelWidth = clampThreadPanelWidth(
          chosenWidth ?? threadSidePanelWidth,
          constraints.maxWidth,
        );
        final conversationWidth = constraints.maxWidth - (panelWidth + 1) * t;
        final widths = ref.read(threadPanelWidthProvider.notifier);
        return _ThreadSidePanelScope(
          panel: fits
              ? _ThreadSidePanel(
                  show: (id, builder) {
                    if (open.value?.id == id) return;
                    open.value = (id: id, builder: builder);
                  },
                )
              : null,
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: conversationWidth,
                    child: MediaQueryOverride(
                      transform: (media) => media.copyWith(
                        size: Size(conversationWidth, constraints.maxHeight),
                      ),
                      child: child,
                    ),
                  ),
                  if (thread != null || closing)
                    SizedBox(
                      width: (panelWidth + 1) * t,
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: AlignmentDirectional.centerStart,
                          minWidth: panelWidth + 1,
                          maxWidth: panelWidth + 1,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ColoredBox(
                                color: context.colors.outlineVariant,
                                child: const SizedBox(width: 1),
                              ),
                              SizedBox(
                                width: panelWidth,
                                child: thread == null
                                    ? ColoredBox(color: context.colors.surface)
                                    : MediaQueryOverride(
                                        transform: (media) => media.copyWith(
                                          size: Size(
                                            panelWidth,
                                            constraints.maxHeight,
                                          ),
                                        ),
                                        // Threads opened from inside the panel stack within it.
                                        child: _ThreadSidePanelScope(
                                          panel: null,
                                          child: NavigatorPopHandler<Object?>(
                                            onPopWithResult: (result) =>
                                                navigator.currentState
                                                    ?.maybePop(result),
                                            child: Navigator(
                                              key: navigator,
                                              // The empty root gives the thread its Back button,
                                              // which closes the panel when it pops to the root.
                                              pages: [
                                                const MaterialPage<void>(
                                                  key: ValueKey(
                                                    'thread-panel-root',
                                                  ),
                                                  child: SizedBox.shrink(),
                                                ),
                                                MaterialPage<void>(
                                                  key: ValueKey((
                                                    'thread-panel',
                                                    thread.id,
                                                  )),
                                                  child: Builder(
                                                    builder: thread.builder,
                                                  ),
                                                ),
                                              ],
                                              onDidRemovePage: (page) {
                                                if (page.key ==
                                                    ValueKey((
                                                      'thread-panel',
                                                      thread.id,
                                                    ))) {
                                                  open.value = null;
                                                }
                                              },
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (thread != null && t == 1)
                Positioned(
                  left: conversationWidth + 0.5 - paneDividerHitWidth / 2,
                  top: 0,
                  bottom: 0,
                  width: paneDividerHitWidth,
                  child: PaneDivider(
                    label: 'Resize thread',
                    onDragStart: () => resizeOrigin.value = panelWidth,
                    // The panel is on the right, so dragging left widens it.
                    onDrag: (delta) => widths.set(
                      clampThreadPanelWidth(
                        resizeOrigin.value - delta,
                        constraints.maxWidth,
                      ),
                    ),
                    onDragEnd: () {
                      final width = ref.read(threadPanelWidthProvider);
                      if (width != null) widths.set(width, save: true);
                    },
                    onReset: widths.reset,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ThreadSidePanel {
  const _ThreadSidePanel({required this.show});

  final void Function(String id, WidgetBuilder builder) show;
}

class _ThreadSidePanelScope extends InheritedWidget {
  const _ThreadSidePanelScope({required this.panel, required super.child});

  final _ThreadSidePanel? panel;

  static _ThreadSidePanel? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ThreadSidePanelScope>()?.panel;

  @override
  bool updateShouldNotify(_ThreadSidePanelScope oldWidget) => false;
}
