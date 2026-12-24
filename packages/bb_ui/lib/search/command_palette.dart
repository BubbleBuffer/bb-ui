// The command palette panel: a query field over a grouped list of commands,
// fuzzy-filtered as you type. Up and Down move the selection, Enter runs the selected command, Escape closes, Tab stays in the
// field. A disabled command is listed and can be selected, but Enter and a
// tap do not run it. The host owns the commands and what running one does;
// [showCommandPalette] puts the panel over the page and restores focus.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../fields/fields.dart';
import '../foundation/local_intent.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../layout/lines.dart';
import '../lists/list_cursor.dart';
import '../menus/keycap.dart';
import '../tokens.dart';
import 'fuzzy.dart';
import 'list_search.dart';
import 'palette_command.dart';
import 'search_result.dart';
import 'search_result_widgets.dart';

/// A match only in a command's subtitle ranks below every title match.
const _subtitlePenalty = 5000;

/// The row height of a command, the group header's and the query field's.
class PaletteMetrics {
  const PaletteMetrics._();
  static double row(Metrics m) => m.listRow.height;
  static double get header => ControlSize.md.height;
  static double get field => ControlSize.xxl.height;
  static const listPadding = EdgeInsets.fromLTRB(
    Space.xs,
    Space.xxs,
    Space.xs,
    Space.sm,
  );
}

/// A command that matches, and where.
typedef _Row = ({PaletteCommand command, List<TextRange> marks});

typedef _Hit = (int score, int order, PaletteCommand command, List<TextRange>);

/// The commands that match [query], grouped. Ungrouped commands come first,
/// then groups in the order they first appear; within a group the better
/// match comes first, and equal matches keep the host's order.
List<_Row> _filter(List<PaletteCommand> commands, String query) {
  final hits = <_Hit>[];
  for (var i = 0; i < commands.length; i++) {
    final command = commands[i];
    var match = fuzzyMatch(query, command.title);
    if (match == null && command.subtitle.isNotEmpty) {
      final sub = fuzzyMatch(query, command.subtitle);
      // A hit in the subtitle ranks below any in the title, and marks nothing.
      if (sub != null) {
        match = FuzzyMatch(sub.score - _subtitlePenalty, const []);
      }
    }
    if (match != null) hits.add((match.score, i, command, match.ranges));
  }
  final groups = <String?>[null];
  for (final command in commands) {
    if (!groups.contains(command.group)) groups.add(command.group);
  }
  final out = <_Row>[];
  for (final group in groups) {
    final inGroup = [
      for (final hit in hits)
        if (hit.$3.group == group) hit,
    ]..sort((a, b) => a.$1 != b.$1 ? b.$1.compareTo(a.$1) : a.$2 - b.$2);
    for (final hit in inGroup) {
      out.add((command: hit.$3, marks: hit.$4));
    }
  }
  return out;
}

class CommandPalette extends StatefulWidget {
  const CommandPalette({
    super.key,
    required this.commands,
    required this.onRun,
    required this.onClose,
    this.initialQuery = '',
    this.placeholder = 'Search commands…',
    this.emptyNote = 'No matching commands',
    this.fieldKey,
    this.autofocus = true,
  });

  /// The commands to list, in the host's order.
  final List<PaletteCommand> commands;

  /// Called with the command the user ran, by Enter or a tap. Never called
  /// for a disabled command.
  final ValueChanged<PaletteCommand> onRun;

  /// Called when the user asks to close: Escape, or Cancel on a phone.
  final VoidCallback onClose;

  final String initialQuery;
  final String placeholder;

  /// Shown instead of the list when nothing matches.
  final String emptyNote;

  /// The query field's key.
  final Key? fieldKey;

  /// Whether the field takes focus when the palette opens.
  final bool autofocus;

  @override
  State<CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<CommandPalette> {
  late final _controller = TextEditingController(text: widget.initialQuery);
  late final _focus = FocusNode(onKeyEvent: _key);
  final _reveal = ListReveal();
  late final _search = ListSearch<_Row>(
    find: (query) => _filter(widget.commands, query),
    idOf: (row) => row.command.id,
  );

  @override
  void initState() {
    super.initState();
    _search
      ..search(widget.initialQuery)
      ..addListener(_changed);
    _focus.addListener(_changed);
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(CommandPalette old) {
    super.didUpdateWidget(old);
    if (old.commands != widget.commands) _search.refresh();
  }

  @override
  void dispose() {
    _focus.removeListener(_changed);
    _focus.dispose();
    _controller.dispose();
    _search.dispose();
    _reveal.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  void _query(String text) {
    _search.search(text);
    _reveal.top();
  }

  void _run(PaletteCommand command) {
    if (command.enabled) widget.onRun(command);
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    // The field is the only stop.
    if (e.logicalKey == LogicalKeyboardKey.tab) return KeyEventResult.handled;
    final result = _search.onKey(
      e,
      onPick: (row) => _run(row.command),
      onClose: widget.onClose,
      editing: _controller.value,
      reveal: _reveal,
    );
    // With nothing to run, Enter must not take the focus off the field.
    final enter =
        e.logicalKey == LogicalKeyboardKey.enter ||
        e.logicalKey == LogicalKeyboardKey.numpadEnter;
    return enter && _search.items.isEmpty ? KeyEventResult.handled : result;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final m = context.metrics;
    // On a compact window the palette fills it, with no frame of its own
    // (showCommandPalette makes the same choice).
    final full = context.windowSizeClass.isCompact;
    final rows = _search.items;
    // Each group's name, then its rows by their place in [rows].
    final lines = <Object>[
      for (final (i, row) in rows.indexed) ...[
        if (row.command.group case final group?
            when i == 0 || rows[i - 1].command.group != group)
          group,
        i,
      ],
    ];
    final Widget body;
    if (rows.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.all(Space.lg),
        child: Text(
          widget.emptyNote,
          key: const ValueKey('palette-empty'),
          style: ts(ty.ui, c.textTertiary, weight: Weight.regular),
        ),
      );
    } else {
      body = ListView.builder(
        controller: _reveal.scroll,
        shrinkWrap: !full,
        padding: PaletteMetrics.listPadding,
        itemCount: lines.length,
        itemBuilder: (context, i) {
          final line = lines[i];
          if (line is String) {
            return SizedBox(
              height: PaletteMetrics.header,
              child: SearchGroupHeader(
                SearchResultSection(id: line, label: line, results: const []),
                key: ValueKey('palette-group-$line'),
              ),
            );
          }
          final at = line as int;
          final (:command, :marks) = rows[at];
          return RevealRow(
            reveal: _reveal,
            index: at,
            child: _PaletteRow(
              key: command.rowKey ?? ValueKey('palette-row-${command.id}'),
              command: command,
              marks: marks,
              active: at == _search.active,
              onHover: () => _search.activate(at),
              onTap: () {
                _search.activate(at);
                _run(command);
              },
            ),
          );
        },
      );
    }
    final frame = full
        ? (Widget child) => ColoredBox(color: c.bgElevated, child: child)
        : (Widget child) => BlockCard(child: child);
    return frame(
      BlockClip(
        borderRadius: full ? BorderRadius.zero : context.shape.panel,
        child: Column(
          mainAxisSize: full ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: PaletteMetrics.field,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: EdgeInsets.only(
                      left: Space.lg,
                      right: full ? Space.xxs : Space.lg,
                    ),
                    child: Row(
                      children: [
                        Icon20(
                          Ico.search,
                          size: m.iconSmall,
                          color: c.iconTertiary,
                        ),
                        Gap(m.iconGap),
                        Expanded(
                          child: PlainField(
                            key: widget.fieldKey,
                            controller: _controller,
                            focusNode: _focus,
                            style: ts(
                              ty.body,
                              c.textPrimary,
                              weight: Weight.regular,
                            ),
                            placeholder: widget.placeholder,
                            onChanged: _query,
                          ),
                        ),
                        if (full)
                          LocalActions(
                            child: TextBtn(
                              'Cancel',
                              key: const ValueKey('palette-cancel'),
                              size: ControlSize.xl,
                              intent: LocalIntent(widget.onClose),
                            ),
                          )
                        else
                          const Keycap('Esc'),
                      ],
                    ),
                  ),
                  if (_focus.hasFocus)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: Stroke.bold,
                      child: ColoredBox(
                        key: const ValueKey('palette-field-focus'),
                        color: c.focus,
                      ),
                    ),
                ],
              ),
            ),
            HLine(color: c.divider),
            if (full) Expanded(child: body) else Flexible(child: body),
          ],
        ),
      ),
    );
  }
}

class _PaletteRow extends StatelessWidget {
  const _PaletteRow({
    super.key,
    required this.command,
    required this.marks,
    required this.active,
    required this.onHover,
    required this.onTap,
  });
  final PaletteCommand command;
  final List<TextRange> marks;
  final bool active;
  final VoidCallback onHover, onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final m = context.metrics;
    final enabled = command.enabled;
    final icon = command.icon;
    final reason = command.disabledReason;
    final shortcut = command.shortcutLabel;
    final Widget? trailing = !enabled
        ? (reason == null || reason.isEmpty
              ? null
              : Text(
                  reason,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(ty.uiSmall, c.textTertiary, weight: Weight.regular),
                ))
        : (shortcut == null || shortcut.isEmpty ? null : Keycap(shortcut));
    return ControlMark(
      intent: command.intent,
      control: runtimeType,
      controlKey: key,
      enabled: command.enabled,
      label: command.title,
      icon: command.icon,
      child: Semantics(
        button: true,
        enabled: enabled,
        selected: active,
        label: command.title,
        excludeSemantics: true,
        onTap: enabled ? onTap : null,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onHover: (_) => onHover(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              height: PaletteMetrics.row(m),
              child: DecoratedBox(
                decoration: BlockDecoration(
                  color: active ? c.bgHover : null,
                  borderRadius: context.shape.ctl,
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (active)
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: Stroke.bold,
                        child: ColoredBox(
                          key: const ValueKey('palette-active-bar'),
                          color: c.threadStrong,
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: m.padX),
                      child: Row(
                        children: [
                          SizedBox(
                            width: m.iconSmall.px,
                            child: icon == null
                                ? null
                                : Icon20(
                                    icon,
                                    size: m.iconSmall,
                                    color: enabled
                                        ? c.iconSecondary
                                        : c.iconTertiary,
                                  ),
                          ),
                          Gap(m.iconGap),
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: HighlightedText(
                                    command.title,
                                    highlights: marks,
                                    style: ts(
                                      ty.item,
                                      enabled ? c.textPrimary : c.textDisabled,
                                      weight: Weight.regular,
                                    ),
                                  ),
                                ),
                                if (command.subtitle.isNotEmpty) ...[
                                  const Gap(Space.md),
                                  Flexible(
                                    child: Text(
                                      command.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: ts(
                                        ty.uiSmall,
                                        c.textTertiary,
                                        weight: Weight.regular,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (trailing != null) ...[
                            const Gap(Space.md),
                            Flexible(flex: 0, child: trailing),
                          ],
                        ],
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
