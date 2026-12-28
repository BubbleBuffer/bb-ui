// The frame of an app: its main places beside or below the page.

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/hover.dart';
import '../foundation/sliding_mark.dart';
import '../icons/icons.dart';
import '../tokens.dart';
import 'layout.dart';

/// One of the main places of an [AppFrame].
class Destination<T> {
  const Destination({
    required this.value,
    required this.label,
    required this.icon,
    this.tone = Tone.neutral,
    this.key,
  });

  /// The value the frame selects.
  final T value;

  /// A short name, always visible.
  final String label;
  final Ico icon;

  /// The colour of its block while it is selected.
  final Tone tone;

  /// Placed on the destination's interactive surface.
  final Key? key;
}

/// An app's main places and the page of the one that is open.
///
/// One list of [destinations] is a bar along the bottom where the frame is
/// compact and a rail at the side where it is wider ([SizeClass], by the
/// frame's own width). A raised block marks the open place and slides to the
/// next one. The [child] keeps its state when a window gets wider or
/// narrower.
///
/// The destinations are one tab stop: the arrow keys (Home and End) open the
/// previous or next place, wrapping at the ends. Selecting sends
/// `intent(value)`; with no enabled Action for it every place is drawn
/// disabled.
///
/// The frame keeps clear of what the system covers at its own edges, and the
/// bar makes room for the on-screen keyboard. The page sees what is left: the
/// status bar above it is the page's own to pad.
class AppFrame<T> extends StatefulWidget {
  const AppFrame({
    super.key,
    required this.value,
    required this.destinations,
    required this.intent,
    required this.child,
    this.semanticLabel = 'Places',
    this.leading,
    this.trailing,
  });

  /// The open place.
  final T value;
  final List<Destination<T>> destinations;

  /// The Intent for a place that is chosen.
  final Intent Function(T value) intent;

  /// The page of the open place.
  final Widget child;

  /// What the destinations are together, for assistive technology.
  final String semanticLabel;

  /// Above and below the destinations in the rail, such as a mark and a
  /// settings button. The bar has no room for them.
  final Widget? leading, trailing;

  @override
  State<AppFrame<T>> createState() => _AppFrameState<T>();
}

class _AppFrameState<T> extends State<AppFrame<T>> {
  final _page = GlobalKey();
  final _places = GlobalKey();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final c = context.colors;
      final media = MediaQuery.of(context);
      final rail = !SizeClass.forWidth(box.maxWidth).isCompact;
      final typing = media.viewInsets.bottom > 0;
      final line = BorderSide(color: c.edge, width: Stroke.bold);
      final places = _Places<T>(key: _places, frame: widget, rail: rail);
      final page = KeyedSubtree(
        key: _page,
        child: FocusTraversalGroup(child: widget.child),
      );
      if (rail) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: c.bgSecondary,
                border: BorderDirectional(end: line),
              ),
              child: Padding(
                padding: EdgeInsets.only(
                  left: media.padding.left,
                  top: media.padding.top,
                  bottom: media.padding.bottom,
                ),
                child: SizedBox(
                  width: Layout.railWidth,
                  child: Column(
                    children: [
                      if (widget.leading != null)
                        Padding(
                          padding: const EdgeInsets.only(top: Space.md),
                          child: widget.leading,
                        ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(Space.sm),
                          child: places,
                        ),
                      ),
                      if (widget.trailing != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Space.md),
                          child: widget.trailing,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeLeft: true,
                child: page,
              ),
            ),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            // Below the page is the bar, or the keyboard itself.
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: !typing,
              child: page,
            ),
          ),
          // The keyboard takes the bar's place: the page needs the room.
          Offstage(
            offstage: typing,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.bgSecondary,
                border: Border(top: line),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  media.padding.left + Space.sm,
                  Space.xs + Stroke.bold,
                  media.padding.right + Space.sm,
                  media.padding.bottom + Space.xs,
                ),
                child: places,
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// The destinations themselves, along the bar or down the rail.
class _Places<T> extends StatefulWidget {
  const _Places({super.key, required this.frame, required this.rail});
  final AppFrame<T> frame;
  final bool rail;

  @override
  State<_Places<T>> createState() => _PlacesState<T>();
}

class _PlacesState<T> extends State<_Places<T>> {
  final _nodes = <FocusNode>[];

  List<Destination<T>> get _all => widget.frame.destinations;
  int get _at => _all.indexWhere((d) => d.value == widget.frame.value);

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult _onKey(ValueChanged<T>? change, KeyEvent event) {
    final count = _all.length, at = _at;
    if (change == null || count < 2 || at < 0 || event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final next = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.arrowDown => (at + 1) % count,
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.arrowUp => (at - 1 + count) % count,
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => count - 1,
      _ => null,
    };
    if (next == null) return KeyEventResult.ignored;
    change(_all[next].value);
    // It is a tab stop once it is selected: focus it after the rebuild.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && next < _nodes.length) _nodes[next].requestFocus();
    });
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    while (_nodes.length < _all.length) {
      _nodes.add(FocusNode(debugLabel: 'Destination'));
    }
    final c = context.colors;
    final frame = widget.frame;
    final change = valueHandler<T>(context, frame.intent, frame.value);
    final at = _at;
    final tone = c.tone(at < 0 ? Tone.neutral : _all[at].tone);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) => _onKey(change, event),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: frame.semanticLabel,
        child: SlidingMark(
          index: at,
          count: _all.length,
          decoration: BlockDecoration(
            color: tone.fill,
            side: tone.side,
            depth: Blocks.depth,
            borderRadius: context.shape.ctl,
            border: Border.all(
              color: change == null ? c.borderStrong : c.edge,
              width: Stroke.bold,
            ),
          ),
          builder: (context, keys) => Flex(
            direction: widget.rail ? Axis.vertical : Axis.horizontal,
            mainAxisSize: widget.rail ? MainAxisSize.min : MainAxisSize.max,
            crossAxisAlignment: widget.rail
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.center,
            spacing: Space.xs,
            children: [
              for (final (i, place) in _all.indexed)
                Flexible(
                  flex: widget.rail ? 0 : 1,
                  fit: widget.rail ? FlexFit.loose : FlexFit.tight,
                  child: KeyedSubtree(
                    key: keys[i],
                    child: _Place<T>(
                      place: place,
                      node: _nodes[i],
                      selected: i == at,
                      tone: tone,
                      intent: frame.intent(place.value),
                      onTap: change == null ? null : () => change(place.value),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Place<T> extends StatelessWidget {
  const _Place({
    required this.place,
    required this.node,
    required this.selected,
    required this.tone,
    required this.intent,
    required this.onTap,
  });
  final Destination<T> place;
  final FocusNode node;
  final bool selected;

  /// The colours of the block behind the selected one.
  final ToneColors tone;
  final Intent intent;
  final VoidCallback? onTap;

  static void _stay() {}

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onTap != null;
    final ink = !enabled
        ? c.textDisabled
        : selected
        ? tone.ink
        : c.textSecondary;
    return ControlMark(
      intent: intent,
      control: AppFrame,
      controlKey: place.key,
      isValue: true,
      enabled: enabled && !selected,
      label: place.label,
      icon: place.icon,
      child: ListenableBuilder(
        listenable: node,
        builder: (_, _) => Semantics(
          button: true,
          focusable: enabled && selected,
          focused: node.hasFocus,
          onFocus: node.requestFocus,
          selected: selected,
          inMutuallyExclusiveGroup: true,
          enabled: enabled,
          label: place.label,
          excludeSemantics: true,
          onTap: selected ? null : onTap,
          // Only the open place is a tab stop.
          child: ExcludeFocus(
            excluding: !selected,
            child: Hover(
              key: place.key,
              focusNode: node,
              // A tap on the open place does nothing; it stays interactive.
              onTap: selected && enabled ? _stay : onTap,
              // The sliding block is behind it.
              hoverBackground: selected ? kTransparent : null,
              pressedBackground: selected ? kTransparent : null,
              lift: 0,
              borderRadius: context.shape.ctl,
              padding: const EdgeInsets.fromLTRB(
                Space.xxs,
                Space.xs,
                Space.xxs,
                Space.xs + Blocks.depth,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: Layout.minTapTarget - Space.xs,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon20(place.icon, size: IconSize.lg, color: ink),
                    const Gap(Space.hair),
                    Text(
                      place.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: ts(
                        context.type.uiSmall,
                        ink,
                        weight: Weight.strong,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
