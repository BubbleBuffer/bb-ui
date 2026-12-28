// RailLayout: the rail beside (or over) its content, hidden fully and
// animated with the sheet motion tokens (`.rail-hidden`, `.rail-open` in the
// mockup's app.css).
//
// Medium and expanded: the rail is a 240 px column that folds to 0 and slides
// out. Compact: the content fills the width and the rail is a sliding screen
// over it. Ctrl+B (Cmd+B) toggles it whenever focus is inside.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../shared/parked.dart';
import '../theme/theme.dart';
import 'chrome_button.dart';
import 'chrome_icons.dart';
import 'command_key.dart';
import 'rail_model.dart';

/// Lays out [rail] (a `SessionRail`) and [child] by the width of its own
/// area, and shows or hides the rail as [controller] says.
///
/// Both keep their state when the area gets wider or narrower and while the
/// rail is closed: what is typed, the focus and how far a list is scrolled.
///
/// It measures its area with a `AdaptiveLayout`, so [child] sees that
/// class unless it measures its own. [RailScope] carries the controller to
/// the rail's hide button and to `RailShowButton`.
class RailLayout extends StatefulWidget {
  const RailLayout({
    super.key,
    required this.controller,
    required this.rail,
    required this.child,
  });

  final RailController controller;
  final Widget rail;
  final Widget child;

  @override
  State<RailLayout> createState() => _RailLayoutState();
}

class _RailLayoutState extends State<RailLayout> {
  // They move between the column and the sliding screen with their state.
  final _railKey = GlobalKey(debugLabel: 'rail');
  final _childKey = GlobalKey(debugLabel: 'beside the rail');

  /// A rail that was never open is not built.
  bool _opened = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final rail = KeyedSubtree(key: _railKey, child: widget.rail);
    final child = KeyedSubtree(key: _childKey, child: widget.child);
    return AdaptiveLayout(
      builder: (context, sizeClass) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final theme = context.bb;
          final visible = controller.isVisible(sizeClass);
          final duration = Motion.of(context).sheet;
          _opened |= visible;
          final Widget body = sizeClass.isCompact
              ? _Sliding(
                  visible: visible,
                  opened: _opened,
                  duration: duration,
                  rail: rail,
                  child: child,
                )
              : _Column(
                  visible: visible,
                  opened: _opened,
                  duration: duration,
                  line: theme.railLine,
                  rail: rail,
                  child: child,
                );
          return RailScope(
            controller: controller,
            sizeClass: sizeClass,
            visible: visible,
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(
                  LogicalKeyboardKey.keyB,
                  control: true,
                ): () =>
                    controller.toggle(sizeClass),
                const SingleActivator(
                  LogicalKeyboardKey.keyB,
                  meta: true,
                ): () =>
                    controller.toggle(sizeClass),
              },
              child: body,
            ),
          );
        },
      ),
    );
  }
}

class _Column extends StatelessWidget {
  const _Column({
    required this.visible,
    required this.opened,
    required this.duration,
    required this.line,
    required this.rail,
    required this.child,
  });

  final bool visible, opened;
  final Duration duration;
  final Color line;
  final Widget rail;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween<double>(end: visible ? 1.0 : 0.0),
          duration: duration,
          curve: Motion.ease,
          builder: (context, v, _) {
            if (v == 0) {
              return _Closed(
                opened: opened,
                child: SizedBox(width: Layout.sidebarWidth, child: rail),
              );
            }
            return ClipRect(
              child: Align(
                alignment: Alignment.centerRight,
                widthFactor: v,
                child: SizedBox(
                  width: Layout.sidebarWidth,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: rail),
                      SizedBox(
                        width: Stroke.hair,
                        child: ColoredBox(color: line),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// A closed rail that was [opened] before: unseen and out of reach, but still
/// there, so it opens again as it was left.
class _Closed extends StatelessWidget {
  const _Closed({required this.opened, required this.child});

  final bool opened;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      opened ? Parked(parked: true, child: child) : const SizedBox.shrink();
}

class _Sliding extends StatefulWidget {
  const _Sliding({
    required this.visible,
    required this.opened,
    required this.duration,
    required this.rail,
    required this.child,
  });

  final bool visible, opened;
  final Duration duration;
  final Widget rail;
  final Widget child;

  @override
  State<_Sliding> createState() => _SlidingState();
}

/// While the rail covers the child, neither the focus nor a screen reader
/// reaches the child, and the focus it had goes to the rail and comes back
/// after. The child stays in its place in the tree, so it keeps its state.
class _SlidingState extends State<_Sliding> {
  final _rail = FocusNode(debugLabel: 'rail', skipTraversal: true);
  final _child = FocusNode(
    debugLabel: 'covered by the rail',
    canRequestFocus: false,
    skipTraversal: true,
  );

  /// What had the focus in the child when the rail came over it.
  FocusNode? _before;

  @override
  void didUpdateWidget(_Sliding old) {
    super.didUpdateWidget(old);
    if (widget.visible == old.visible) return;
    if (widget.visible) {
      _before = _child.hasFocus ? FocusManager.instance.primaryFocus : null;
      // Ctrl+B goes on working from in here.
      if (_before != null) _rail.requestFocus();
      return;
    }
    final before = _before;
    _before = null;
    // The focus that has gone elsewhere stays there.
    if (before == null || !_rail.hasFocus) return;
    // The child takes the focus again only after this build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.visible || _child.hasFocus) return;
      if (before.context?.mounted ?? false) before.requestFocus();
    });
  }

  @override
  void dispose() {
    _rail.dispose();
    _child.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            excluding: widget.visible,
            child: Focus(
              focusNode: _child,
              includeSemantics: false,
              descendantsAreFocusable: !widget.visible,
              child: widget.child,
            ),
          ),
        ),
        Positioned.fill(
          child: Focus(
            focusNode: _rail,
            includeSemantics: false,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: widget.visible ? 1.0 : 0.0),
              duration: widget.duration,
              curve: Motion.ease,
              builder: (context, v, _) {
                if (v == 0) {
                  return _Closed(opened: widget.opened, child: widget.rail);
                }
                return FractionalTranslation(
                  translation: Offset(v - 1, 0),
                  child: widget.rail,
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// The header's button that brings the rail back: the menu button in
/// compact (the sliding screen), `panel-left-open` when the column is
/// hidden, and nothing while the rail shows or outside a [RailLayout].
/// [gap] is the space after it, only when it shows.
class RailShowButton extends StatelessWidget {
  const RailShowButton({
    super.key,
    this.gap = Space.sm,
    this.size = ControlSize.md,
  });

  final double gap;
  final ControlSize size;

  @override
  Widget build(BuildContext context) {
    final scope = RailScope.maybeOf(context);
    if (scope == null) return const SizedBox.shrink();
    final Widget button;
    if (scope.sizeClass.isCompact) {
      button = ChromeIconButton(
        glyphMenu,
        key: const ValueKey('rail-show'),
        label: 'Sessions',
        size: size,
        glyphSize: IconSize.lg,
        onTap: () => scope.controller.show(scope.sizeClass),
      );
    } else if (!scope.visible) {
      button = ChromeIconButton(
        glyphPanelLeftOpen,
        key: const ValueKey('rail-show'),
        label: 'Show sidebar',
        shortcut: commandKeyHint('Ctrl+B'),
        size: size,
        onTap: () => scope.controller.show(scope.sizeClass),
      );
    } else {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: EdgeInsets.only(right: gap),
      child: button,
    );
  }
}
