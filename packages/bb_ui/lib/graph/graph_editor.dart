// The editor: a toolbar, the map, and the panel beside it or below it.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../canvas.dart';
import '../choices/settings_controls.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../layout/lines.dart';
import '../status/feedback.dart';
import '../tokens.dart';
import 'graph_controller.dart';
import 'graph_look.dart';
import 'graph_map.dart';
import 'graph_panel.dart';
import 'graph_rules.dart';
import 'graph_session.dart';

/// The most of a narrow view the panel takes.
const _panelShare = .5;

/// The space a wide view needs before the panel stands beside the map.
const _besideWidth = 680.0;

/// Edits the graph in [controller] on a map, with a panel for what is
/// selected: beside the map, or below it in a narrow view.
///
/// ```dart
/// GraphEditor(
///   controller: controller,
///   look: GraphLook(linkLabel: (graph, link) => eventName(link.data)),
///   rules: MachineRules(),
/// )
/// ```
///
/// It fills the space it is given. Everything can be done by mouse, by touch
/// without dragging, and by keyboard: on the map the arrow keys go from box to
/// box, with Ctrl they move it, Enter names it, C connects it, N adds one and
/// Delete removes.
///
/// With [rules] the graph can be tried out.
class GraphEditor extends StatefulWidget {
  const GraphEditor({
    super.key,
    required this.controller,
    required this.look,
    this.rules,
    this.actions = const [],
  });

  final GraphController controller;
  final GraphLook look;
  final GraphRules? rules;

  /// The app's own controls, at the start of the toolbar.
  final List<Widget> actions;

  @override
  State<GraphEditor> createState() => _GraphEditorState();
}

class _GraphEditorState extends State<GraphEditor> {
  late var _session = _open();
  final _viewport = BbViewport();
  final _map = GlobalKey<GraphMapState>();
  final _focus = FocusNode(debugLabel: 'GraphMap');

  GraphSession _open() =>
      GraphSession(widget.controller, widget.look, widget.rules);

  @override
  void didUpdateWidget(GraphEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _session.dispose();
      _session = _open();
    } else {
      _session.update(widget.look, widget.rules);
    }
  }

  @override
  void dispose() {
    _session.dispose();
    _viewport.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _addNode() =>
      _session.addNode(_map.currentState?.freePlace() ?? Offset.zero);

  void _tidy() {
    final map = _map.currentState;
    if (map == null) return;
    final places = map.arrange();
    final graph = widget.controller.graph;
    widget.controller.edit(
      graph.copyWith(
        nodes: [
          for (final n in graph.nodes) n.copyWith(position: places[n.id]),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // The map learns its new bounds in this frame.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => _map.currentState?.fit())
        ..scheduleFrame();
    });
  }

  @override
  Widget build(BuildContext context) => AdaptiveLayout(
    builder: (context, _) => ListenableBuilder(
      listenable: _session,
      builder: (context, _) => CallbackShortcuts(
        bindings: _session.trying
            ? const {}
            : {
                for (final meta in [false, true]) ...{
                  SingleActivator(
                    LogicalKeyboardKey.keyZ,
                    control: !meta,
                    meta: meta,
                  ): widget.controller.undo,
                  SingleActivator(
                    LogicalKeyboardKey.keyZ,
                    control: !meta,
                    meta: meta,
                    shift: true,
                  ): widget.controller.redo,
                },
                const SingleActivator(LogicalKeyboardKey.keyY, control: true):
                    widget.controller.redo,
              },
        child: LayoutBuilder(
          builder: (context, box) => box.maxWidth >= _besideWidth
              ? _wide(context)
              : _narrow(context, box.maxHeight * _panelShare),
        ),
      ),
    ),
  );

  Widget _wide(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: Column(
          children: [
            _toolbar(context, narrow: false),
            const HLine(),
            Expanded(child: _canvas(context)),
          ],
        ),
      ),
      Container(
        width: Widths.dialog,
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: context.colors.border),
          ),
        ),
        child: GraphPanel(session: _session, onNewNode: _addNode),
      ),
    ],
  );

  Widget _narrow(BuildContext context, double panelRoom) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _toolbar(context, narrow: true),
      const HLine(),
      Expanded(child: _canvas(context)),
      if (GraphPanel.hasContent(_session))
        Container(
          constraints: BoxConstraints(maxHeight: panelRoom),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.colors.border)),
          ),
          child: GraphPanel(
            session: _session,
            onNewNode: _addNode,
            closes: true,
          ),
        ),
    ],
  );

  Widget _canvas(BuildContext context) => _session.graph.nodes.isEmpty
      ? EmptyState(
          icon: Ico.gitBranch,
          title: 'No ${_session.look.words.nodes.toLowerCase()} yet',
          action: Button.primary(
            label: 'Add',
            semanticLabel: 'Add ${_session.look.words.node.toLowerCase()}',
            icon: Ico.plus,
            intent: Run(_addNode),
          ),
        )
      : ClipRect(
          child: GraphMap(
            key: _map,
            session: _session,
            viewport: _viewport,
            focusNode: _focus,
          ),
        );

  Widget _toolbar(BuildContext context, {required bool narrow}) {
    final controller = widget.controller;
    final words = _session.look.words;
    final editing = !_session.trying;
    final add = 'Add ${words.node.toLowerCase()}';
    final addIntent = Run(
      _session.canAddNode ? _addNode : null,
      id: 'graph-add-node',
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.sm,
        vertical: Space.xs,
      ),
      child: Row(
        spacing: narrow ? 0 : Space.xs,
        children: [
          ...widget.actions,
          Button.icon(
            Ico.undo,
            key: const ValueKey('graph-undo'),
            semanticLabel: 'Undo',
            tooltip: 'Undo',
            intent: Run(editing && controller.canUndo ? controller.undo : null),
          ),
          Button.icon(
            Ico.redo,
            key: const ValueKey('graph-redo'),
            semanticLabel: 'Redo',
            tooltip: 'Redo',
            intent: Run(editing && controller.canRedo ? controller.redo : null),
          ),
          if (narrow)
            Button.icon(
              Ico.plus,
              key: const ValueKey('graph-add-node'),
              semanticLabel: add,
              tooltip: add,
              intent: addIntent,
            )
          else
            Button.quiet(
              key: const ValueKey('graph-add-node'),
              label: add,
              icon: Ico.plus,
              intent: addIntent,
            ),
          Button.icon(
            Ico.layoutGrid,
            key: const ValueKey('graph-tidy'),
            semanticLabel: 'Tidy up',
            tooltip: 'Tidy up',
            intent: Run(editing ? _tidy : null, id: 'graph-tidy'),
          ),
          if (narrow)
            Button.icon(
              Ico.slidersHorizontal,
              key: const ValueKey('graph-whole'),
              semanticLabel: words.nodes,
              tooltip: words.nodes,
              selected: _session.wholeShown,
              intent: Run(
                editing
                    ? () => _session.showWhole(shown: !_session.wholeShown)
                    : null,
                id: 'graph-whole',
              ),
            ),
          const Spacer(),
          if (widget.rules != null)
            Segmented<bool>(
              value: _session.trying,
              options: const [
                SegmentOption(
                  value: false,
                  label: 'Edit',
                  key: ValueKey('graph-mode-edit'),
                ),
                SegmentOption(
                  value: true,
                  label: 'Try',
                  key: ValueKey('graph-mode-try'),
                ),
              ],
              intent: (value) => Run(
                value
                    ? (_session.graph.start == null ? null : _session.tryOut)
                    : _session.edit,
                id: ('graph-mode', value),
              ),
            ),
        ],
      ),
    );
  }
}
