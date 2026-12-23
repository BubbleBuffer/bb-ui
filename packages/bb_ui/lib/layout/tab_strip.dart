// A strip of tabs: an underline marks the selected one, an optional count
// follows the label, and the arrow keys move between tabs.

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/hover.dart';
import '../foundation/sliding_mark.dart';
import '../icons/icons.dart';
import 'layout.dart';
import '../tokens.dart';

/// One tab of a [TabStrip].
class TabOption<T> {
  const TabOption({
    required this.value,
    required this.label,
    this.icon,
    this.count,
    this.key,
  });

  /// The value the strip selects.
  final T value;
  final String label;

  /// Drawn before the label.
  final Ico? icon;

  /// A number after the label, such as the items behind the tab; read out with
  /// the label.
  final int? count;

  /// Placed on the tab's interactive surface.
  final Key? key;
}

/// Tabs for views of one pane. Exactly one is selected and is the one tab stop:
/// Left and Right (Home and End) select and focus the previous or next tab,
/// wrapping at the ends. Selecting sends `intent(value)`; with no enabled Action
/// for it every tab is drawn disabled.
class TabStrip<T> extends StatefulWidget {
  const TabStrip({
    super.key,
    required this.value,
    required this.tabs,
    required this.intent,
    this.semanticLabel,
  });

  final T value;
  final List<TabOption<T>> tabs;

  /// The Intent for a tab that is activated.
  final Intent Function(T value) intent;

  /// What the tabs choose between, for assistive technology.
  final String? semanticLabel;

  @override
  State<TabStrip<T>> createState() => _TabStripState<T>();
}

class _TabStripState<T> extends State<TabStrip<T>> {
  List<FocusNode> _nodes = const [];

  void _syncNodes() {
    while (_nodes.length < widget.tabs.length) {
      _nodes = [..._nodes, FocusNode(debugLabel: 'Tab')];
    }
    while (_nodes.length > widget.tabs.length) {
      _nodes.last.dispose();
      _nodes = _nodes.sublist(0, _nodes.length - 1);
    }
  }

  @override
  void initState() {
    super.initState();
    _syncNodes();
  }

  @override
  void didUpdateWidget(TabStrip<T> old) {
    super.didUpdateWidget(old);
    _syncNodes();
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _select(ValueChanged<T> change, int index) {
    change(widget.tabs[index].value);
    // The tab is a tab stop once it is selected: focus it after the rebuild.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && index < _nodes.length) _nodes[index].requestFocus();
    });
  }

  KeyEventResult _onKey(ValueChanged<T>? change, KeyEvent event) {
    final count = widget.tabs.length;
    if (change == null || count < 2) return KeyEventResult.ignored;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final at = widget.tabs.indexWhere((o) => o.value == widget.value);
    if (at < 0) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final int next;
    if (key == LogicalKeyboardKey.arrowRight) {
      next = (at + 1) % count;
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      next = (at - 1 + count) % count;
    } else if (key == LogicalKeyboardKey.home) {
      next = 0;
    } else if (key == LogicalKeyboardKey.end) {
      next = count - 1;
    } else {
      return KeyEventResult.ignored;
    }
    _select(change, next);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final change = valueHandler<T>(context, widget.intent, widget.value);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) => _onKey(change, event),
      child: Semantics(
        container: true,
        label: widget.semanticLabel,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SlidingMark(
            index: widget.tabs.indexWhere((o) => o.value == widget.value),
            count: widget.tabs.length,
            place: (tab) => Rect.fromLTRB(
              tab.left + Space.sm,
              tab.bottom - Blocks.depth,
              tab.right - Space.sm,
              tab.bottom,
            ),
            decoration: BlockDecoration(
              color: change == null
                  ? context.colors.textDisabled
                  : context.colors.textPrimary,
              borderRadius: BorderRadius.circular(Radii.sm),
            ),
            builder: (context, keys) => Row(
              children: [
                for (var i = 0; i < widget.tabs.length; i++) ...[
                  if (i > 0) const Gap(Space.hair),
                  KeyedSubtree(
                    key: keys[i],
                    child: _Tab<T>(
                      option: widget.tabs[i],
                      node: _nodes[i],
                      selected: widget.tabs[i].value == widget.value,
                      intent: widget.intent(widget.tabs[i].value),
                      enabled: change != null,
                      onTap: change == null
                          ? null
                          : () => change(widget.tabs[i].value),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab<T> extends StatelessWidget {
  const _Tab({
    required this.option,
    required this.node,
    required this.selected,
    required this.intent,
    required this.enabled,
    required this.onTap,
  });

  final TabOption<T> option;
  final FocusNode node;
  final bool selected, enabled;
  final Intent intent;
  final VoidCallback? onTap;
  static void _keep() {}
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final count = option.count;
    final ink = !enabled
        ? c.textDisabled
        : selected
        ? c.textPrimary
        : c.textSecondary;
    final label = count == null ? option.label : '${option.label}, $count';
    return ControlMark(
      intent: intent,
      control: TabStrip,
      controlKey: option.key,
      isValue: true,
      enabled: enabled && !selected,
      label: option.label,
      icon: option.icon,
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
          label: label,
          excludeSemantics: true,
          onTap: selected ? null : onTap,
          // Only the selected tab is a tab stop.
          child: ExcludeFocus(
            excluding: !selected,
            child: Hover(
              key: option.key,
              focusNode: node,
              // A tap on the selected tab does nothing; the tab stays interactive.
              onTap: selected ? (enabled ? _keep : null) : onTap,
              lift: 0,
              borderRadius: context.shape.ctl,
              padding: const EdgeInsets.symmetric(horizontal: Space.sm),
              child: IntrinsicWidth(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: context.metrics.listRow.height - Stroke.bold,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (option.icon != null) ...[
                            Icon20(
                              option.icon!,
                              size: IconSize.xs,
                              color: enabled ? c.iconSecondary : c.textDisabled,
                            ),
                            const Gap(Space.xs),
                          ],
                          Text(
                            option.label,
                            maxLines: 1,
                            style: ts(ty.ui, ink, weight: Weight.strong),
                          ),
                          if (count != null) ...[
                            const Gap(Space.xs),
                            DecoratedBox(
                              decoration: BlockDecoration(
                                color: c.bgPressed,
                                borderRadius: Radii.pill,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: Space.xs,
                                ),
                                child: Text(
                                  '$count',
                                  style:
                                      ts(
                                        ty.caption,
                                        ink,
                                        weight: Weight.strong,
                                      ).copyWith(
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Padding(padding: EdgeInsets.only(top: Stroke.bold)),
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
