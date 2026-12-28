// What the viewer and the editor share: rows with numbers and marks, colours,
// scrolling, selecting by mouse, touch and keyboard, and the search bar. The
// editor adds a caret and typing in the places marked for it.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../foundation/selection.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../layout/lines.dart';
import '../tokens.dart';
import 'code_find_bar.dart';
import 'code_language.dart';
import 'code_line.dart';
import 'code_mark.dart';
import 'code_rows.dart';
import 'code_scope.dart';
import 'code_tokens.dart';
import 'code_view_controller.dart';

/// What a viewer and an editor are given alike.
abstract class CodePane extends StatefulWidget {
  const CodePane({super.key});

  String? get title;
  String? get language;
  List<CodeMark> get marks;
  bool get wrap;
  bool get toolbar;
  CodeViewController? get controller;
  FocusNode? get focusNode;
}

enum _Bar { find, line }

abstract class CodePaneState<W extends CodePane> extends State<W>
    implements CodeViewHost {
  FocusNode? _ownFocus;
  FocusNode get focus =>
      widget.focusNode ??
      (_ownFocus ??= FocusNode(debugLabel: '${widget.runtimeType}'));

  final vertical = ScrollController(), horizontal = ScrollController();
  final body = GlobalKey();

  CodeViewController get controller;
  List<String> get lines => controller.lines;

  late bool _wrap = widget.wrap;
  _Bar? _bar;

  /// Opening the bar again starts it anew: with the selected word, and focused.
  int _opened = 0;

  // --- What an editor adds.

  /// Whether there is a caret, and touch gets a handle for it.
  bool get typing => false;

  /// The line whose number stands out, and what an input method is working on.
  int? get currentLine => null;
  CodeSelection? get composing => null;

  bool get showsRing => !pressed;

  /// Replaces the place the search stands at, or every one.
  void Function(String text, {required bool all})? get onReplace => null;

  void focusChanged(bool has) {}

  /// Above the code, below the handles.
  List<Widget> layers(BuildContext context) => const [];
  Widget wrapCode(BuildContext context, Widget code) => code;
  Widget? footer(BuildContext context) => null;

  /// The first and the last ones in the bar above the code.
  List<Widget> firstButtons(BuildContext context, ControlSize? size) =>
      const [];
  List<Widget> lastButtons(BuildContext context, ControlSize? size) => const [];

  /// What the bar at a selection by touch offers.
  List<Widget> selectionButtons(BuildContext context) => [
    Button.quiet(
      label: 'Copy',
      icon: Ico.copy,
      intent: Run(() async {
        await controller.copy();
        if (mounted) setState(() => handles = false);
      }),
    ),
  ];

  // --- Its life.

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
    controller
      ..attach(this)
      ..addListener(changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setLanguage();
  }

  /// Called with the controller from before the update.
  void controllerChanged(CodeViewController before) {
    if (!identical(before, controller)) {
      before
        ..removeListener(changed)
        ..detach(this);
      controller.addListener(changed);
      linesChanged();
    }
    controller.attach(this);
  }

  @override
  void didUpdateWidget(W oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.marks, widget.marks)) _shown = widget.marks;
    if (oldWidget.wrap != widget.wrap) _wrap = widget.wrap;
    _setLanguage();
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    _reading?.cancel();
    dragging?.cancel();
    controller
      ..removeListener(changed)
      ..detach(this);
    _ownFocus?.dispose();
    vertical.dispose();
    horizontal.dispose();
    super.dispose();
  }

  void changed() => setState(() {});

  /// On the web the code font can arrive after the first frame.
  void _fontsChanged() => setState(CodeLineStyle.reset);

  // --- Colours.

  CodeLanguage? shownIn;
  CodeColoring? _coloring;
  final Map<int, List<CodeRun>> _runs = {};
  static const _keepRuns = 400;

  /// Reads on, a slice at a time, up to [_readTo]: the last line on screen that
  /// was coloured by a guess.
  Timer? _reading;
  int _readTo = 0;

  void _setLanguage() {
    final language = CodeLanguages.find(
      context,
      widget.language ?? widget.title,
    );
    if (identical(language, shownIn)) return;
    shownIn = language;
    _runs.clear();
    _coloring = language?.color()?..setLines(lines);
  }

  List<CodeRun> runsOf(int line) {
    final coloring = _coloring;
    if (coloring == null) {
      return [(start: 0, end: lines[line].length, token: CodeToken.plain)];
    }
    if (_runs[line] case final runs?) return runs;
    if (_runs.length > _keepRuns) _runs.clear();
    if (coloring.readTo(line, Duration.zero)) {
      return _runs[line] = coloring.runs(line);
    }
    _readTo = math.max(_readTo, line);
    _reading ??= Timer(Duration.zero, _readOn);
    return _runs[line] = coloring.guess(line);
  }

  void _readOn() {
    _reading = null;
    final coloring = _coloring;
    if (coloring == null) return;
    final to = math.min(_readTo, lines.length - 1);
    if (!coloring.readTo(to, CodeSizes.slice)) {
      _reading = Timer(Duration.zero, _readOn);
      return;
    }
    _readTo = 0;
    setState(_runs.clear);
  }

  /// Costs next to nothing in a long text: what is known of the rest is kept.
  @override
  void linesReplaced(int start, int end, int count) {
    _coloring?.replaceLines(start, end, lines.sublist(start, start + count));
    _runs.removeWhere((line, _) => line >= start);
    final by = count - (end - start);
    if (by != 0 && _shown.isNotEmpty) {
      _shown = [
        for (final mark in _shown)
          if (mark.line > end)
            mark.moved(by)
          else if (mark.line <= start + count)
            mark,
      ];
      _readMarks();
    }
    _cut = _cut?.replaced(start, end, count, _messages(_marks));
  }

  /// The whole text is another one.
  @override
  void linesChanged() {
    _coloring?.setLines(lines);
    _runs.clear();
    _cut = null;
    _shown = widget.marks;
  }

  // --- Sizes.

  late CodeLineStyle style;
  CodeRows? _cut;
  CodeRows get rows => _cut!;
  double _gutter = 0, _width = 0;
  Size room = Size.zero;

  /// Room for the icons of errors and warnings.
  bool _icons = false;
  Map<int, CodeMark> _marks = const {};

  /// The marks as they were given, moved along with their lines.
  late List<CodeMark> _shown = widget.marks;

  double get textLeft => _gutter + Space.sm;
  static const topGap = Space.sm;

  /// The room the code has is another one: an on-screen keyboard came or went.
  void roomChanged() {}

  void _measure(Size size) {
    if (size != room) roomChanged();
    room = size;
    style = CodeLineStyle.of(context);
    _readMarks();
    final marks = _marks;
    _icons = marks.values.any((mark) => mark.kind != CodeMarkKind.changed);
    final digits = math.max(CodeSizes.gutterDigits, '${lines.length}'.length);
    _gutter =
        CodeSizes.markBar +
        Space.sm +
        (_icons ? IconSize.xs.px + Space.xxs : 0) +
        digits * style.cell +
        Space.sm;
    final fit = math.max(
      CodeSizes.columns,
      (room.width - textLeft - Space.lg) ~/ style.cell,
    );
    final columns = _wrap ? fit : null;
    final messages = _messages(marks);
    final old = _cut;
    if (old == null ||
        !identical(old.lines, lines) ||
        old.columns != columns ||
        old.messageColumns != fit && messages.isNotEmpty ||
        !_same(old.messages, messages)) {
      final rows = _cut = CodeRows(
        lines,
        columns: columns,
        messages: messages,
        messageColumns: fit,
      );
      if (old != null && old.columns != columns && vertical.hasClients) {
        // The line at the top stays there.
        final top = old.lineAt(_rowAt(0, old));
        later(() => vertical.jumpTo(clamped(vertical, _y(top, 0, rows))));
      }
    }
    _width = _wrap
        ? room.width
        : math.max(room.width, textLeft + rows.widest * style.cell + Space.lg);
  }

  void _readMarks() {
    final marks = <int, CodeMark>{};
    for (final mark in _shown) {
      final line = mark.line - 1;
      if (line < 0 || line >= lines.length) continue;
      final before = marks[line];
      if (before == null || mark.kind.index < before.kind.index) {
        marks[line] = mark;
      }
    }
    _marks = marks;
  }

  Map<int, String> _messages(Map<int, CodeMark> marks) {
    final messages = <int, String>{};
    for (final mark in _shown) {
      final message = mark.message;
      if (message == null || !marks.containsKey(mark.line - 1)) continue;
      messages.update(
        mark.line - 1,
        (before) => '$before · $message',
        ifAbsent: () => message.replaceAll('\n', ' '),
      );
    }
    return messages;
  }

  static bool _same(Map<int, String> a, Map<int, String> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  /// What the marks say about [line].
  String? messageAt(int line) => rows.messages[line];

  void later(VoidCallback run) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && vertical.hasClients) run();
      });

  static double clamped(ScrollController scroll, double to) =>
      to.clamp(0, scroll.position.maxScrollExtent);

  int _rowAt(double y, [CodeRows? of]) =>
      ((y + vertical.offset - topGap) / style.height).floor().clamp(
        0,
        (of ?? rows).length - 1,
      );

  double _y(int line, int column, [CodeRows? of]) =>
      (of ?? rows).rowOf(line, column) * style.height;

  double get across => horizontal.hasClients ? horizontal.offset : 0;

  /// Where [place] is in the body.
  Offset pointOf(CodePosition place) {
    final row = rows[rows.rowOf(place.line, place.column)];
    return Offset(
      textLeft + style.xOf(lines[place.line], row, place.column) - across,
      topGap + _y(place.line, place.column) - vertical.offset,
    );
  }

  /// The place next to [point] in the body.
  CodePosition placeAt(Offset point) {
    final row = rows[_rowAt(point.dy)];
    if (row.message) return CodePosition(row.line, lines[row.line].length);
    return CodePosition(
      row.line,
      style.columnAt(lines[row.line], row, point.dx + across - textLeft),
    );
  }

  @override
  void reveal(CodePosition place) => later(() {
    final height = style.height;
    final at = topGap + _y(place.line, place.column), top = vertical.offset;
    if (at < top || at + height > top + room.height) {
      final past = at < top ? at - top : at + height - top - room.height;
      vertical.jumpTo(
        clamped(
          vertical,
          past.abs() <= height * CodeSizes.stepRows
              ? top + past
              : at - (room.height - height) / 2,
        ),
      );
    }
    if (!horizontal.hasClients) return;
    final x = pointOf(place).dx;
    if (x < textLeft || x > room.width - Space.lg) {
      horizontal.jumpTo(
        clamped(horizontal, across + x - (textLeft + room.width) / 2),
      );
    }
  });

  // --- The bar.

  bool _replacing = false;
  bool get barOpen => _bar != null;

  @override
  void openBar({required bool line, bool replace = false}) => setState(() {
    _replacing = replace;
    _bar = line ? _Bar.line : _Bar.find;
    _opened++;
    handles = false;
  });

  void closeBar() {
    setState(() => _bar = null);
    controller.endFind();
    focus.requestFocus();
  }

  /// The search again, or the selected word if there is one.
  String get _searchFor {
    final CodeSelection(:start, :end, :isEmpty) = controller.selection;
    return isEmpty || start.line != end.line
        ? controller.query
        : controller.selectedText;
  }

  /// Goes to the next error or warning, or to the next change in code without.
  void _toMark(int by) {
    if (_marks.isEmpty) return;
    final lines = [
      for (final MapEntry(:key, :value) in _marks.entries)
        if (!_icons || value.kind != CodeMarkKind.changed) key,
    ]..sort();
    final at = controller.selection.extent.line;
    final line = by > 0
        ? lines.firstWhere((line) => line > at, orElse: () => lines.first)
        : lines.lastWhere((line) => line < at, orElse: () => lines.last);
    controller.goToLine(line + 1);
  }

  // --- Selecting with the mouse.

  /// What a drag started with: a place, a word or a line.
  CodeSelection? _from;
  int _clicks = 0;
  static const _double = 2, _triple = 3;
  Duration _clickedAt = Duration.zero;
  Offset _clicked = Offset.zero, _pointer = Offset.zero;
  Timer? dragging;

  /// Whether the selection was made by touch and has handles.
  bool handles = false;

  /// Whether the focus came by a press and needs no ring.
  bool pressed = false;

  void takeFocus() {
    pressed = true;
    focus.requestFocus();
  }

  void _down(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.mouse ||
        event.buttons != kPrimaryMouseButton) {
      return;
    }
    takeFocus();
    handles = false;
    final again =
        event.timeStamp - _clickedAt < kDoubleTapTimeout &&
        (event.localPosition - _clicked).distance < kDoubleTapTouchSlop;
    _clicks = again ? _clicks % _triple + 1 : 1;
    _clickedAt = event.timeStamp;
    _clicked = _pointer = event.localPosition;
    final place = placeAt(event.localPosition);
    final shift = HardwareKeyboard.instance.isShiftPressed;
    _from = shift && _clicks == 1
        ? CodeSelection.at(controller.selection.base)
        : _unit(place);
    extend(place);
  }

  CodeSelection _unit(CodePosition place) => switch (_clicks) {
    _double => wordAt(place),
    _triple => CodeSelection(
      CodePosition(place.line, 0),
      place.line + 1 < lines.length
          ? CodePosition(place.line + 1, 0)
          : CodePosition(place.line, lines[place.line].length),
    ),
    _ => CodeSelection.at(place),
  };

  static final _letter = RegExp(r'[\w$\u0080-\uffff]');
  static final _words = RegExp(
    r'[\w$\u0080-\uffff]+|\s+|[^\w\s$\u0080-\uffff]+',
  );

  CodeSelection wordAt(CodePosition place) {
    final line = lines[place.line];
    for (final match in _words.allMatches(line)) {
      // Between a word and a sign it is the word.
      if (match.end > place.column ||
          match.end == line.length ||
          match.end == place.column && _letter.hasMatch(match[0]!)) {
        return CodeSelection(
          CodePosition(place.line, match.start),
          CodePosition(place.line, match.end),
        );
      }
    }
    return CodeSelection.at(place);
  }

  /// Selects from where the drag started up to [place].
  void extend(CodePosition place) {
    final from = _from;
    if (from == null) return;
    final to = _unit(place);
    controller.selection = to.start < from.start
        ? CodeSelection(from.end, to.start)
        : CodeSelection(from.start, to.end < from.end ? from.end : to.end);
  }

  void _move(Offset point) {
    _pointer = point;
    extend(placeAt(point));
    dragging ??= Timer.periodic(CodeSizes.drag, (_) => _scrollOn());
  }

  /// Moves the text on while the pointer is past an edge.
  void _scrollOn() {
    double past(double at, double end) => at < 0
        ? at
        : at > end
        ? at - end
        : 0;
    final dy = past(_pointer.dy, room.height);
    final dx = past(_pointer.dx, room.width);
    if (dy != 0) {
      vertical.jumpTo(clamped(vertical, vertical.offset + dy));
    }
    if (dx != 0 && horizontal.hasClients) {
      horizontal.jumpTo(clamped(horizontal, across + dx));
    }
    if (dx != 0 || dy != 0) extend(placeAt(_pointer));
  }

  void _up() {
    _from = null;
    if (dragging == null) return;
    dragging!.cancel();
    // The bar with Copy comes back.
    setState(() => dragging = null);
  }

  // --- Selecting by touch.

  void tapped(CodePosition place) {
    takeFocus();
    handles = false;
    controller.selection = CodeSelection.at(place);
  }

  /// Whether the bar with what the selection can do stands at the handles.
  bool selectionBar = true;

  void _longPress(Offset point) {
    takeFocus();
    selectionBar = true;
    _clicks = _double;
    _from = wordAt(placeAt(point));
    handles = true;
    extend(_from!.start);
    unawaited(HapticFeedback.selectionClick());
  }

  /// Drags one end; the other one stays.
  void _handleDown({required bool start}) {
    final CodeSelection(start: from, :end) = controller.selection;
    _clicks = 1;
    _from = CodeSelection.at(start ? end : from);
  }

  Offset local(Offset global) =>
      (body.currentContext!.findRenderObject()! as RenderBox).globalToLocal(
        global,
      );

  // --- Keys.

  void scrollBy(double by) =>
      vertical.jumpTo(clamped(vertical, vertical.offset + by * style.height));

  void _scrollAcross(int cells) {
    if (!horizontal.hasClients) return;
    horizontal.jumpTo(clamped(horizontal, across + cells * style.cell));
  }

  double get page => (room.height / style.height).floorToDouble() - 1;

  void _keyExtend(CodePosition Function(CodePosition at) to) {
    final selection = controller.selection;
    final next = to(selection.extent);
    handles = false;
    controller.selection = CodeSelection(selection.base, next);
    reveal(next);
  }

  /// The place [by] rows from [at], next to [x] when that is given.
  CodePosition updown(CodePosition at, int by, {double? x}) {
    final all = rows;
    final row = all[all.rowOf(at.line, at.column)];
    final across = x ?? style.xOf(lines[at.line], row, at.column);
    var to = all.rowOf(at.line, at.column) + by;
    while (to > 0 && to < all.length && all[to].message) {
      to += by.sign;
    }
    if (to < 0) return const CodePosition(0, 0);
    if (to >= all.length) {
      return CodePosition(lines.length - 1, lines.last.length);
    }
    final next = all[to];
    return CodePosition(
      next.line,
      style.columnAt(lines[next.line], next, across),
    );
  }

  /// [key] with Ctrl, or with Cmd on a Mac.
  Map<SingleActivator, VoidCallback> command(
    LogicalKeyboardKey key,
    VoidCallback run, {
    bool shift = false,
  }) => {
    SingleActivator(key, control: true, shift: shift): run,
    SingleActivator(key, meta: true, shift: shift): run,
  };

  Map<ShortcutActivator, VoidCallback> get everywhere => {
    ...command(LogicalKeyboardKey.keyF, controller.openFind),
    const SingleActivator(LogicalKeyboardKey.keyG, control: true):
        controller.openGoToLine,
    const SingleActivator(LogicalKeyboardKey.keyG, meta: true):
        controller.findNext,
    const SingleActivator(LogicalKeyboardKey.keyG, meta: true, shift: true):
        controller.findPrevious,
    const SingleActivator(LogicalKeyboardKey.f3): controller.findNext,
    const SingleActivator(LogicalKeyboardKey.f3, shift: true):
        controller.findPrevious,
    const SingleActivator(LogicalKeyboardKey.f8): () => _toMark(1),
    const SingleActivator(LogicalKeyboardKey.f8, shift: true): () =>
        _toMark(-1),
    if (_bar != null)
      const SingleActivator(LogicalKeyboardKey.escape): closeBar,
  };

  Map<ShortcutActivator, VoidCallback> get inCode {
    SingleActivator plain(LogicalKeyboardKey key) => SingleActivator(key);
    SingleActivator shift(LogicalKeyboardKey key) =>
        SingleActivator(key, shift: true);
    void top() => scrollBy(-rows.length.toDouble());
    void bottom() => scrollBy(rows.length.toDouble());
    const start = CodePosition(0, 0);
    final end = CodePosition(lines.length - 1, lines.last.length);
    return {
      ...command(LogicalKeyboardKey.keyA, controller.selectAll),
      ...command(LogicalKeyboardKey.keyC, () => unawaited(controller.copy())),
      ...command(LogicalKeyboardKey.home, top),
      ...command(LogicalKeyboardKey.end, bottom),
      ...command(
        LogicalKeyboardKey.home,
        () => _keyExtend((_) => start),
        shift: true,
      ),
      ...command(
        LogicalKeyboardKey.end,
        () => _keyExtend((_) => end),
        shift: true,
      ),
      plain(LogicalKeyboardKey.arrowUp): () => scrollBy(-1),
      plain(LogicalKeyboardKey.arrowDown): () => scrollBy(1),
      plain(LogicalKeyboardKey.arrowLeft): () => _scrollAcross(-CodeRows.tab),
      plain(LogicalKeyboardKey.arrowRight): () => _scrollAcross(CodeRows.tab),
      plain(LogicalKeyboardKey.pageUp): () => scrollBy(-page),
      plain(LogicalKeyboardKey.pageDown): () => scrollBy(page),
      plain(LogicalKeyboardKey.home): top,
      plain(LogicalKeyboardKey.end): bottom,
      shift(LogicalKeyboardKey.arrowUp): () =>
          _keyExtend((at) => updown(at, -1)),
      shift(LogicalKeyboardKey.arrowDown): () =>
          _keyExtend((at) => updown(at, 1)),
      shift(LogicalKeyboardKey.arrowLeft): () =>
          _keyExtend((at) => controller.step(at, -1)),
      shift(LogicalKeyboardKey.arrowRight): () =>
          _keyExtend((at) => controller.step(at, 1)),
      shift(LogicalKeyboardKey.pageUp): () =>
          _keyExtend((at) => updown(at, -page.toInt())),
      shift(LogicalKeyboardKey.pageDown): () =>
          _keyExtend((at) => updown(at, page.toInt())),
      shift(LogicalKeyboardKey.home): () =>
          _keyExtend((at) => CodePosition(at.line, 0)),
      shift(LogicalKeyboardKey.end): () =>
          _keyExtend((at) => CodePosition(at.line, lines[at.line].length)),
    };
  }

  // --- Drawing.

  /// The rows on screen as they were drawn, each with what it was drawn from.
  /// A typed character draws one of them again, not all.
  final _drawn = <int, (Object, List<Object>, Widget)>{};
  static const _keepDrawn = 200;

  Widget _row(BuildContext context, int index) {
    final row = rows[index];
    final line = lines[row.line];
    final mark = _marks[row.line];
    final runs = row.message ? const <CodeRun>[] : runsOf(row.line);
    final found = row.message
        ? const <CodeSelection>[]
        : _foundIn(row.line).toList();
    Object? on(CodeSelection? place) =>
        place == null ||
            place.isEmpty ||
            row.message ||
            place.start.line > row.line ||
            place.end.line < row.line
        ? null
        : (
            place.start.line == row.line ? place.start.column : null,
            place.end.line == row.line ? place.end.column : null,
          );
    final from = (
      (row.line, row.start, row.end, row.message, row.first, row.last),
      row.message ? rows.messages[row.line] : line,
      (style, _gutter, _width, room.width, _wrap, _icons),
      (mark?.kind, row.line == currentLine),
      (on(controller.selection), on(composing)),
      controller.found.isEmpty || controller.current < 0
          ? null
          : controller.found[controller.current].start.line == row.line,
    );
    final pieces = <Object>[...runs, ...found];
    if (_drawn[index] case (final old, final parts, final drawn)
        when old == from && listEquals(parts, pieces)) {
      return drawn;
    }
    if (_drawn.length > _keepDrawn) _drawn.clear();
    final drawn = _draw(context, row, runs, found);
    _drawn[index] = (from, pieces, drawn);
    return drawn;
  }

  Widget _draw(
    BuildContext context,
    CodeRow row,
    List<CodeRun> runs,
    List<CodeSelection> found,
  ) {
    final line = lines[row.line];
    final mark = _marks[row.line];
    final gutter = CodeGutter(
      width: _gutter,
      style: style,
      number: row.first && !row.message ? row.line + 1 : null,
      mark: mark,
      icons: _icons,
      current: row.line == currentLine,
    );
    final Widget content;
    if (row.message) {
      final message = rows.messages[row.line]!.substring(row.start, row.end);
      content = _pinned(
        SizedBox(
          width: room.width,
          child: Row(
            children: [
              gutter,
              const Gap(Space.sm),
              Expanded(child: style.message(message)),
            ],
          ),
        ),
      );
    } else {
      final selection = controller.selection;
      content = Stack(
        children: [
          Positioned(
            left: textLeft,
            top: 0,
            bottom: 0,
            child: style.text(
              line,
              row,
              runs,
              mark: mark?.kind,
              selection: selection.isEmpty ? null : selection,
              found: found,
              composing: composing,
            ),
          ),
          _pinned(gutter),
        ],
      );
    }
    final tint = style.tint(mark?.kind);
    return tint == null ? content : ColoredBox(color: tint, child: content);
  }

  /// The places the search found in [line].
  Iterable<CodeSelection> _foundIn(int line) {
    final found = controller.found;
    var low = 0, high = found.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      found[middle].start.line < line ? low = middle + 1 : high = middle;
    }
    return found.skip(low).takeWhile((place) => place.start.line == line);
  }

  /// Stays in view while the code moves sideways.
  Widget _pinned(Widget child) => _wrap || _width <= room.width
      ? child
      : ListenableBuilder(
          listenable: horizontal,
          builder: (context, child) =>
              Transform.translate(offset: Offset(across, 0), child: child),
          child: child,
        );

  Widget _scrolled(BuildContext context) {
    final c = context.colors;
    Widget bar(ScrollController controller, Axis axis, Widget child) =>
        context.touch
        ? child
        : RawScrollbar(
            controller: controller,
            thumbColor: c.palette.thumb,
            thickness: Stroke.seam,
            radius: const Radius.circular(Radii.sm),
            crossAxisMargin: Space.hair,
            notificationPredicate: (note) => note.metrics.axis == axis,
            child: child,
          );
    final list = ListView.builder(
      controller: vertical,
      padding: const EdgeInsets.symmetric(vertical: topGap),
      itemExtent: style.height,
      itemCount: rows.length,
      addAutomaticKeepAlives: false,
      itemBuilder: _row,
    );
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: bar(
        vertical,
        Axis.vertical,
        bar(
          horizontal,
          Axis.horizontal,
          SingleChildScrollView(
            controller: horizontal,
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: _width, child: list),
          ),
        ),
      ),
    );
  }

  Widget _code(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _measure(constraints.biggest);
      return Stack(
        key: body,
        children: [
          Positioned.fill(
            child: Listener(
              onPointerDown: _down,
              onPointerMove: (event) {
                if (event.kind == PointerDeviceKind.mouse && _from != null) {
                  _move(event.localPosition);
                }
              },
              onPointerUp: (_) => _up(),
              onPointerCancel: (_) => _up(),
              child: GestureDetector(
                excludeFromSemantics: true,
                supportedDevices: const {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.stylus,
                },
                onTapUp: (details) => tapped(placeAt(details.localPosition)),
                onLongPressStart: (details) =>
                    _longPress(details.localPosition),
                onLongPressMoveUpdate: (details) =>
                    _move(details.localPosition),
                onLongPressEnd: (_) => _up(),
                child: MouseRegion(
                  cursor: SystemMouseCursors.text,
                  child: wrapCode(context, _scrolled(context)),
                ),
              ),
            ),
          ),
          ...layers(context),
          if (handles && (typing || !controller.selection.isEmpty))
            Positioned.fill(
              child: ListenableBuilder(
                listenable: Listenable.merge([vertical, horizontal]),
                builder: (context, _) => _touchSelection(context),
              ),
            ),
        ],
      );
    },
  );

  Widget _touchSelection(BuildContext context) {
    final CodeSelection(:start, :end) = controller.selection;
    final from = pointOf(start), to = pointOf(end);
    const reach = ControlSize.xl;
    Widget? handle(Offset at, TextSelectionHandleType type) {
      if (at.dy < 0 || at.dy > room.height || at.dx < textLeft) return null;
      final controls = noteSelectionControls;
      final anchor = controls.getHandleAnchor(type, style.height);
      return Positioned(
        left: at.dx - reach.height / 2,
        top:
            at.dy +
            (type == TextSelectionHandleType.collapsed ? style.height : 0),
        width: reach.height,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: type == TextSelectionHandleType.collapsed
              ? () => setState(() => selectionBar = !selectionBar)
              : null,
          onPanDown: (_) =>
              _handleDown(start: type == TextSelectionHandleType.left),
          onPanUpdate: (details) {
            // The finger is on the dot, below the line it means.
            final point =
                local(details.globalPosition) - Offset(0, style.height);
            if (type == TextSelectionHandleType.collapsed) {
              _from = CodeSelection.at(placeAt(point));
            }
            _move(point);
          },
          onPanEnd: (_) => _up(),
          onPanCancel: _up,
          child: Padding(
            padding: EdgeInsets.only(left: reach.height / 2 - anchor.dx),
            child: Align(
              alignment: Alignment.topLeft,
              child: controls.buildHandle(context, type, style.height),
            ),
          ),
        ),
      );
    }

    final above = from.dy - reach.height - Space.sm;
    final below = to.dy + style.height + Space.xl;
    final top = above >= 0
        ? above
        : below + reach.height <= room.height
        ? below
        : (room.height - reach.height) / 2;
    final c = context.colors;
    return Stack(
      children: [
        if (controller.selection.isEmpty)
          ?handle(from, TextSelectionHandleType.collapsed)
        else ...[
          ?handle(from, TextSelectionHandleType.left),
          ?handle(to, TextSelectionHandleType.right),
        ],
        if (dragging == null && selectionBar)
          Positioned(
            left: 0,
            right: 0,
            top: top,
            child: Center(
              child: DecoratedBox(
                decoration: BlockDecoration(
                  color: c.bgElevated,
                  borderRadius: context.shape.ctl,
                  border: Border.all(color: c.border),
                  boxShadow: c.shadow,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ...selectionButtons(context),
                    Button.quiet(
                      label: 'Select all',
                      intent: Run(controller.selectAll),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _toolbar(BuildContext context) {
    final c = context.colors;
    final problems = _shown
        .where(
          (mark) =>
              mark.kind != CodeMarkKind.changed && mark.line <= lines.length,
        )
        .length;
    final size = context.touch ? null : ControlSize.sm;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.md,
        Space.xs,
        Space.xs,
        Space.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              widget.title ?? shownIn?.name ?? 'Code',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(context.type.ui, c.textSecondary),
            ),
          ),
          if (problems > 0)
            Button.quiet(
              label: '$problems',
              icon: Ico.circleAlert,
              size: size,
              semanticLabel: 'Next problem, $problems in all',
              tooltip: 'Next problem',
              intent: Run(() => _toMark(1)),
            ),
          ...firstButtons(context, size),
          Button.icon(
            Ico.search,
            size: size,
            glyph: IconSize.sm,
            semanticLabel: 'Find',
            selected: _bar == _Bar.find,
            intent: Run(_bar == _Bar.find ? closeBar : controller.openFind),
          ),
          Button.icon(
            Ico.numbers,
            size: size,
            glyph: IconSize.sm,
            semanticLabel: 'Go to line',
            selected: _bar == _Bar.line,
            intent: Run(_bar == _Bar.line ? closeBar : controller.openGoToLine),
          ),
          Button.icon(
            Ico.text,
            size: size,
            glyph: IconSize.sm,
            semanticLabel: 'Wrap lines',
            selected: _wrap,
            intent: Run(() => setState(() => _wrap = !_wrap)),
          ),
          ...lastButtons(context, size),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bar = _bar;
    final name = widget.title ?? shownIn?.name;
    final corners = context.shape.field;
    final below = footer(context);
    // The ring goes around the code only. A bar above or below it has the
    // corners on that side.
    final ring = corners.copyWith(
      topLeft: widget.toolbar || bar != null ? Radius.zero : null,
      topRight: widget.toolbar || bar != null ? Radius.zero : null,
      bottomLeft: below != null ? Radius.zero : null,
      bottomRight: below != null ? Radius.zero : null,
    );
    return CallbackShortcuts(
      bindings: everywhere,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: name == null ? 'Code' : 'Code, $name',
        child: BlockClip(
          borderRadius: corners,
          child: ColoredBox(
            color: c.bgSecondary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.toolbar) ...[_toolbar(context), const HLine()],
                if (bar != null) ...[
                  CodeFindBar(
                    key: ValueKey(_opened),
                    controller: controller,
                    line: bar == _Bar.line,
                    initial: bar == _Bar.find ? _searchFor : '',
                    onReplace: onReplace,
                    replacing: _replacing,
                    onClose: closeBar,
                  ),
                  const HLine(),
                ],
                Expanded(
                  child: CallbackShortcuts(
                    bindings: inCode,
                    child: Focus(
                      focusNode: focus,
                      // The text field of an editor says it has the focus. With a
                      // second node that says so, browsers give the focus to
                      // that one and typing goes nowhere.
                      includeSemantics: !typing,
                      // What an input method works on is not ours to change.
                      onKeyEvent: (_, _) => composing == null
                          ? KeyEventResult.ignored
                          : KeyEventResult.skipRemainingHandlers,
                      onFocusChange: (has) {
                        setState(() {
                          if (!has) pressed = false;
                        });
                        focusChanged(has);
                      },
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BlockDecoration(
                          borderRadius: ring,
                          border: focus.hasPrimaryFocus && showsRing
                              ? Border.all(color: c.focus, width: Stroke.bold)
                              : null,
                        ),
                        // A press here takes the focus. Outside this region a
                        // field that has it would drop it after that, and the
                        // code would not get it.
                        child: TextFieldTapRegion(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: _code(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                ?below,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
