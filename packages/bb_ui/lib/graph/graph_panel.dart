// The panel beside or below the map: the selected box or arrow, the choice of
// where a new arrow leads, and trying the graph out. Everything the map does
// can be done here without dragging.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../choices/settings_controls.dart';
import '../fields/field.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../lists/list_row.dart';
import '../panels/property_panel.dart';
import '../panels/section_header.dart';
import '../status/progress_bar.dart';
import '../status/status_pill.dart';
import '../tokens.dart';
import 'graph_model.dart';
import 'graph_rules.dart';
import 'graph_session.dart';

class GraphPanel extends StatelessWidget {
  const GraphPanel({
    super.key,
    required this.session,
    required this.onNewNode,
    this.closes = false,
  });

  final GraphSession session;

  /// Adds a box, at a place the map finds.
  final VoidCallback onNewNode;

  /// Whether it has a button that closes it.
  final bool closes;

  /// Whether a narrow view has something to show here.
  static bool hasContent(GraphSession session) =>
      session.trying ||
      session.connecting != null ||
      session.wholeShown ||
      session.controller.selectedNode != null ||
      session.controller.selectedLink != null;

  @override
  Widget build(BuildContext context) {
    final graph = session.graph;
    final controller = session.controller;
    final (String id, Widget body) = switch (null) {
      _ when session.trying => ('try', _TryPanel(session)),
      _ when session.connecting != null => (
        'connect',
        _ConnectPanel(session, onNewNode: onNewNode),
      ),
      _ => switch ((
        graph.node(controller.selectedNode),
        graph.link(controller.selectedLink),
      )) {
        (final node?, _) => (
          'node-${node.id}',
          _NodePanel(session, node, closes: closes),
        ),
        (_, final link?) => (
          'link-${link.id}',
          _LinkPanel(session, link, closes: closes),
        ),
        _ => ('graph', _GraphPanel(session, closes: closes)),
      },
    };
    return ColoredBox(
      color: context.colors.bgSecondary,
      child: SingleChildScrollView(
        key: ValueKey(id),
        padding: const EdgeInsets.all(Space.md),
        child: body,
      ),
    );
  }
}

/// A heading with what belongs under it.
class _Part extends StatelessWidget {
  const _Part(this.title, {required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Gap(Space.lg),
      SectionLabel(title),
      const Gap(Space.xxs),
      ...children,
    ],
  );
}

class _Close extends StatelessWidget {
  const _Close(this.session);
  final GraphSession session;

  @override
  Widget build(BuildContext context) => Button.icon(
    Ico.close,
    key: const ValueKey('graph-panel-close'),
    semanticLabel: 'Close',
    intent: Run(() => session.showWhole(shown: false)),
  );
}

Widget? _picture(
  BuildContext context,
  GraphSession session,
  GraphNode node, {
  IconSize size = IconSize.xxl,
}) {
  final picture = session.look.nodePicture?.call(context, session.graph, node);
  return picture == null
      ? null
      : SizedBox.square(dimension: size.px, child: picture);
}

class _NodePanel extends StatelessWidget {
  const _NodePanel(this.session, this.node, {required this.closes});
  final GraphSession session;
  final GraphNode node;
  final bool closes;

  @override
  Widget build(BuildContext context) {
    final look = session.look;
    final words = look.words;
    final graph = session.graph;
    final controller = session.controller;
    final leaves = graph.from(node.id);
    final enters = graph.into(node.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Space.xs,
          children: [
            Expanded(child: _NameField(session, node)),
            if (closes) _Close(session),
          ],
        ),
        const Gap(Space.sm),
        // Before the app's settings: below a map on a phone only this shows
        // without scrolling, and it is how a finger makes an arrow.
        Wrap(
          spacing: Space.xs,
          runSpacing: Space.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Button.quiet(
              key: const ValueKey('graph-add-link'),
              label: 'Add ${words.link.toLowerCase()}',
              icon: Ico.plus,
              intent: Run(
                session.canAddLink ? () => session.connectFrom(node.id) : null,
                id: 'graph-add-link',
              ),
            ),
            graph.start == node.id
                ? StatusPill(
                    words.start,
                    kind: StatusKind.positive,
                    icon: Ico.play,
                  )
                : Button.quiet(
                    key: const ValueKey('graph-start'),
                    label: 'Start here',
                    icon: Ico.play,
                    intent: Run(() => controller.setStart(node.id)),
                  ),
          ],
        ),
        if (look.nodeSettings case final settings?) ...[
          const Gap(Space.sm),
          settings(context, node),
        ],
        if (leaves.isNotEmpty)
          _Part(
            words.leaves,
            children: [
              for (final link in leaves)
                _LinkRow(session, link, other: graph.node(link.to)!),
            ],
          ),
        if (enters.isNotEmpty)
          _Part(
            words.enters,
            children: [
              for (final link in enters)
                _LinkRow(session, link, other: graph.node(link.from)!),
            ],
          ),
        const Gap(Space.lg),
        Align(
          alignment: Alignment.centerLeft,
          child: Button.danger(
            key: const ValueKey('graph-remove'),
            label: 'Remove',
            semanticLabel: 'Remove ${words.node.toLowerCase()}',
            icon: Ico.trash,
            intent: Run(() => controller.removeNode(node.id)),
          ),
        ),
      ],
    );
  }
}

/// An arrow as a row: what it waits for, and the box at its other end.
class _LinkRow extends StatelessWidget {
  const _LinkRow(this.session, this.link, {required this.other});
  final GraphSession session;
  final GraphLink link;
  final GraphNode other;

  @override
  Widget build(BuildContext context) {
    final look = session.look;
    final graph = session.graph;
    final marks = look.linkMarks?.call(graph, link) ?? const [];
    return ListRow(
      key: ValueKey('graph-row-${link.id}'),
      label: look.linkLabel(graph, link),
      detail: [
        for (final mark in marks) mark.label ?? mark.text,
        ?look.linkProblem?.call(graph, link),
      ].join(', ').orNull,
      icon: look.linkIcon?.call(graph, link) ?? Ico.arrowRight,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.xs,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Sizes.labelColumn),
            child: Text(
              other.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(context.type.uiSmall, context.colors.textSecondary),
            ),
          ),
          ?_picture(context, session, other, size: IconSize.xl),
        ],
      ),
      intent: Run(
        () => session.controller.select(link: link.id),
        id: 'graph-row-${link.id}',
      ),
    );
  }
}

extension on String {
  String? get orNull => isEmpty ? null : this;
}

/// The name, taken over as it is typed while it can be one.
class _NameField extends StatefulWidget {
  const _NameField(this.session, this.node);
  final GraphSession session;
  final GraphNode node;

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final _text = TextEditingController(text: widget.node.name);
  final _focus = FocusNode();
  String? _problem;
  late int _naming = widget.session.naming;

  @override
  void initState() {
    super.initState();
    // Opened to type a name: a box that was just added.
    if (widget.session.lastNamed == widget.node.id) _take();
  }

  void _take() {
    widget.session.lastNamed = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focus.requestFocus();
      _text.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _text.text.length,
      );
    });
  }

  @override
  void didUpdateWidget(_NameField old) {
    super.didUpdateWidget(old);
    if (_naming != widget.session.naming) {
      _naming = widget.session.naming;
      _take();
    }
    // Undo, or another box.
    if (old.node.name != widget.node.name && _text.text != widget.node.name) {
      _text.text = widget.node.name;
      _problem = null;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed(String text) {
    final session = widget.session;
    final name = text.trim();
    final problem = name.isEmpty
        ? 'A name is needed'
        : session.look.nameProblem?.call(session.graph, widget.node, name);
    setState(() => _problem = problem);
    if (problem != null || name == widget.node.name) return;
    session.controller.updateNode(
      widget.node.id,
      (n) => n.copyWith(name: name),
      gesture: 'name ${widget.node.id}',
    );
  }

  @override
  Widget build(BuildContext context) => Field(
    key: const ValueKey('graph-name'),
    controller: _text,
    focusNode: _focus,
    semanticLabel: 'Name',
    error: _problem,
    autocorrect: false,
    onChanged: _changed,
    onBlur: (_) {
      widget.session.controller.endGesture();
      if (_problem == null) return;
      _text.text = widget.node.name;
      setState(() => _problem = null);
    },
  );
}

class _LinkPanel extends StatelessWidget {
  const _LinkPanel(this.session, this.link, {required this.closes});
  final GraphSession session;
  final GraphLink link;
  final bool closes;

  @override
  Widget build(BuildContext context) {
    final look = session.look;
    final graph = session.graph;
    final controller = session.controller;
    final own = graph.from(link.from);
    final place = own.indexWhere((l) => l.id == link.id);
    Widget end(String label, String value, GraphLink Function(String) change) =>
        PropertyRow(
          label: label,
          child: SelectButton<String>(
            key: ValueKey('graph-${label.toLowerCase()}'),
            value: value,
            options: [for (final n in graph.nodes) n.id],
            labelOf: (id) => graph.node(id)?.name ?? '',
            title: label,
            intent: (id) =>
                Run(() => controller.updateLink(link.id, (_) => change(id))),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.sm,
      children: [
        Row(
          children: [
            Expanded(
              child: SectionHeader(look.linkLabel(graph, link), large: false),
            ),
            if (closes) _Close(session),
          ],
        ),
        if (look.linkProblem?.call(graph, link) case final problem?)
          Align(
            alignment: Alignment.centerLeft,
            child: StatusPill(problem, kind: StatusKind.danger),
          ),
        end('From', link.from, (id) => link.copyWith(from: id)),
        end('To', link.to, (id) => link.copyWith(to: id)),
        if (look.linkSettings case final settings?) settings(context, link),
        if (own.length > 1)
          PropertyRow(
            label: 'Order',
            child: Row(
              spacing: Space.xs,
              children: [
                Text(
                  '${place + 1} of ${own.length}',
                  style: ts(context.type.ui, context.colors.textPrimary),
                ),
                Button.icon(
                  Ico.arrowUp,
                  key: const ValueKey('graph-earlier'),
                  semanticLabel: 'Earlier',
                  tooltip: 'Earlier',
                  intent: Run(
                    place == 0 ? null : () => controller.moveLink(link.id, -1),
                  ),
                ),
                Button.icon(
                  Ico.arrowDown,
                  key: const ValueKey('graph-later'),
                  semanticLabel: 'Later',
                  tooltip: 'Later',
                  intent: Run(
                    place == own.length - 1
                        ? null
                        : () => controller.moveLink(link.id, 1),
                  ),
                ),
              ],
            ),
          ),
        const Gap(Space.xs),
        Wrap(
          spacing: Space.xs,
          runSpacing: Space.xs,
          children: [
            Button.danger(
              key: const ValueKey('graph-remove'),
              label: 'Remove',
              semanticLabel: 'Remove ${look.words.link.toLowerCase()}',
              icon: Ico.trash,
              intent: Run(() => controller.removeLink(link.id)),
            ),
          ],
        ),
      ],
    );
  }
}

/// Every box as a row, for a finger, a keyboard or a screen reader.
class _ConnectPanel extends StatelessWidget {
  const _ConnectPanel(this.session, {required this.onNewNode});
  final GraphSession session;
  final VoidCallback onNewNode;

  @override
  Widget build(BuildContext context) {
    final graph = session.graph;
    final from = session.connecting!;
    final words = session.look.words;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader('${graph.node(from)?.name} to …', large: false),
        const Gap(Space.sm),
        for (final node in graph.nodes)
          ListRow(
            key: ValueKey('graph-to-${node.id}'),
            label: node.name,
            detail: node.id == from
                ? 'Back to itself'
                : session.look.nodeDetail?.call(graph, node),
            leading: _picture(context, session, node),
            selected: session.target == node.id,
            intent: Run(
              () => session.connectTo(node.id),
              id: 'graph-to-${node.id}',
            ),
          ),
        if (session.canAddNode)
          ListRow(
            key: const ValueKey('graph-to-new'),
            label: 'New ${words.node.toLowerCase()}',
            icon: Ico.plus,
            intent: Run(onNewNode, id: 'graph-to-new'),
          ),
      ],
    );
  }
}

/// The graph as a whole: the app's settings and every box.
class _GraphPanel extends StatelessWidget {
  const _GraphPanel(this.session, {required this.closes});
  final GraphSession session;
  final bool closes;

  @override
  Widget build(BuildContext context) {
    final graph = session.graph;
    final look = session.look;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: SectionLabel(look.words.nodes)),
            if (closes) _Close(session),
          ],
        ),
        const Gap(Space.xxs),
        for (final node in graph.nodes)
          ListRow(
            key: ValueKey('graph-row-${node.id}'),
            label: node.name,
            detail: look.nodeDetail?.call(graph, node),
            leading: _picture(context, session, node),
            trailing: graph.start == node.id
                ? StatusPill(look.words.start, kind: StatusKind.positive)
                : null,
            intent: Run(
              () => session.controller.select(node: node.id),
              id: 'graph-row-${node.id}',
            ),
          ),
        if (look.graphSettings case final settings?) ...[
          const Gap(Space.lg),
          settings(context),
        ],
      ],
    );
  }
}

const _nowPicture = Space.xxxl * 2, _nowPictureCompact = Space.xxl * 2;

class _TryPanel extends StatelessWidget {
  const _TryPanel(this.session);
  final GraphSession session;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final graph = session.graph;
    final look = session.look;
    final node = graph.node(session.at)!;
    final picture = look.nodePicture?.call(context, graph, node);
    final events = session.rules!.events(graph);
    final timer = session.timer;
    final waits = timer == null ? null : graph.link(timer.link);
    final compact = context.sizeClass.isCompact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: Space.md,
          children: [
            if (picture != null)
              SizedBox.square(
                dimension: compact ? _nowPictureCompact : _nowPicture,
                child: picture,
              ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      node.name,
                      style: tsDisplay(context.type.h3, c.textPrimary),
                    ),
                    if (session.trail.firstOrNull case final step?)
                      Text(
                        step.event,
                        style: ts(context.type.uiSmall, c.textSecondary),
                      ),
                  ],
                ),
              ),
            ),
            Button.icon(
              Ico.rotateCcw,
              key: const ValueKey('graph-restart'),
              semanticLabel: 'Start over',
              tooltip: 'Start over',
              intent: Run(session.tryOut),
            ),
          ],
        ),
        if (waits != null) ...[
          const Gap(Space.sm),
          Row(
            spacing: Space.sm,
            children: [
              Expanded(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(session.waits),
                  tween: Tween(begin: 0, end: 1),
                  duration: timer!.after,
                  builder: (context, value, _) => ProgressBar(
                    value: value,
                    semanticLabel: look.linkLabel(graph, waits),
                  ),
                ),
              ),
              Button.quiet(
                key: const ValueKey('graph-skip'),
                label: 'Skip ${_time(timer.after)}',
                intent: Run(session.skipWait, id: 'graph-skip'),
              ),
            ],
          ),
        ],
        const Gap(Space.md),
        Wrap(
          spacing: Space.xs,
          runSpacing: Space.xs,
          children: [
            for (final event in events)
              if (event.on == null) _event(event),
          ],
        ),
        for (final event in events)
          if (event.on case final on?) ...[
            const Gap(Space.sm),
            PropertyRow(
              label: event.label,
              labelWidth: Widths.popover - Sizes.labelColumn,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Toggle(
                  key: ValueKey('graph-event-${event.id}'),
                  value: on,
                  semanticLabel: event.label,
                  intent: (_) => Run(
                    () => session.happen(event),
                    id: 'graph-event-${event.id}',
                  ),
                ),
              ),
            ),
          ],
        if (!compact && session.trail.length > 1)
          _Part(
            'Before',
            children: [
              for (final step in session.trail.skip(1))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.hair),
                  child: Text(
                    [step.event, ?graph.node(step.to)?.name].join(' → '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(context.type.uiSmall, c.textSecondary),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _event(GraphEvent event) => Button.secondary(
    key: ValueKey('graph-event-${event.id}'),
    label: event.label,
    icon: event.icon,
    intent: Run(() => session.happen(event), id: 'graph-event-${event.id}'),
  );
}

String _time(Duration time) {
  const second = Duration.millisecondsPerSecond;
  final ms = time.inMilliseconds;
  return ms % second == 0
      ? '${ms ~/ second} s'
      : '${(ms / second).toStringAsFixed(1)} s';
}
