// CodeEditor: the viewer's body with a caret, typing and what makes typing code
// quick. The text and its changes are in the controller, the talk with keyboards
// and input methods is in CodeInput.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../icons/icons.dart';
import '../layout/lines.dart';
import '../tokens.dart';
import 'code_editor_controller.dart';
import 'code_input.dart';
import 'code_keys.dart';
import 'code_language.dart';
import 'code_mark.dart';
import 'code_pane.dart';
import 'code_suggest.dart';

/// A file to write in, with colours from the app's `CodeLanguages`.
///
/// The [controller] holds the text; [onChanged] is called after each change.
/// Marks stay with their lines while someone types, until the app gives others.
///
/// Tab indents. Someone who comes with the Tab key goes on with it too, until
/// they type or move the caret, and Escape gives Tab back its way out.
class CodeEditor extends CodePane {
  const CodeEditor({
    super.key,
    required this.controller,
    this.onChanged,
    this.suggest,
    this.title,
    this.language,
    this.marks = const [],
    this.wrap = false,
    this.toolbar = true,
    this.signs = codeSigns,
    this.focusNode,
    this.autofocus = false,
  });

  @override
  final CodeEditorController controller;

  /// Called after a change of the text. Read `controller.text` when it is
  /// needed, not each time: it puts all lines together.
  final VoidCallback? onChanged;

  /// Suggestions while someone types, and for Ctrl+Space.
  final CodeSuggest? suggest;

  /// A file name. It also tells the language when [language] is null.
  @override
  final String? title;

  /// A language's name, alias or file ending, as in `CodeLanguages`.
  @override
  final String? language;

  /// Errors, warnings and changed lines.
  @override
  final List<CodeMark> marks;

  /// Whether long lines go on in the next row. The toolbar has a button for it.
  @override
  final bool wrap;

  /// The bar with the title and the buttons.
  @override
  final bool toolbar;

  /// The keys above a phone's keyboard.
  final List<String> signs;
  @override
  final FocusNode? focusNode;

  /// Whether it takes the keyboard as soon as it is there.
  final bool autofocus;

  @override
  State<CodeEditor> createState() => _CodeEditorState();
}

/// The signs code needs and a phone's keyboard hides.
const codeSigns = [
  '{', '}', '(', ')', '[', ']', '=', ';', ':', '.', '"', "'", '<', '>', //
  '/', r'\', '|', '&', '!', '#', r'$', '_', '+', '-', '*', '`',
];

class _CodeEditorState extends CodePaneState<CodeEditor> {
  @override
  CodeEditorController get controller => widget.controller;

  late final _input = CodeInput(
    controller: () => controller,
    config: () => TextInputConfiguration(
      viewId: View.of(context).viewId,
      inputType: TextInputType.multiline,
      inputAction: TextInputAction.newline,
      autocorrect: false,
      enableSuggestions: false,
      textCapitalization: TextCapitalization.none,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      keyboardAppearance: context.colors.dark
          ? Brightness.dark
          : Brightness.light,
    ),
    style: () => TextInputStyle(
      // A page does not know the fonts Flutter has loaded. One with letters of
      // about the same width keeps the windows of input methods by the caret.
      fontFamily: kIsWeb ? 'monospace' : style.style.fontFamily,
      fontSize: style.scaler.scale(style.style.fontSize!),
      fontWeight: style.style.fontWeight,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.left,
      lineHeight: style.height,
    ),
    place: (start) {
      final box = _box;
      if (box == null) return null;
      return (
        size: box.size,
        transform: box.getTransformTo(null),
        caret:
            pointOf(controller.selection.extent) &
            Size(Stroke.regular, style.height),
        start: pointOf(start),
      );
    },
    placeAt: (from, by) => placeAt(pointOf(from) + by),
    onClosed: focus.unfocus,
  );

  RenderBox? get _box {
    final box = body.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box : null;
  }

  @override
  void initState() {
    super.initState();
    controller.runsOf = runsOf;
    _version = controller.version;
    for (final scroll in [vertical, horizontal]) {
      scroll.addListener(() => later(_input.moved));
    }
    if (widget.autofocus) later(focus.requestFocus);
  }

  @override
  void didUpdateWidget(CodeEditor old) {
    if (!identical(old.controller, controller)) {
      old.controller.runsOf = null;
      controller.runsOf = runsOf;
      _version = controller.version;
      _closeList();
    }
    controllerChanged(old.controller);
    super.didUpdateWidget(old);
    _input.sync();
  }

  @override
  void dispose() {
    controller.runsOf = null;
    _blink?.cancel();
    _input.close();
    super.dispose();
    _caret.dispose();
  }

  // --- What happens.

  late int _version;

  @override
  void changed() {
    super.changed();
    final typed = controller.version != _version;
    _version = controller.version;
    _startBlink();
    _input.sync();
    if (typed) {
      _leaving = handles = false;
      switch (controller.lastChange) {
        case CodeChange.typing || CodeChange.composing:
          unawaited(_ask(asked: false));
        case CodeChange.deleting when _list.isNotEmpty:
          unawaited(_ask(asked: false));
        case _:
          _closeList();
      }
      widget.onChanged?.call();
    } else {
      _closeList();
    }
  }

  /// Whether Tab goes on to the next control instead of indenting.
  bool _leaving = false;

  @override
  bool get showsRing => _leaving;

  @override
  void focusChanged(bool has) {
    if (has) {
      _leaving = HardwareKeyboard.instance.logicalKeysPressed.contains(
        LogicalKeyboardKey.tab,
      );
      _input.open();
    } else {
      _input.close();
      controller.compose(null);
      handles = false;
      _closeList();
    }
    _startBlink();
  }

  @override
  void roomChanged() {
    if (focus.hasFocus) reveal(controller.selection.extent);
  }

  @override
  void tapped(CodePosition place) {
    final again =
        focus.hasFocus && controller.selection == CodeSelection.at(place);
    takeFocus();
    _input.open();
    _leaving = false;
    selectionBar = again && !(handles && selectionBar);
    handles = true;
    if (again) {
      setState(() {});
    } else {
      controller.selection = CodeSelection.at(place);
    }
  }

  @override
  void takeFocus() {
    super.takeFocus();
    _leaving = false;
    if (focus.hasFocus) _input.open();
  }

  // --- The caret.

  final _caret = ValueNotifier(true);
  Timer? _blink;

  void _startBlink() {
    _blink?.cancel();
    _blink = null;
    _caret.value = true;
    if (!focus.hasFocus || MediaQuery.disableAnimationsOf(context)) return;
    _blink = Timer.periodic(_blinks, (_) => _caret.value = !_caret.value);
  }

  static const _blinks = Duration(milliseconds: 500);

  @override
  bool get typing => true;

  @override
  int? get currentLine =>
      focus.hasFocus ? controller.selection.extent.line : null;

  @override
  CodeSelection? get composing => controller.composing;

  (int, CodeSelection, (CodePosition, CodePosition)?)? _bracketsAt;

  (CodePosition, CodePosition)? get _brackets {
    final selection = controller.selection;
    if (_bracketsAt case (final version, final at, final brackets)
        when version == controller.version && at == selection) {
      return brackets;
    }
    final brackets = controller.brackets;
    _bracketsAt = (controller.version, selection, brackets);
    return brackets;
  }

  @override
  Widget wrapCode(BuildContext context, Widget code) {
    final CodePosition(:line) = controller.selection.extent;
    return Semantics(
      container: true,
      excludeSemantics: true,
      textField: true,
      multiline: true,
      enabled: true,
      focusable: true,
      focused: focus.hasFocus,
      label: widget.title ?? 'Code',
      value: lines[line],
      hint: _leaving ? null : 'Escape, then Tab to leave',
      onTap: () {
        focus.requestFocus();
        if (focus.hasFocus) _input.open();
      },
      onCopy: () => unawaited(controller.copy()),
      onCut: () => unawaited(controller.cut()),
      onPaste: () => unawaited(controller.paste()),
      onFocus: focus.requestFocus,
      child: code,
    );
  }

  @override
  List<Widget> layers(BuildContext context) {
    final c = context.colors;
    later(_input.moved);
    final extent = controller.selection.extent;
    final brackets = focus.hasFocus ? _brackets : null;
    final problem = focus.hasFocus ? messageAt(extent.line) : null;
    return [
      if (focus.hasFocus)
        Positioned.fill(
          child: IgnorePointer(
            child: ListenableBuilder(
              listenable: Listenable.merge([vertical, horizontal]),
              builder: (context, _) {
                Widget? at(CodePosition place, double width, Widget child) {
                  final point = pointOf(place);
                  return point.dx < textLeft - Stroke.bold ||
                          point.dy < -style.height ||
                          point.dy > room.height
                      ? null
                      : Positioned(
                          left: point.dx,
                          top: point.dy,
                          width: width,
                          height: style.height,
                          child: child,
                        );
                }

                return Stack(
                  children: [
                    if (brackets case (final a, final b))
                      for (final place in [a, b])
                        ?at(
                          place,
                          style.cell,
                          DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border.all(color: c.textSecondary),
                            ),
                          ),
                        ),
                    ?at(
                      extent,
                      Stroke.bold,
                      ValueListenableBuilder(
                        valueListenable: _caret,
                        builder: (context, shown, _) => shown
                            ? ColoredBox(color: c.textPrimary)
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      if (problem != null)
        Positioned(
          left: 0,
          top: 0,
          width: Stroke.bold,
          height: Stroke.bold,
          child: Semantics(
            container: true,
            liveRegion: true,
            label: problem,
            child: const SizedBox.expand(),
          ),
        ),
      if (_list.isNotEmpty && focus.hasFocus)
        Positioned.fill(
          child: ListenableBuilder(
            listenable: Listenable.merge([vertical, horizontal]),
            builder: (context, _) => _suggestions(context),
          ),
        ),
    ];
  }

  // --- Suggestions.

  List<CodeSuggestion> _list = const [];
  int _chosen = 0, _asking = 0;
  CodePosition _word = const CodePosition(0, 0);

  void _closeList() {
    _asking++;
    if (_list.isEmpty) return;
    setState(() => _list = const []);
  }

  Future<void> _ask({required bool asked}) async {
    final suggest = widget.suggest;
    if (suggest == null) return;
    final place = controller.selection.extent;
    final before = lines[place.line].substring(0, place.column);
    if (!controller.selection.isEmpty ||
        !asked && (before.trimRight() != before || before.isEmpty) ||
        !asked && controller.inText(place, only: CodeToken.comment)) {
      return _closeList();
    }
    final word = controller.wordBefore;
    final ticket = ++_asking;
    final list = await suggest(
      CodeQuery(word: word, before: before, place: place, asked: asked),
    );
    if (!mounted || ticket != _asking || !focus.hasFocus) return;
    // Someone who has typed all of it wants to go on.
    final done = !asked && list.length == 1 && list.first.label == word;
    setState(() {
      _list = done ? const [] : list.take(_mostShown).toList();
      _chosen = 0;
      _word = CodePosition(place.line, place.column - word.length);
    });
  }

  static const _mostShown = 50;

  void _choose(int by) =>
      setState(() => _chosen = (_chosen + by) % _list.length);

  void _take(int index) {
    final suggestion = _list[index];
    final line = lines[_word.line];
    final indent = line.substring(0, line.length - line.trimLeft().length);
    final text = suggestion.insert ?? suggestion.label;
    String into(String text) => text.replaceAll('\n', '\n$indent');
    final place = CodeSelection(_word, controller.selection.extent);
    controller.compose(null);
    final caret = suggestion.caret;
    controller.edit(place, into(text));
    if (caret != null) {
      final behind = into(text.substring(caret)).characters.length;
      var at = controller.selection.extent;
      for (var i = 0; i < behind; i++) {
        at = controller.step(at, -1);
      }
      controller.selection = CodeSelection.at(at);
    }
    _closeList();
  }

  Widget _suggestions(BuildContext context) {
    final word = pointOf(_word);
    if (word.dy < 0 || word.dy > room.height) return const SizedBox.shrink();
    final at = suggestionsAt(word, style.height, room);
    final up = at.top < word.dy;
    return Stack(
      children: [
        Positioned(
          left: at.left,
          top: up ? null : at.top,
          bottom: up ? room.height - at.bottom : null,
          width: at.width,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: at.height),
            child: CodeSuggestions(
              all: _list,
              chosen: _chosen,
              onChoose: (index) => setState(() => _chosen = index),
              onTake: _take,
            ),
          ),
        ),
      ],
    );
  }

  // --- Around the code.

  @override
  void Function(String text, {required bool all}) get onReplace =>
      (text, {required all}) =>
          all ? controller.replaceAll(text) : controller.replaceFound(text);

  @override
  List<Widget> firstButtons(BuildContext context, ControlSize? size) => [
    Button.icon(
      Ico.undo,
      size: size,
      glyph: IconSize.sm,
      semanticLabel: 'Undo',
      intent: Run(controller.canUndo ? controller.undo : null),
    ),
    Button.icon(
      Ico.redo,
      size: size,
      glyph: IconSize.sm,
      semanticLabel: 'Redo',
      intent: Run(controller.canRedo ? controller.redo : null),
    ),
  ];

  @override
  List<Widget> selectionButtons(BuildContext context) => [
    if (!controller.selection.isEmpty) ...[
      Button.quiet(label: 'Cut', intent: Run(controller.cut)),
      Button.quiet(
        label: 'Copy',
        intent: Run(() async {
          await controller.copy();
          if (mounted) setState(() => selectionBar = false);
        }),
      ),
    ],
    Button.quiet(label: 'Paste', intent: Run(controller.paste)),
  ];

  @override
  Widget? footer(BuildContext context) => context.touch && focus.hasFocus
      ? Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const HLine(),
            CodeKeys(
              signs: widget.signs,
              onSign: controller.type,
              onIndent: controller.indent,
              onOutdent: controller.outdent,
              onMove: (by) => _go((at) => controller.step(at, by)),
            ),
          ],
        )
      : null;

  // --- Keys.

  /// Up and down keep to where they started from, also through short lines.
  double? _goal;
  CodePosition? _goalAt;

  void _go(CodePosition Function(CodePosition at) to, {bool extend = false}) {
    final CodeSelection(:base, :extent) = controller.selection;
    final next = to(extent);
    _leaving = handles = false;
    controller.selection = CodeSelection(extend ? base : next, next);
    reveal(next);
  }

  void _sideways(int by, {bool word = false, bool extend = false}) {
    final CodeSelection(:isEmpty, :start, :end) = controller.selection;
    if (!isEmpty && !extend && !word) return _go((_) => by < 0 ? start : end);
    _go(
      (at) => word ? controller.wordFrom(at, by) : controller.step(at, by),
      extend: extend,
    );
  }

  void _updown(int by, {bool extend = false}) => _go((at) {
    if (_goal == null || _goalAt != at) {
      final row = rows[rows.rowOf(at.line, at.column)];
      _goal = style.xOf(lines[at.line], row, at.column);
    }
    return _goalAt = updown(at, by, x: _goal);
  }, extend: extend);

  /// The first character of the line, and from there the line's start.
  CodePosition _home(CodePosition at) {
    final line = lines[at.line];
    final first = line.length - line.trimLeft().length;
    return CodePosition(at.line, at.column == first ? 0 : first);
  }

  CodePosition _end(CodePosition at) =>
      CodePosition(at.line, lines[at.line].length);

  void _delete(CodePosition Function(CodePosition at) to) {
    final selection = controller.selection;
    if (!selection.isEmpty) return controller.delete(selection);
    controller.delete(CodeSelection(selection.extent, to(selection.extent)));
  }

  @override
  Map<ShortcutActivator, VoidCallback> get everywhere => {
    ...super.everywhere,
    const SingleActivator(LogicalKeyboardKey.keyH, control: true):
        controller.openReplace,
    const SingleActivator(LogicalKeyboardKey.keyF, meta: true, alt: true):
        controller.openReplace,
  };

  /// The open list has these keys to itself.
  Map<LogicalKeyboardKey, VoidCallback> get _inList => {
    LogicalKeyboardKey.arrowUp: () => _choose(-1),
    LogicalKeyboardKey.arrowDown: () => _choose(1),
    LogicalKeyboardKey.enter: () => _take(_chosen),
    LogicalKeyboardKey.tab: () => _take(_chosen),
    LogicalKeyboardKey.escape: _closeList,
  };

  @override
  Map<ShortcutActivator, VoidCallback> get inCode {
    final keys = _keys;
    if (_list.isEmpty) return keys;
    final list = _inList;
    return {
      for (final MapEntry(:key, :value) in keys.entries)
        if (!list.containsKey(key.trigger)) key: value,
      for (final MapEntry(:key, :value) in list.entries)
        SingleActivator(key): value,
    };
  }

  Map<SingleActivator, VoidCallback> get _keys {
    final mac =
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.iOS;
    const start = CodePosition(0, 0);
    final end = CodePosition(lines.length - 1, lines.last.length);

    /// A key that moves the caret, and with Shift the selection's end.
    Map<SingleActivator, VoidCallback> move(
      LogicalKeyboardKey key,
      void Function({bool extend}) run, {
      bool control = false,
      bool alt = false,
      bool meta = false,
    }) => {
      for (final shift in [false, true])
        SingleActivator(
          key,
          shift: shift,
          control: control,
          alt: alt,
          meta: meta,
        ): () =>
            run(extend: shift),
    };
    void word(int by, bool extend) => _sideways(by, word: true, extend: extend);
    void toStart({bool extend = false}) => _go((_) => start, extend: extend);
    void toEnd({bool extend = false}) => _go((_) => end, extend: extend);
    void home({bool extend = false}) => _go(_home, extend: extend);
    void lineEnd({bool extend = false}) => _go(_end, extend: extend);
    const left = LogicalKeyboardKey.arrowLeft;
    const right = LogicalKeyboardKey.arrowRight;
    const up = LogicalKeyboardKey.arrowUp;
    const down = LogicalKeyboardKey.arrowDown;
    const backspace = LogicalKeyboardKey.backspace;
    const delete = LogicalKeyboardKey.delete;
    const enter = LogicalKeyboardKey.enter;
    const tab = LogicalKeyboardKey.tab;
    const escape = LogicalKeyboardKey.escape;
    return {
      ...move(left, ({extend = false}) => _sideways(-1, extend: extend)),
      ...move(right, ({extend = false}) => _sideways(1, extend: extend)),
      ...move(up, ({extend = false}) => _updown(-1, extend: extend)),
      ...move(down, ({extend = false}) => _updown(1, extend: extend)),
      ...move(
        LogicalKeyboardKey.pageUp,
        ({extend = false}) => _updown(-page.toInt(), extend: extend),
      ),
      ...move(
        LogicalKeyboardKey.pageDown,
        ({extend = false}) => _updown(page.toInt(), extend: extend),
      ),
      ...move(LogicalKeyboardKey.home, home),
      ...move(LogicalKeyboardKey.end, lineEnd),
      ...move(LogicalKeyboardKey.home, toStart, control: true),
      ...move(LogicalKeyboardKey.end, toEnd, control: true),
      ...move(
        left,
        ({extend = false}) => word(-1, extend),
        control: !mac,
        alt: mac,
      ),
      ...move(
        right,
        ({extend = false}) => word(1, extend),
        control: !mac,
        alt: mac,
      ),
      if (mac) ...{
        ...move(left, home, meta: true),
        ...move(right, lineEnd, meta: true),
        ...move(up, toStart, meta: true),
        ...move(down, toEnd, meta: true),
      },
      const SingleActivator(backspace): controller.backspace,
      const SingleActivator(backspace, shift: true): controller.backspace,
      const SingleActivator(delete): () =>
          _delete((at) => controller.step(at, 1)),
      SingleActivator(backspace, control: !mac, alt: mac): () =>
          _delete((at) => controller.wordFrom(at, -1)),
      SingleActivator(delete, control: !mac, alt: mac): () =>
          _delete((at) => controller.wordFrom(at, 1)),
      for (final key in [enter, LogicalKeyboardKey.numpadEnter])
        for (final shift in [false, true])
          SingleActivator(key, shift: shift): controller.newLine,
      if (!_leaving) ...{
        const SingleActivator(tab): controller.indent,
        const SingleActivator(tab, shift: true): controller.outdent,
        if (!barOpen)
          const SingleActivator(escape): () => setState(() => _leaving = true),
      },
      ...command(LogicalKeyboardKey.bracketRight, controller.indent),
      ...command(LogicalKeyboardKey.bracketLeft, controller.outdent),
      ...command(LogicalKeyboardKey.slash, controller.toggleComment),
      // Where the slash is above a number.
      ...command(
        LogicalKeyboardKey.slash,
        controller.toggleComment,
        shift: true,
      ),
      ...command(LogicalKeyboardKey.keyZ, controller.undo),
      ...command(LogicalKeyboardKey.keyZ, controller.redo, shift: true),
      const SingleActivator(LogicalKeyboardKey.keyY, control: true):
          controller.redo,
      ...command(LogicalKeyboardKey.keyA, controller.selectAll),
      ...command(LogicalKeyboardKey.keyC, () => unawaited(controller.copy())),
      ...command(LogicalKeyboardKey.keyX, () => unawaited(controller.cut())),
      // In a browser its own paste needs no permission.
      if (!kIsWeb)
        ...command(
          LogicalKeyboardKey.keyV,
          () => unawaited(controller.paste()),
        ),
      if (widget.suggest != null)
        const SingleActivator(LogicalKeyboardKey.space, control: true): () =>
            unawaited(_ask(asked: true)),
    };
  }

  @override
  Widget build(BuildContext context) {
    controller.typing = shownIn?.typing ?? const CodeTyping();
    return super.build(context);
  }
}
