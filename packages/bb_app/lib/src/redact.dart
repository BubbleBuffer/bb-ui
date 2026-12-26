// Takes secrets out of text that is logged or leaves the app. This is the
// net, not the plan: do not log a secret in the first place. Nothing here
// throws.

/// What replaces a secret.
const redacted = '[redacted]';

/// What replaces a long opaque run that nothing names: a key, a proof, base64.
const redactedBlob = '[redacted-blob]';

/// Either mark, to count or highlight them.
final RegExp redactionMark = RegExp(r'\[redacted(?:-blob)?\]');

/// Literal secrets shorter than this are ignored: hiding every `a` would ruin
/// the text. Passing one is a mistake, so debug builds assert; a blank one is
/// just an empty setting.
const minSecretLength = 4;

const _failed = '[redaction failed]';

/// Words that make a name sensitive anywhere inside one of its words.
final _sensitivePart = RegExp(
  'password|passphrase|passwd|secret|token|proof|ticket|pairing|signature'
  '|cookie|credential|keycode|keyid',
);

/// Words that make a name sensitive as a whole word. `keyboard` and `keyframe`
/// are not among them, `key_board` is.
final _sensitiveWord = RegExp(
  r'^(?:auth.*|psks?|codes?'
  r'|(?:api|access|private|session|device|encryption|signing|shared|master'
  r'|ssh)?keys?)$',
);

final _camelHump = RegExp('(?<=[a-z0-9])(?=[A-Z])');

/// `SSH` and `Key` in `SSHKey`.
final _acronymEnd = RegExp('(?<=[A-Z])(?=[A-Z][a-z])');
final _nameBreak = RegExp(r'[_\-.\s\d]+');

/// Whether a field called [name] holds something that must never be written.
bool isSensitiveName(String name) => _sensitiveWords(name).isNotEmpty;

/// The name is judged by its words and as one word, so that neither `passWord`
/// nor `to_ken` gets through.
List<String> _sensitiveWords(String name) {
  final humps = name.replaceAll(_camelHump, '_');
  return [
    for (final w in {
      // Both ways, since `KEy` is a word as well.
      ...humps.toLowerCase().split(_nameBreak),
      ...humps.replaceAll(_acronymEnd, '_').toLowerCase().split(_nameBreak),
      _asOneWord(name),
    })
      if (_sensitiveWord.hasMatch(w) || _sensitivePart.hasMatch(w)) w,
  ];
}

String _asOneWord(String name) => name.toLowerCase().replaceAll(_nameBreak, '');

/// An exit, status or error code. A pairing code is longer, also when it is
/// written in groups (`123 456`).
final _shortNumber = RegExp(
  r'-?\d{1,3}(?=[.:]?(?:$|[\r\n]|[ \t](?![ \t]*\d)|[,;&}\])](?!\d)))',
);

/// Whether the value that starts at [start] in [text] may stay under [name]:
/// a short number under a name that is sensitive for the word `code` alone.
bool _isPlainCode(String name, String text, [int start = 0]) {
  final words = _sensitiveWords(name).toSet();
  return words.length == 1 &&
      words.single == 'code' &&
      !_asOneWord(name).contains('key') &&
      _shortNumber.matchAsPrefix(text, start) != null;
}

/// URL parameters are judged more strictly: any `key` inside the name counts.
bool _isSensitiveParam(String name) {
  final word = _asOneWord(name);
  return word == 'sig' || word.contains('key') || isSensitiveName(name);
}

final _userInfo = RegExp(r'(?<=://)[^\s/@:"]*:[^\s/@"]*(?=@)');

/// Hashes and keys in hex.
final _longHex = RegExp('[0-9a-fA-F]{64,}');
final _blob = RegExp(r'[A-Za-z0-9+/_=\-]{40,}');
final _blobNoSlash = RegExp(r'[A-Za-z0-9+_=\-]{40,}');

/// A secret with a label in front. Only the label is matched while scanning, so
/// a label inside the value of another one is found too.
class _Labelled {
  _Labelled(this.label, this.value, {this.quoted, this.hides});

  final RegExp label;

  /// A run of characters: wherever in it one starts to read, it ends at the
  /// same place.
  final RegExp value;

  /// Tried before [value]: a value that may have spaces.
  final RegExp? quoted;

  /// Whether the name in the label, its first group, hides the value. Null:
  /// the label always does.
  final bool Function(String name)? hides;
}

/// A value with spaces. A quote that never closes takes the rest of the line,
/// and a code may be written in groups: `123 456`.
final _spaced = RegExp(
  r"""\\*"(?:[^"]*"|[^\r\n]*)|\\*'(?:[^']*'|[^\r\n]*)"""
  r'|\d{1,4}(?:[ \t,]\d{1,4})+(?!\w)',
);

final _labelled = [
  // The rest of the line, whatever the scheme.
  _Labelled(
    RegExp(r'authorization\s*[:=]\s*', caseSensitive: false),
    RegExp(r'[^\r\n]+'),
  ),
  _Labelled(RegExp(r'bearer\s+', caseSensitive: false), RegExp(r'[^\s"<>]+')),
  // `pairing key abc`, also without a colon.
  _Labelled(
    RegExp(r'\bpairing[ _-]?key\s*[:=]?\s+', caseSensitive: false),
    RegExp(r'[^\s"<>]+'),
  ),
  _Labelled(
    RegExp(r'[?&#;]([\w.\-]+)='),
    RegExp(r'[^&\s#"<>]+'),
    hides: _isSensitiveParam,
  ),
  // JSON inside a JSON string: `{\"name\":\"value\",\"name\":1}`.
  _Labelled(
    RegExp(r'(?<!\\)\\+"([\w.\-]+)\\+"\s*:\s*\\+"'),
    RegExp(r'(?:[^"\\]|\\+[^"\\])+'),
    hides: isSensitiveName,
  ),
  _Labelled(
    RegExp(r'(?<!\\)\\+"([\w.\-]+)\\+"\s*:\s*'),
    RegExp(r'(?:\[redacted(?:-blob)?\]|[^\s,}\]\\"])+'),
    hides: isSensitiveName,
  ),
  // `name=value` and `name: value`. A mark belongs to the value, so text that
  // was redacted before is read the same way again.
  _Labelled(
    RegExp(r'(?<![\w.\-])([\w.\-]+)\s*[=:]\s*'),
    RegExp(r"""["']?(?:\[redacted(?:-blob)?\]|[^\s,;&}\])"'])+"""),
    quoted: _spaced,
    hides: isSensitiveName,
  ),
  // `--name value` on a command line, unless another option follows.
  _Labelled(
    RegExp(r'(?<![\w.\-])--([\w.\-]+)[ \t]+(?![\s=:\-])'),
    RegExp(r'[^\s"]+'),
    quoted: _spaced,
    hides: isSensitiveName,
  ),
];

/// `"name":` in JSON, and what a plain value or string there looks like.
final _jsonName = RegExp(r'"([\w.\-]+)"\s*:\s*');
final _jsonString = RegExp(r'"[^"\\]*(?:\\[\s\S]?[^"\\]*)*"?');
final _jsonPlain = RegExp(r'(?:\[redacted(?:-blob)?\]|[^\s,}\]])+');

/// [text] without secrets: the literal [secrets], user names and passwords in
/// URLs, URL parameters, Authorization lines, Bearer values, pairing keys,
/// `name=value`, `name: value`, `--name value` and JSON pairs with a sensitive
/// name, and long opaque runs. The folder [home] shows as `~`. A number of up
/// to three digits under a `code` stays: `exit code: 3`.
///
/// [secrets] of 1 to 3 characters are ignored, see [minSecretLength].
///
/// [keepPaths] is for stack traces and file lists: a `/` ends an opaque run,
/// so long paths stay readable.
String redactText(
  String text, {
  Iterable<String> secrets = const [],
  String? home,
  bool keepPaths = false,
}) {
  assert(!_hasShortSecret(secrets), 'A secret is too short to be hidden.');
  try {
    // Every rule reads the text as it came. None sees what another one has
    // already replaced, so none can cut a value in half for the next.
    final homes = _homes(text, home);
    final hidden = [..._literals(text, secrets), ..._json(text)];
    void add(int start, int end) => hidden.add(_Hidden(start, end));
    for (final rule in [_userInfo, _longHex]) {
      for (final m in rule.allMatches(text)) {
        add(m.start, m.end);
      }
    }
    final labelEnds = <int>{};
    for (final rule in _labelled) {
      var done = 0;
      for (final m in rule.label.allMatches(text)) {
        final hides = rule.hides;
        if (hides != null &&
            (!hides(m[1]!) || _isPlainCode(m[1]!, text, m.end))) {
          continue;
        }
        var value = rule.quoted?.matchAsPrefix(text, m.end);
        if (value == null) {
          // The run it is in is hidden already.
          if (m.end < done) continue;
          value = rule.value.matchAsPrefix(text, m.end);
          if (value == null) continue;
          done = value.end;
        }
        add(value.start, value.end);
        labelEnds.add(m.end);
      }
    }
    final run = keepPaths ? _blobNoSlash : _blob;
    hidden
      ..addAll(_blobs(text, run, homes, labelEnds))
      ..addAll(homes);
    return _without(text, hidden);
  } catch (_) {
    return _failed;
  }
}

/// Whether [secrets] has one that [redactText] would ignore.
bool _hasShortSecret(Iterable<String> secrets) {
  try {
    return secrets.any(isShortSecret);
  } catch (_) {
    return false;
  }
}

/// Whether [secret] is too short to be hidden, and not just blank.
bool isShortSecret(String secret) {
  final length = secret.trim().length;
  return length > 0 && length < minSecretLength;
}

/// [value] as it may be written under [name]. A sensitive name hides the whole
/// value. Otherwise maps and lists are walked, numbers, booleans and null
/// pass, and everything else is redacted as text. A field called `stack` or
/// `stackTrace` keeps its paths.
Object? redactField(
  String name,
  Object? value, {
  Iterable<String> secrets = const [],
  String? home,
}) {
  Object? walk(String name, Object? value) {
    if (value == null) return null;
    if (isSensitiveName(name)) {
      return value is num && _isPlainCode(name, '$value') ? value : redacted;
    }
    return switch (value) {
      num() || bool() => value,
      Map() => {
        for (final e in value.entries) '${e.key}': walk('${e.key}', e.value),
      },
      Iterable() => [for (final v in value) walk(name, v)],
      _ => redactText(
        '$value',
        secrets: secrets,
        home: home,
        keepPaths: name == 'stack' || name == 'stackTrace',
      ),
    };
  }

  try {
    return walk(name, value);
  } catch (_) {
    return _failed;
  }
}

/// A part of the text and what is written instead.
class _Hidden {
  const _Hidden(this.start, this.end, [this.mark = redacted]);

  final int start;
  final int end;
  final String mark;
}

/// [text] with every part in [hidden] replaced. Parts that overlap or touch
/// become one mark.
String _without(String text, List<_Hidden> hidden) {
  hidden.sort((a, b) {
    final byStart = a.start.compareTo(b.start);
    return byStart != 0 ? byStart : b.end.compareTo(a.end);
  });
  final out = StringBuffer();
  var done = 0;
  for (var i = 0; i < hidden.length;) {
    var _Hidden(:start, :end, :mark) = hidden[i++];
    while (i < hidden.length && hidden[i].start <= end) {
      final next = hidden[i];
      if (next.start == end && (mark == _tilde || next.mark == _tilde)) break;
      if (next.end > end) {
        mark = next.mark == mark ? mark : redacted;
        end = next.end;
      } else if (mark == redactedBlob) {
        mark = next.mark;
      }
      i++;
    }
    out
      ..write(text.substring(done, start))
      ..write(mark);
    done = end;
  }
  out.write(text.substring(done));
  return out.toString();
}

Iterable<_Hidden> _literals(String text, Iterable<String> secrets) sync* {
  for (final s in {for (final s in secrets) s.trim()}) {
    if (s.length < minSecretLength) continue;
    // From the next character on: a secret can overlap itself.
    for (var at = text.indexOf(s); at >= 0; at = text.indexOf(s, at + 1)) {
      yield _Hidden(at, at + s.length);
    }
  }
}

const _tilde = '~';

/// Where [home] is in [text], whichever way the slashes lean, plain or percent
/// encoded as in a `file:` address, and only where the folder name ends there.
List<_Hidden> _homes(String text, String? home) {
  final parts = (home ?? '').trim().split(RegExp(r'[/\\]+'));
  while (parts.isNotEmpty && parts.last.isEmpty) {
    parts.removeLast();
  }
  if (parts.isEmpty) return const [];
  final String start;
  if (parts.first.isEmpty) {
    // One slash, so that `file://` stays in front of it, or the two of a share.
    parts.removeAt(0);
    start = '(?:\\\\\\\\|$_slash)';
  } else {
    start = parts.first.endsWith(':') ? _beforeDrive : r'(?<![/\\])';
  }
  final path = parts.map(_plainOrEncoded).join('$_slash+');
  final folder = RegExp('$start$path(?![\\w-]|\\.\\w)', caseSensitive: false);
  return [
    for (final m in folder.allMatches(text)) _Hidden(m.start, m.end, _tilde),
  ];
}

const _slash = r'(?:[/\\]|%2F|%5C)';

/// No letter stands in front of a drive, but the end of an escape may.
const _beforeDrive = r'(?:(?<![a-z])|(?<=%2F|%5C|\\[nrt]))';

/// A pattern for [part] of a path in which each character other than a letter
/// or digit may be percent encoded.
String _plainOrEncoded(String part) =>
    part.runes.map(String.fromCharCode).map(_charOrEncoded).join();

String _charOrEncoded(String char) {
  if (RegExp('[A-Za-z0-9]').hasMatch(char)) return char;
  final forms = {
    char,
    Uri.encodeComponent(char.toLowerCase()),
    Uri.encodeComponent(char.toUpperCase()),
  };
  return '(?:${forms.map(RegExp.escape).join('|')})';
}

/// The name at the start of an opaque run: `token=` is in one as well. With a
/// digit in it, it may be part of the secret.
final _runLabel = RegExp(r'[A-Za-z_\-]+=');

/// The opaque runs of [text]. The home folder is not part of one, and neither
/// is a short name in front whose value is hidden anyway.
Iterable<_Hidden> _blobs(
  String text,
  RegExp run,
  List<_Hidden> homes,
  Set<int> labelEnds,
) sync* {
  var from = 0;
  for (final (i, to) in [...homes.map((h) => h.start), text.length].indexed) {
    for (final m in run.allMatches(text.substring(from, to))) {
      var start = from + m.start;
      final end = from + m.end;
      final label = _runLabel.matchAsPrefix(text, start);
      if (label != null &&
          labelEnds.contains(label.end) &&
          !run.hasMatch(label[0]!)) {
        start = label.end;
      }
      if (start < end) yield _Hidden(start, end, redactedBlob);
    }
    if (i < homes.length) from = homes[i].end;
  }
}

Iterable<_Hidden> _json(String text) sync* {
  var done = 0;
  var runDone = 0;
  for (final m in _jsonName.allMatches(text)) {
    if (!isSensitiveName(m[1]!) || _isPlainCode(m[1]!, text, m.end)) continue;
    var end = m.end;
    if (m.start >= done) {
      done = end = _jsonValueEnd(text, m.end);
    } else {
      // Inside a hidden value. In broken JSON that one can end too early, so
      // look on, but not for brackets.
      final string = _jsonString.matchAsPrefix(text, m.end);
      if (string != null) {
        end = string.end;
      } else if (m.end >= runDone) {
        runDone = end = _jsonPlain.matchAsPrefix(text, m.end)?.end ?? m.end;
      }
    }
    if (end > m.end) yield _Hidden(m.end, end, '"$redacted"');
  }
}

/// Where the JSON value at [start] ends. A list or object goes to its own
/// closing bracket, or to the end of a text that was cut off.
int _jsonValueEnd(String text, int start) {
  var depth = 0;
  var at = start;
  if (text.startsWith(redactionMark, at)) {
    return _jsonPlain.matchAsPrefix(text, at)!.end;
  }
  while (at < text.length) {
    final string = _jsonString.matchAsPrefix(text, at);
    if (string != null) {
      at = string.end;
    } else if ('[{'.contains(text[at])) {
      depth++;
      at++;
    } else if (depth > 0) {
      if (']}'.contains(text[at])) depth--;
      at++;
    } else {
      return _jsonPlain.matchAsPrefix(text, at)?.end ?? at;
    }
    if (depth == 0) return at;
  }
  return at;
}
