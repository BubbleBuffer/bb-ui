// The colouring: a line is read from left to right with the rules of the mode
// it is in, and what is open at its end (a comment, a text) is the state the
// next line starts with. A language is a table of modes. What no rule matches
// keeps the mode's own token, so no text can get lost or stop the reading.

import 'dart:math' as math;

import '../code_language.dart';

/// A rule: where [pattern] matches, the text is a [token] and the reading may
/// go into another mode or back.
class Rule {
  const Rule(
    this.pattern,
    this.token, {
    this.to,
    this.back = false,
    this.until,
    this.words,
    this.nextLine = false,
    this.notAfterValue = false,
  });

  /// A regular expression. A group in it is there for [until] only.
  final String pattern;
  final CodeToken token;

  /// The mode to go into.
  final String? to;

  /// Whether this ends the mode.
  final bool back;

  /// For a mode whose end depends on its start, such as a raw string: the text
  /// that ends it. It gets the match and the match's first group.
  final String Function(Match match, String group)? until;

  /// The token of known words. With it an unknown word before a `(` is a
  /// function, and one that starts with a capital a type.
  final Map<String, CodeToken>? words;

  /// Whether [to] starts on the next line only, as a heredoc does.
  final bool nextLine;

  /// Whether this is an operator, and not a rule at all, right after a value:
  /// the `/` of a division is no regular expression.
  final bool notAfterValue;
}

/// What a mode's end looks like when it has no rules.
enum End {
  /// The text [Rule.until] gave, anywhere in a line.
  text,

  /// The same, alone on a line.
  line,

  /// The same, at the start of a line, once or more.
  fence,

  /// A line that is indented no more than the one the mode started in.
  indent,
}

/// What the text is read as from one point on.
class Mode {
  Mode(
    this.rules, {
    this.token = CodeToken.plain,
    this.line = false,
    this.end,
    this.embed,
    this.embedEnd,
  });

  final List<Rule> rules;

  /// What the text between the rules' matches is.
  final CodeToken token;

  /// Whether it ends with the line, unless a backslash stands there. So a text
  /// that was never closed spoils one line only.
  final bool line;

  /// How it ends, in place of [rules].
  final End? end;

  /// Another language up to [embedEnd], or up to [end].
  final Grammar? Function(String info)? embed;
  final String? embedEnd;

  RegExp? _pattern, _embedEnd;
  late final List<int> _groups;

  RegExp _compile(bool ignoreCase) {
    final done = _pattern;
    if (done != null) return done;
    var group = 1;
    _groups = [
      for (final rule in rules)
        () {
          final at = group;
          // Matching nothing always works and tells how many groups there are.
          group += 1 + RegExp('${rule.pattern}|').firstMatch('')!.groupCount;
          return at;
        }(),
    ];
    return _pattern = RegExp(
      rules.isEmpty ? r'$' : rules.map((r) => '(${r.pattern})').join('|'),
      caseSensitive: !ignoreCase,
    );
  }

  RegExp get _embedStop =>
      _embedEnd ??= RegExp(embedEnd!, caseSensitive: false);
}

/// What is open at the end of a line.
class _State {
  const _State(
    this.mode, {
    this.below,
    this.until = '',
    this.info = '',
    this.inner,
  });

  final Mode mode;
  final _State? below;
  final String until, info;

  /// Where the embedded language is.
  final _State? inner;

  int get depth {
    var n = 0;
    for (_State? s = this; s != null; s = s.below) {
      n++;
    }
    return n;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _State &&
          identical(mode, other.mode) &&
          until == other.until &&
          info == other.info &&
          inner == other.inner &&
          below == other.below;

  @override
  int get hashCode => Object.hash(mode, until, info, inner, below);
}

/// A language as a table of modes; it starts in `root`.
class Grammar extends CodeLanguage {
  Grammar(
    super.name,
    this.modes, {
    super.aliases,
    super.typing,
    this.ignoreCase = false,
  });

  final Map<String, Mode> modes;
  final bool ignoreCase;

  late final _State _start = _State(modes['root']!);

  @override
  CodeColoring color() => _Coloring(this);

  /// Longer lines are data or built code; they are drawn plain.
  static const longestLine = 10000;

  /// Deeper nesting is not followed.
  static const _deepest = 60;

  /// How often the mode may change without a character read.
  static const _changesInPlace = 8;

  /// Reads [line] from [state], tells [out] about each piece and returns what
  /// is open at the end.
  _State _read(String line, _State state, _Runs? out) {
    if (line.length > longestLine) {
      out?.add(line.length, CodeToken.plain);
      return state;
    }
    var s = state;
    var pos = 0;
    var changes = 0;
    var afterValue = false;
    Iterator<Match>? found;
    List<_State Function(_State)>? later;

    void enter(_State next, int at) {
      s = next;
      found = null;
      if (at == pos) {
        changes++;
      } else {
        changes = 0;
      }
      pos = at;
    }

    final entry = s.mode.end;
    if (entry == End.line || entry == End.fence || entry == End.indent) {
      final ends = switch (entry!) {
        End.indent => line.trim().isNotEmpty && _indent(line) <= s.until.length,
        End.fence =>
          line.trimLeft().startsWith(s.until) &&
              line.trim().replaceAll(s.until[0], '').isEmpty,
        _ => line.trim() == s.until,
      };
      if (!ends) {
        final embedded = s.mode.embed?.call(s.info);
        if (embedded == null) {
          out?.add(line.length, s.mode.token);
          return s;
        }
        final inner = embedded._read(line, s.inner ?? embedded._start, out);
        return _State(
          s.mode,
          below: s.below,
          until: s.until,
          info: s.info,
          inner: inner,
        );
      }
      s = s.below!;
      if (entry != End.indent) {
        out?.add(line.length, CodeToken.string);
        return s;
      }
    }

    while (pos < line.length) {
      final mode = s.mode;
      if (mode.end == End.text) {
        final at = line.indexOf(s.until, pos);
        if (at < 0) {
          out?.add(line.length, mode.token);
          pos = line.length;
          break;
        }
        out?.add(at + s.until.length, mode.token);
        afterValue = true;
        enter(s.below!, at + s.until.length);
        continue;
      }
      if (mode.embedEnd != null) {
        final embedded = mode.embed!(s.info)!;
        final stop = mode._embedStop.allMatches(line, pos).firstOrNull;
        final end = stop?.start ?? line.length;
        final part = pos == 0 && end == line.length
            ? line
            : line.substring(pos, end);
        out?._base += pos;
        final inner = embedded._read(part, s.inner ?? embedded._start, out);
        out?._base -= pos;
        if (stop == null) {
          return _State(mode, below: s.below, info: s.info, inner: inner);
        }
        enter(s.below!, end);
        continue;
      }

      final matches = found ??= mode
          ._compile(ignoreCase)
          .allMatches(line, pos)
          .iterator;
      if (!matches.moveNext()) {
        out?.add(line.length, mode.token);
        break;
      }
      final m = matches.current;
      if (m.start > pos) {
        out?.add(m.start, mode.token);
        final before = line.substring(pos, m.start).trimRight();
        if (before.isNotEmpty) {
          afterValue = _closes.contains(before[before.length - 1]);
        }
        pos = m.start;
        changes = 0;
      }
      var i = 0;
      while (m.group(mode._groups[i]) == null) {
        i++;
      }
      final rule = mode.rules[i];
      if (rule.notAfterValue && afterValue) {
        out?.add(pos + 1, mode.token);
        afterValue = false;
        enter(s, pos + 1);
        continue;
      }
      var token = rule.token;
      if (rule.words case final words?) {
        token = _word(line, m, words);
      }
      out?.add(m.end, token);
      afterValue =
          token != CodeToken.keyword &&
          token != CodeToken.comment &&
          (rule.words != null || rule.back || rule.token != mode.token);

      if (rule.back && s.below != null) {
        enter(s.below!, m.end);
      } else if (rule.to case final to? when s.depth < _deepest) {
        final groupAt = mode._groups[i] + 1;
        final group = groupAt <= m.groupCount ? m.group(groupAt) ?? '' : '';
        final next = modes[to]!;
        final until = next.end == End.indent
            ? line.substring(0, _indent(line))
            : rule.until?.call(m, group) ?? '';
        final info = next.embed != null ? line.substring(m.end).trim() : '';
        _State open(_State below) =>
            _State(next, below: below, until: until, info: info);
        if (rule.nextLine || next.end == End.indent) {
          (later ??= []).add(open);
          pos = m.end;
        } else {
          enter(open(s), m.end);
          if (next.end == End.fence) {
            out?.add(line.length, token);
            return s;
          }
        }
      } else {
        pos = m.end;
      }
      if (changes > _changesInPlace) {
        out?.add(pos + 1, mode.token);
        enter(s, pos + 1);
      }
    }

    if (!line.endsWith(r'\')) {
      _State? lowest;
      for (_State? at = s; at != null; at = at.below) {
        if (at.mode.line) lowest = at;
      }
      if (lowest != null) s = lowest.below!;
    }
    if (later != null) {
      for (final open in later.reversed) {
        s = open(s);
      }
    }
    return s;
  }

  static const _closes = ')]}';

  static int _indent(String line) => line.length - line.trimLeft().length;

  CodeToken _word(String line, Match m, Map<String, CodeToken> words) {
    final word = m[0]!;
    final known = words[ignoreCase ? word.toLowerCase() : word];
    if (known != null) return known;
    var at = m.end;
    while (at < line.length && line.codeUnitAt(at) == _space) {
      at++;
    }
    if (at < line.length && line.codeUnitAt(at) == _paren ||
        line.startsWith('<', m.end) &&
            _generic.matchAsPrefix(line, m.end) != null) {
      return CodeToken.function;
    }
    final first = word.codeUnitAt(0);
    return first >= _capitalA && first <= _capitalZ
        ? CodeToken.type
        : CodeToken.plain;
  }

  /// `<T>(` behind the name of a function.
  static final _generic = RegExp(r'<[^<>(){};]{1,60}>\(');

  static const _space = 0x20, _paren = 0x28, _capitalA = 0x41, _capitalZ = 0x5a;
}

/// Collects a line's runs: each starts where the one before ended, and
/// neighbours with one token become one run.
class _Runs {
  _Runs(this.line);
  final String line;
  final List<CodeRun> list = [];
  int _at = 0, _base = 0;

  void add(int end, CodeToken token) {
    var to = end + _base;
    if (to > line.length) to = line.length;
    // A run never ends inside a character of two units, such as an emoji.
    if (to > 0 &&
        to < line.length &&
        line.codeUnitAt(to) & _half == _low &&
        line.codeUnitAt(to - 1) & _half == _high) {
      to++;
    }
    if (to <= _at) return;
    if (list.isNotEmpty && list.last.token == token) {
      list.last = (start: list.last.start, end: to, token: token);
    } else {
      list.add((start: _at, end: to, token: token));
    }
    _at = to;
  }

  static const _half = 0xfc00, _high = 0xd800, _low = 0xdc00;
}

class _Coloring implements CodeColoring {
  _Coloring(this.grammar);

  final Grammar grammar;
  List<String> _lines = [];

  /// What is open at the end of each line. Those before [_known] are right.
  /// From [_same] up to [_old] they were right before the last change; if the
  /// reading arrives at the same state there, they still are.
  final List<_State?> _ends = [];
  int _known = 0, _same = 0, _old = 0;

  /// What [guess] took to be open at the end of a line.
  final Map<int, _State> _guessed = {};

  /// How far above a line [guess] starts.
  static const _guessLines = 60;

  /// How many lines are read between two looks at the clock.
  static const _slice = 32;

  @override
  void setLines(List<String> lines) {
    final before = _lines;
    final shorter = before.length < lines.length ? before.length : lines.length;
    var start = 0;
    while (start < shorter && before[start] == lines[start]) {
      start++;
    }
    var tail = 0;
    while (tail < shorter - start &&
        before[before.length - 1 - tail] == lines[lines.length - 1 - tail]) {
      tail++;
    }
    _change(start, before.length - tail, lines.length - tail - start);
    _lines = List.of(lines);
  }

  @override
  void replaceLines(int start, int end, List<String> lines) {
    _change(start, end, lines.length);
    _lines.replaceRange(start, end, lines);
  }

  void _change(int start, int end, int count) {
    if (start == end && count == 0) return;
    _guessed.clear();
    final old = _old > _known ? _old : _known;
    // Two changes in a row: only what lies behind both, and was not read
    // since, can still be right.
    var same = end;
    if (_old > _known) same = math.max(end, math.max(_same, _known));
    if (count == end - start) {
      _ends.fillRange(start, end, null);
    } else {
      _ends.replaceRange(start, end, List.filled(count, null));
    }
    final shift = count - (end - start);
    _same = same + shift;
    _old = old > same ? old + shift : 0;
    if (start < _known) _known = start;
  }

  _State _before(int line) => line == 0 ? grammar._start : _ends[line - 1]!;

  void _step() {
    final at = _known;
    final end = grammar._read(_lines[at], _before(at), null);
    final joins = at >= _same && at < _old && _ends[at] == end;
    _ends[at] = end;
    _known = joins ? _old : at + 1;
    if (_known >= _old) _old = 0;
  }

  @override
  List<CodeRun> runs(int line) {
    while (_known < line) {
      _step();
    }
    return _runsFrom(_before(line), line);
  }

  List<CodeRun> _runsFrom(_State state, int line) {
    final out = _Runs(_lines[line]);
    grammar._read(_lines[line], state, out);
    return out.list;
  }

  @override
  bool readTo(int line, Duration budget) {
    if (_known >= line) return true;
    final clock = Stopwatch()..start();
    while (_known < line) {
      for (var i = 0; i < _slice && _known < line; i++) {
        _step();
      }
      if (clock.elapsed >= budget) break;
    }
    return _known >= line;
  }

  @override
  List<CodeRun> guess(int line) {
    if (_known >= line) return runs(line);
    var from = line;
    while (from > _known &&
        from > line - _guessLines &&
        !_guessed.containsKey(from - 1)) {
      from--;
    }
    var state = from == _known
        ? _before(from)
        : _guessed[from - 1] ?? grammar._start;
    for (var i = from; i < line; i++) {
      state = _guessed[i] = grammar._read(_lines[i], state, null);
    }
    return _runsFrom(state, line);
  }
}
