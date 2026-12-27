// CodeView: a file to read. Only the rows on screen exist, and only their
// lines are coloured.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../buttons/settings_buttons.dart';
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

/// Shows [code] with line numbers, to read, search and copy from. It fills the
/// height it gets.
///
/// ```dart
/// CodeView(
///   source,
///   title: 'lib/main.dart',
///   marks: const [CodeMark.error(12, "Expected to find ';'.")],
/// )
/// ```
///
/// The colours come from the [CodeLanguages] above it. Copied code has no line
/// numbers. Ctrl+F searches, Ctrl+G goes to a line, F8 to the next mark; Tab
/// goes on to the next control.
class CodeView extends StatefulWidget {
  const CodeView(
    this.code, {
    super.key,
    this.title,
    this.language,
    this.marks = const [],
    this.wrap = false,
    this.toolbar = true,
    this.controller,
    this.focusNode,
  });

  final String code;

  /// The file's name, above the code. Its ending picks the language too.
  final String? title;

  /// The language, as a fence or a file ending names it, when the [title] does
  /// not tell.
  final String? language;

  /// Marked lines, each with its message below it.
  final List<CodeMark> marks;

  /// Whether long lines start out wrapped. The person can switch it.
  final bool wrap;

  /// The bar above the code with the [title] and the buttons. An app that
  /// leaves it out gives these through the [controller].
  final bool toolbar;

  final CodeViewController? controller;
  final FocusNode? focusNode;

  @override
  State<CodeView> createState() => _CodeViewState();
}

enum _Bar { find, line }

class _CodeViewState extends State<CodeView> implements CodeViewHost {
  CodeViewController? _ownController;
  CodeViewController get _controller =>
      widget.controller ?? (_ownController ??= CodeViewController());
  FocusNode? _ownFocus;
  FocusNode get _focus =>
      widget.focusNode ?? (_ownFocus ??= FocusNode(debugLabel: 'CodeView'));

  final _vertical = ScrollController(), _horizontal = ScrollController();
  final _body = GlobalKey();

  List<String> _lines = const [''];
  late bool _wrap = widget.wrap;
  _Bar? _bar;

  /// Opening the bar again starts it anew: with the selected word, and focused.
  int _opened = 0;

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
    _lines = _split(widget.code);
    _controller
      ..attach(this, _lines)
      ..addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setLanguage();
  }

  @override
  void didUpdateWidget(CodeView old) {
    super.didUpdateWidget(old);
    final before = old.controller ?? _ownController;
    if (!identical(before, _controller)) {
      before
        ?..removeListener(_changed)
        ..detach(this);
      _controller.addListener(_changed);
    }
    if (old.code != widget.code) {
      _lines = _split(widget.code);
      _coloring?.setLines(_lines);
      _runs.clear();
    }
    _controller.attach(this, _lines);
    if (old.wrap != widget.wrap) _wrap = widget.wrap;
    _setLanguage();
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    _reading?.cancel();
    _dragging?.cancel();
    _controller
      ..removeListener(_changed)
      ..detach(this);
    _ownController?.dispose();
    _ownFocus?.dispose();
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  /// On the web the code font can arrive after the first frame.
  void _fontsChanged() => setState(CodeLineStyle.reset);

  static List<String> _split(String code) => [
    for (final line in code.split('\n'))
      line.endsWith('\r') ? line.substring(0, line.length - 1) : line,
  ];

  // --- Colours.

  CodeLanguage? _language;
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
    if (identical(language, _language)) return;
    _language = language;
    _runs.clear();
    _coloring = language?.color()?..setLines(_lines);
  }

  List<CodeRun> _runsOf(int line) {
    final coloring = _coloring;
    if (coloring == null) {
      return [(start: 0, end: _lines[line].length, token: CodeToken.plain)];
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
    final to = math.min(_readTo, _lines.length - 1);
    if (!coloring.readTo(to, CodeSizes.slice)) {
      _reading = Timer(Duration.zero, _readOn);
      return;
    }
    _readTo = 0;
    setState(_runs.clear);
  }

  // --- Sizes.

  late CodeLineStyle _style;
  CodeRows? _rows;
  double _gutter = 0, _width = 0;
  Size _size = Size.zero;

  /// Room for the icons of errors and warnings.
  bool _icons = false;
  Map<int, CodeMark> _marks = const {};

  double get _textLeft => _gutter + Space.sm;
  static const _top = Space.sm;

  void _measure(Size size) {
    _size = size;
    _style = CodeLineStyle.of(context);
    final marks = <int, CodeMark>{};
    for (final mark in widget.marks) {
      final line = mark.line - 1;
      if (line < 0 || line >= _lines.length) continue;
      final before = marks[line];
      if (before == null || mark.kind.index < before.kind.index) {
        marks[line] = mark;
      }
    }
    _marks = marks;
    _icons = marks.values.any((mark) => mark.kind != CodeMarkKind.changed);
    final digits = math.max(CodeSizes.gutterDigits, '${_lines.length}'.length);
    _gutter =
        CodeSizes.markBar +
        Space.sm +
        (_icons ? IconSize.xs.px + Space.xxs : 0) +
        digits * _style.cell +
        Space.sm;
    final fit = math.max(
      CodeSizes.columns,
      (size.width - _textLeft - Space.lg) ~/ _style.cell,
    );
    final columns = _wrap ? fit : null;
    final messages = _messages(marks);
    final old = _rows;
    if (old == null ||
        !identical(old.lines, _lines) ||
        old.columns != columns ||
        old.messageColumns != fit && messages.isNotEmpty ||
        !_same(old.messages, messages)) {
      final rows = _rows = CodeRows(
        _lines,
        columns: columns,
        messages: messages,
        messageColumns: fit,
      );
      if (old != null && old.columns != columns && _vertical.hasClients) {
        // The line at the top stays there.
        final top = old.lineAt(_rowAt(0, old));
        _later(() => _vertical.jumpTo(_clamped(_vertical, _y(top, 0, rows))));
      }
    }
    _width = _wrap
        ? size.width
        : math.max(
            size.width,
            _textLeft + _rows!.widest * _style.cell + Space.lg,
          );
  }

  Map<int, String> _messages(Map<int, CodeMark> marks) {
    final messages = <int, String>{};
    for (final mark in widget.marks) {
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

  void _later(VoidCallback run) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _vertical.hasClients) run();
      });

  static double _clamped(ScrollController scroll, double to) =>
      to.clamp(0, scroll.position.maxScrollExtent);

  int _rowAt(double y, [CodeRows? rows]) =>
      ((y + _vertical.offset - _top) / _style.height).floor().clamp(
        0,
        (rows ?? _rows!).length - 1,
      );

  double _y(int line, int column, [CodeRows? rows]) =>
      (rows ?? _rows!).rowOf(line, column) * _style.height;

  double get _across => _horizontal.hasClients ? _horizontal.offset : 0;

  /// Where [place] is in the body.
  Offset _pointOf(CodePosition place) {
    final row = _rows![_rows!.rowOf(place.line, place.column)];
    return Offset(
      _textLeft + _style.xOf(_lines[place.line], row, place.column) - _across,
      _top + _y(place.line, place.column) - _vertical.offset,
    );
  }

  /// The place next to [point] in the body.
  CodePosition _placeAt(Offset point) {
    final row = _rows![_rowAt(point.dy)];
    if (row.message) return CodePosition(row.line, _lines[row.line].length);
    return CodePosition(
      row.line,
      _style.columnAt(_lines[row.line], row, point.dx + _across - _textLeft),
    );
  }

  @override
  void reveal(CodePosition place) => _later(() {
    final height = _style.height;
    final at = _top + _y(place.line, place.column), top = _vertical.offset;
    if (at < top || at + height > top + _size.height) {
      _vertical.jumpTo(_clamped(_vertical, at - (_size.height - height) / 2));
    }
    if (!_horizontal.hasClients) return;
    final x = _pointOf(place).dx;
    if (x < _textLeft || x > _size.width - Space.lg) {
      _horizontal.jumpTo(
        _clamped(_horizontal, _across + x - (_textLeft + _size.width) / 2),
      );
    }
  });

  // --- The bar.

  @override
  void openBar({required bool line}) => setState(() {
    _bar = line ? _Bar.line : _Bar.find;
    _opened++;
    _handles = false;
  });

  void _closeBar() {
    setState(() => _bar = null);
    _controller.endFind();
    _focus.requestFocus();
  }

  /// The search again, or the selected word if there is one.
  String get _searchFor {
    final CodeSelection(:start, :end, :isEmpty) = _controller.selection;
    return isEmpty || start.line != end.line
        ? _controller.query
        : _controller.selectedText;
  }

  /// Goes to the next error or warning, or to the next change in code without.
  void _toMark(int by) {
    if (_marks.isEmpty) return;
    final lines = [
      for (final MapEntry(:key, :value) in _marks.entries)
        if (!_icons || value.kind != CodeMarkKind.changed) key,
    ]..sort();
    final at = _controller.selection.extent.line;
    final line = by > 0
        ? lines.firstWhere((line) => line > at, orElse: () => lines.first)
        : lines.lastWhere((line) => line < at, orElse: () => lines.last);
    _controller.goToLine(line + 1);
  }

  // --- Selecting with the mouse.

  /// What a drag started with: a place, a word or a line.
  CodeSelection? _from;
  int _clicks = 0;
  static const _double = 2, _triple = 3;
  Duration _clickedAt = Duration.zero;
  Offset _clicked = Offset.zero, _pointer = Offset.zero;
  Timer? _dragging;

  /// Whether the selection was made by touch and has handles.
  bool _handles = false;

  /// Whether the focus came by a press and needs no ring.
  bool _pressed = false;

  void _takeFocus() {
    _pressed = true;
    _focus.requestFocus();
  }

  void _down(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.mouse ||
        event.buttons != kPrimaryMouseButton) {
      return;
    }
    _takeFocus();
    _handles = false;
    final again =
        event.timeStamp - _clickedAt < kDoubleTapTimeout &&
        (event.localPosition - _clicked).distance < kDoubleTapTouchSlop;
    _clicks = again ? _clicks % _triple + 1 : 1;
    _clickedAt = event.timeStamp;
    _clicked = _pointer = event.localPosition;
    final place = _placeAt(event.localPosition);
    final shift = HardwareKeyboard.instance.isShiftPressed;
    _from = shift && _clicks == 1
        ? CodeSelection.at(_controller.selection.base)
        : _unit(place);
    _extend(place);
  }

  CodeSelection _unit(CodePosition place) => switch (_clicks) {
    _double => _word(place),
    _triple => CodeSelection(
      CodePosition(place.line, 0),
      place.line + 1 < _lines.length
          ? CodePosition(place.line + 1, 0)
          : CodePosition(place.line, _lines[place.line].length),
    ),
    _ => CodeSelection.at(place),
  };

  static final _letter = RegExp(r'[\w$\u0080-\uffff]');
  static final _words = RegExp(
    r'[\w$\u0080-\uffff]+|\s+|[^\w\s$\u0080-\uffff]+',
  );

  CodeSelection _word(CodePosition place) {
    final line = _lines[place.line];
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
  void _extend(CodePosition place) {
    final from = _from;
    if (from == null) return;
    final to = _unit(place);
    _controller.selection = to.start < from.start
        ? CodeSelection(from.end, to.start)
        : CodeSelection(from.start, to.end < from.end ? from.end : to.end);
  }

  void _move(Offset point) {
    _pointer = point;
    _extend(_placeAt(point));
    _dragging ??= Timer.periodic(CodeSizes.drag, (_) => _scrollOn());
  }

  /// Moves the text on while the pointer is past an edge.
  void _scrollOn() {
    double past(double at, double end) => at < 0
        ? at
        : at > end
        ? at - end
        : 0;
    final dy = past(_pointer.dy, _size.height);
    final dx = past(_pointer.dx, _size.width);
    if (dy != 0) {
      _vertical.jumpTo(_clamped(_vertical, _vertical.offset + dy));
    }
    if (dx != 0 && _horizontal.hasClients) {
      _horizontal.jumpTo(_clamped(_horizontal, _across + dx));
    }
    if (dx != 0 || dy != 0) _extend(_placeAt(_pointer));
  }

  void _up() {
    _from = null;
    if (_dragging == null) return;
    _dragging!.cancel();
    // The bar with Copy comes back.
    setState(() => _dragging = null);
  }

  // --- Selecting by touch.

  void _longPress(Offset point) {
    _takeFocus();
    _clicks = _double;
    _from = _word(_placeAt(point));
    _handles = true;
    _extend(_from!.start);
    unawaited(HapticFeedback.selectionClick());
  }

  /// Drags one end; the other one stays.
  void _handleDown({required bool start}) {
    final CodeSelection(start: from, :end) = _controller.selection;
    _clicks = 1;
    _from = CodeSelection.at(start ? end : from);
  }

  Offset _local(Offset global) =>
      (_body.currentContext!.findRenderObject()! as RenderBox).globalToLocal(
        global,
      );

  // --- Keys.

  void _scrollBy(double rows) => _vertical.jumpTo(
    _clamped(_vertical, _vertical.offset + rows * _style.height),
  );

  void _scrollAcross(int cells) {
    if (!_horizontal.hasClients) return;
    _horizontal.jumpTo(_clamped(_horizontal, _across + cells * _style.cell));
  }

  double get _page => (_size.height / _style.height).floorToDouble() - 1;

  void _keyExtend(CodePosition Function(CodePosition at) to) {
    final selection = _controller.selection;
    final next = to(selection.extent);
    _handles = false;
    _controller.selection = CodeSelection(selection.base, next);
    reveal(next);
  }

  CodePosition _sideways(CodePosition at, int by) {
    final line = _lines[at.line];
    if (by > 0) {
      if (at.column < line.length) {
        final next = line.substring(at.column).characters.first.length;
        return CodePosition(at.line, at.column + next);
      }
      return at.line + 1 < _lines.length ? CodePosition(at.line + 1, 0) : at;
    }
    if (at.column > 0) {
      final before = line.substring(0, at.column).characters.last.length;
      return CodePosition(at.line, at.column - before);
    }
    return at.line > 0
        ? CodePosition(at.line - 1, _lines[at.line - 1].length)
        : at;
  }

  CodePosition _updown(CodePosition at, int rows) {
    final all = _rows!;
    final row = all[all.rowOf(at.line, at.column)];
    final x = _style.xOf(_lines[at.line], row, at.column);
    var to = all.rowOf(at.line, at.column) + rows;
    while (to > 0 && to < all.length && all[to].message) {
      to += rows.sign;
    }
    if (to < 0) return const CodePosition(0, 0);
    if (to >= all.length) {
      return CodePosition(_lines.length - 1, _lines.last.length);
    }
    final next = all[to];
    return CodePosition(next.line, _style.columnAt(_lines[next.line], next, x));
  }

  static Map<ShortcutActivator, VoidCallback> _command(
    LogicalKeyboardKey key,
    VoidCallback run, {
    bool shift = false,
  }) => {
    SingleActivator(key, control: true, shift: shift): run,
    SingleActivator(key, meta: true, shift: shift): run,
  };

  Map<ShortcutActivator, VoidCallback> get _everywhere => {
    ..._command(LogicalKeyboardKey.keyF, _controller.openFind),
    const SingleActivator(LogicalKeyboardKey.keyG, control: true):
        _controller.openGoToLine,
    const SingleActivator(LogicalKeyboardKey.keyG, meta: true):
        _controller.findNext,
    const SingleActivator(LogicalKeyboardKey.keyG, meta: true, shift: true):
        _controller.findPrevious,
    const SingleActivator(LogicalKeyboardKey.f3): _controller.findNext,
    const SingleActivator(LogicalKeyboardKey.f3, shift: true):
        _controller.findPrevious,
    const SingleActivator(LogicalKeyboardKey.f8): () => _toMark(1),
    const SingleActivator(LogicalKeyboardKey.f8, shift: true): () =>
        _toMark(-1),
    if (_bar != null)
      const SingleActivator(LogicalKeyboardKey.escape): _closeBar,
  };

  Map<ShortcutActivator, VoidCallback> get _inCode {
    SingleActivator plain(LogicalKeyboardKey key) => SingleActivator(key);
    SingleActivator shift(LogicalKeyboardKey key) =>
        SingleActivator(key, shift: true);
    void top() => _scrollBy(-_rows!.length.toDouble());
    void bottom() => _scrollBy(_rows!.length.toDouble());
    const start = CodePosition(0, 0);
    final end = CodePosition(_lines.length - 1, _lines.last.length);
    return {
      ..._command(LogicalKeyboardKey.keyA, _controller.selectAll),
      ..._command(LogicalKeyboardKey.keyC, () => unawaited(_controller.copy())),
      ..._command(LogicalKeyboardKey.home, top),
      ..._command(LogicalKeyboardKey.end, bottom),
      ..._command(
        LogicalKeyboardKey.home,
        () => _keyExtend((_) => start),
        shift: true,
      ),
      ..._command(
        LogicalKeyboardKey.end,
        () => _keyExtend((_) => end),
        shift: true,
      ),
      plain(LogicalKeyboardKey.arrowUp): () => _scrollBy(-1),
      plain(LogicalKeyboardKey.arrowDown): () => _scrollBy(1),
      plain(LogicalKeyboardKey.arrowLeft): () => _scrollAcross(-CodeRows.tab),
      plain(LogicalKeyboardKey.arrowRight): () => _scrollAcross(CodeRows.tab),
      plain(LogicalKeyboardKey.pageUp): () => _scrollBy(-_page),
      plain(LogicalKeyboardKey.pageDown): () => _scrollBy(_page),
      plain(LogicalKeyboardKey.home): top,
      plain(LogicalKeyboardKey.end): bottom,
      shift(LogicalKeyboardKey.arrowUp): () =>
          _keyExtend((at) => _updown(at, -1)),
      shift(LogicalKeyboardKey.arrowDown): () =>
          _keyExtend((at) => _updown(at, 1)),
      shift(LogicalKeyboardKey.arrowLeft): () =>
          _keyExtend((at) => _sideways(at, -1)),
      shift(LogicalKeyboardKey.arrowRight): () =>
          _keyExtend((at) => _sideways(at, 1)),
      shift(LogicalKeyboardKey.pageUp): () =>
          _keyExtend((at) => _updown(at, -_page.toInt())),
      shift(LogicalKeyboardKey.pageDown): () =>
          _keyExtend((at) => _updown(at, _page.toInt())),
      shift(LogicalKeyboardKey.home): () =>
          _keyExtend((at) => CodePosition(at.line, 0)),
      shift(LogicalKeyboardKey.end): () =>
          _keyExtend((at) => CodePosition(at.line, _lines[at.line].length)),
    };
  }

  // --- Drawing.

  Widget _row(BuildContext context, int index) {
    final row = _rows![index];
    final line = _lines[row.line];
    final mark = _marks[row.line];
    final gutter = CodeGutter(
      width: _gutter,
      style: _style,
      number: row.first && !row.message ? row.line + 1 : null,
      mark: mark,
      icons: _icons,
    );
    final Widget content;
    if (row.message) {
      final message = _rows!.messages[row.line]!.substring(row.start, row.end);
      content = _pinned(
        SizedBox(
          width: _size.width,
          child: Row(
            children: [
              gutter,
              const Gap(Space.sm),
              Expanded(child: _style.message(message)),
            ],
          ),
        ),
      );
    } else {
      final selection = _controller.selection;
      content = Stack(
        children: [
          Positioned(
            left: _textLeft,
            top: 0,
            bottom: 0,
            child: _style.text(
              line,
              row,
              _runsOf(row.line),
              mark: mark?.kind,
              selection: selection.isEmpty ? null : selection,
              found: _foundIn(row.line),
            ),
          ),
          _pinned(gutter),
        ],
      );
    }
    final tint = _style.tint(mark?.kind);
    return tint == null ? content : ColoredBox(color: tint, child: content);
  }

  /// The places the search found in [line].
  Iterable<CodeSelection> _foundIn(int line) {
    final found = _controller.found;
    var low = 0, high = found.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      found[middle].start.line < line ? low = middle + 1 : high = middle;
    }
    return found.skip(low).takeWhile((place) => place.start.line == line);
  }

  /// Stays in view while the code moves sideways.
  Widget _pinned(Widget child) => _wrap || _width <= _size.width
      ? child
      : ListenableBuilder(
          listenable: _horizontal,
          builder: (context, child) =>
              Transform.translate(offset: Offset(_across, 0), child: child),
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
      controller: _vertical,
      padding: const EdgeInsets.symmetric(vertical: _top),
      itemExtent: _style.height,
      itemCount: _rows!.length,
      addAutomaticKeepAlives: false,
      itemBuilder: _row,
    );
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: bar(
        _vertical,
        Axis.vertical,
        bar(
          _horizontal,
          Axis.horizontal,
          SingleChildScrollView(
            controller: _horizontal,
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
        key: _body,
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
                onTapUp: (details) {
                  _takeFocus();
                  _handles = false;
                  _controller.selection = CodeSelection.at(
                    _placeAt(details.localPosition),
                  );
                },
                onLongPressStart: (details) =>
                    _longPress(details.localPosition),
                onLongPressMoveUpdate: (details) =>
                    _move(details.localPosition),
                onLongPressEnd: (_) => _up(),
                child: MouseRegion(
                  cursor: SystemMouseCursors.text,
                  child: _scrolled(context),
                ),
              ),
            ),
          ),
          if (_handles && !_controller.selection.isEmpty)
            Positioned.fill(
              child: ListenableBuilder(
                listenable: Listenable.merge([_vertical, _horizontal]),
                builder: (context, _) => _touchSelection(context),
              ),
            ),
        ],
      );
    },
  );

  Widget _touchSelection(BuildContext context) {
    final CodeSelection(:start, :end) = _controller.selection;
    final from = _pointOf(start), to = _pointOf(end);
    const reach = ControlSize.xl;
    Widget? handle(Offset at, TextSelectionHandleType type) {
      if (at.dy < 0 || at.dy > _size.height || at.dx < _textLeft) return null;
      final controls = noteSelectionControls;
      final anchor = controls.getHandleAnchor(type, _style.height);
      return Positioned(
        left: at.dx - reach.height / 2,
        top: at.dy,
        width: reach.height,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onPanDown: (_) =>
              _handleDown(start: type == TextSelectionHandleType.left),
          onPanUpdate: (details) => _move(
            // The finger is on the dot, below the line it means.
            _local(details.globalPosition) - Offset(0, _style.height),
          ),
          onPanEnd: (_) => _up(),
          onPanCancel: _up,
          child: Padding(
            padding: EdgeInsets.only(left: reach.height / 2 - anchor.dx),
            child: Align(
              alignment: Alignment.topLeft,
              child: controls.buildHandle(context, type, _style.height),
            ),
          ),
        ),
      );
    }

    final above = from.dy - reach.height - Space.sm;
    final below = to.dy + _style.height + Space.xl;
    final top = above >= 0
        ? above
        : below + reach.height <= _size.height
        ? below
        : (_size.height - reach.height) / 2;
    final c = context.colors;
    return Stack(
      children: [
        ?handle(from, TextSelectionHandleType.left),
        ?handle(to, TextSelectionHandleType.right),
        if (_dragging == null)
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
                    Button.quiet(
                      label: 'Copy',
                      icon: Ico.copy,
                      intent: Run(() async {
                        await _controller.copy();
                        if (mounted) setState(() => _handles = false);
                      }),
                    ),
                    Button.quiet(
                      label: 'Select all',
                      intent: Run(_controller.selectAll),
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
    final problems = widget.marks
        .where(
          (mark) =>
              mark.kind != CodeMarkKind.changed && mark.line <= _lines.length,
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
              widget.title ?? _language?.name ?? 'Code',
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
          Button.icon(
            Ico.search,
            size: size,
            glyph: IconSize.sm,
            semanticLabel: 'Find',
            selected: _bar == _Bar.find,
            intent: Run(_bar == _Bar.find ? _closeBar : _controller.openFind),
          ),
          Button.icon(
            Ico.numbers,
            size: size,
            glyph: IconSize.sm,
            semanticLabel: 'Go to line',
            selected: _bar == _Bar.line,
            intent: Run(
              _bar == _Bar.line ? _closeBar : _controller.openGoToLine,
            ),
          ),
          Button.icon(
            Ico.text,
            size: size,
            glyph: IconSize.sm,
            semanticLabel: 'Wrap lines',
            selected: _wrap,
            intent: Run(() => setState(() => _wrap = !_wrap)),
          ),
          CopyButton(widget.code, size: size ?? context.metrics.control),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bar = _bar;
    final name = widget.title ?? _language?.name;
    final corners = context.shape.field;
    // The ring goes around the code only, and a bar above it has the top
    // corners.
    final ring = widget.toolbar || bar != null
        ? corners.copyWith(topLeft: Radius.zero, topRight: Radius.zero)
        : corners;
    return CallbackShortcuts(
      bindings: _everywhere,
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
                    controller: _controller,
                    line: bar == _Bar.line,
                    initial: bar == _Bar.find ? _searchFor : '',
                    onClose: _closeBar,
                  ),
                  const HLine(),
                ],
                Expanded(
                  child: CallbackShortcuts(
                    bindings: _inCode,
                    child: Focus(
                      focusNode: _focus,
                      onFocusChange: (has) => setState(() {
                        if (!has) _pressed = false;
                      }),
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BlockDecoration(
                          borderRadius: ring,
                          border: _focus.hasPrimaryFocus && !_pressed
                              ? Border.all(color: c.focus, width: Stroke.bold)
                              : null,
                        ),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: _code(context),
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
    );
  }
}
