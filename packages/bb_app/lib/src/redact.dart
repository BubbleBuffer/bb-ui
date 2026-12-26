// Takes secrets out of text that is logged or leaves the app. This is the
// net, not the plan: do not log a secret in the first place. Nothing here
// throws.

/// What replaces a secret.
const redacted = '[redacted]';

/// What replaces a long opaque run that nothing names: a key, a proof, base64.
const redactedBlob = '[redacted-blob]';

/// Either mark, to count or highlight them.
final RegExp redactionMark = RegExp(r'\[redacted(?:-blob)?\]');

/// Literal secrets shorter than this are ignored: they would blot out
/// ordinary text.
const minSecretLength = 4;

const _failed = '[redaction failed]';

/// Words that make a name sensitive anywhere inside one of its words.
final _sensitivePart = RegExp(
  'password|passphrase|passwd|secret|token|proof|ticket|pairing|signature'
  '|cookie|credential',
);

/// Words that make a name sensitive as a whole word.
final _sensitiveWord = RegExp(
  r'^(?:auth.*|psks?|codes?'
  r'|(?:api|access|private|session|device|encryption|signing|shared|master)?'
  r'keys?)$',
);

/// `keyboard`, `keyframe`, `keycode` and a key's id, in any spelling.
final _allowed = RegExp(
  r'(?<![a-z])key[_\-.\s]?(?:board|frame|code|id)s?(?![a-z])',
);

final _camelHump = RegExp('(?<=[a-z0-9])(?=[A-Z])');
final _nameBreak = RegExp(r'[_\-.\s]+');

/// Whether a field called [name] holds something that must never be written.
bool isSensitiveName(String name) => _sensitiveWords(name).isNotEmpty;

List<String> _sensitiveWords(String name) {
  final words = name
      .replaceAll(_camelHump, '_')
      .toLowerCase()
      .replaceAll(_allowed, '')
      .split(_nameBreak);
  return [
    for (final w in words)
      if (_sensitiveWord.hasMatch(w) || _sensitivePart.hasMatch(w)) w,
  ];
}

/// An exit, status or error code. A pairing code is longer, also when it is
/// written in groups (`123 456`).
final _shortNumber = RegExp(r'-?\d{1,3}(?=[.:]?(?:$|\s(?!\d)|[,;&}\])]))');

/// Whether the value that starts at [start] in [text] may stay under [name]:
/// a short number under a name that is sensitive for the word `code` alone.
bool _isPlainCode(String name, String text, [int start = 0]) =>
    _sensitiveWords(name).every((w) => w == 'code') &&
    _shortNumber.matchAsPrefix(text, start) != null;

/// URL parameters are judged more strictly: any `key` inside the name counts.
bool _isSensitiveParam(String name, String value) {
  final lower = name.toLowerCase();
  return lower == 'sig' ||
      lower.replaceAll(_allowed, '').contains('key') ||
      isSensitiveName(name) && !_isPlainCode(name, value);
}

final _userInfo = RegExp(r'(://)[^\s/@:"]*:[^\s/@"]*@');
final _urlParam = RegExp(r'''([?&#;]([\w.\-]+)=)([^&\s#"'<>]*)''');

/// The rest of an Authorization line. A Bearer value is one word, so what
/// follows it stays.
final _authorization = RegExp(
  r'(authorization(?!\s*[:=]\s*\[redacted)\s*[:=]\s*)'
  r'(?:(bearer\s+)[^\s"<>]+|[^\r\n]+)',
  caseSensitive: false,
);
final _bearer = RegExp(r'\bbearer\s+[^\s"<>]+', caseSensitive: false);

/// `pairing key abc`, also without a colon.
final _pairingKey = RegExp(
  r'(\bpairing[ _-]?key(?!\s*[:=]?\s*\[redacted)\s*[:=]?\s+)[^\s"<>]+',
  caseSensitive: false,
);

/// `"name":` in JSON, and what a plain value or string there looks like.
final _jsonName = RegExp(r'"([\w.\-]+)"\s*:\s*');
final _jsonString = RegExp(r'"(?:[^"\\]|\\.)*"?');
final _jsonPlain = RegExp(r'[^\s,}\]]+');

/// The name and separator of `name=value` or `name: value`. The value is
/// matched apart, so one that holds a pair itself (`failed: token=abc`) is
/// still looked into.
final _pairName = RegExp(r'(?<![\w.\-])([A-Za-z][\w.\-]*)\s*[=:]\s*');
final _pairValue = RegExp(
  r'''\[redacted(?:-blob)?\]|"[^"]*"|'[^']*'|[^\s,;&}\])"']+''',
);
final _bearerMark = RegExp(r'bearer \[redacted', caseSensitive: false);

/// Hashes and keys in hex.
final _longHex = RegExp('[0-9a-fA-F]{64,}');
final _blob = RegExp(r'[A-Za-z0-9+/_=\-]{40,}');
final _blobNoSlash = RegExp(r'[A-Za-z0-9+_=\-]{40,}');

/// [text] without secrets: the literal [secrets], user names and passwords in
/// URLs, URL parameters, Authorization lines, Bearer values, pairing keys,
/// `name=value`, `name: value` and JSON pairs with a sensitive name, and long
/// opaque runs. The folder [home] shows as `~`. A number of up to three digits
/// under a `code` stays: `exit code: 3`.
///
/// [keepPaths] is for stack traces and file lists: a `/` ends an opaque run,
/// so long paths stay readable.
String redactText(
  String text, {
  Iterable<String> secrets = const [],
  String? home,
  bool keepPaths = false,
}) {
  try {
    // Literals go first, while no other rule has cut one in half.
    var out = _withoutLiterals(text, secrets);
    out = _withTilde(out, home);
    out = out.replaceAllMapped(_userInfo, (m) => '${m[1]}$redacted@');
    out = out.replaceAllMapped(
      _urlParam,
      (m) => _isSensitiveParam(m[2]!, m[3]!) ? '${m[1]}$redacted' : m[0]!,
    );
    out = out.replaceAllMapped(
      _authorization,
      (m) => '${m[1]}${m[2] == null ? '' : 'Bearer '}$redacted',
    );
    out = out.replaceAll(_bearer, 'Bearer $redacted');
    out = out.replaceAllMapped(_pairingKey, (m) => '${m[1]}$redacted');
    out = _withoutJsonPairs(out);
    out = _withoutPairs(out);
    out = out.replaceAll(_longHex, redacted);
    return out.replaceAll(keepPaths ? _blobNoSlash : _blob, redactedBlob);
  } catch (_) {
    return _failed;
  }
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

String _withoutLiterals(String text, Iterable<String> secrets) {
  // Longest first, so a secret that contains a shorter one goes whole.
  final literals = [
    for (final s in secrets)
      if (s.trim().length >= minSecretLength) s.trim(),
  ]..sort((a, b) => b.length.compareTo(a.length));
  if (literals.isEmpty) return text;
  return text.replaceAll(
    RegExp(literals.map(RegExp.escape).join('|')),
    redacted,
  );
}

/// Writes [home] as `~`, whichever way the slashes lean, and only where the
/// folder name ends there.
String _withTilde(String text, String? home) {
  final parts = (home ?? '').trim().split(RegExp(r'[/\\]+'));
  while (parts.isNotEmpty && parts.last.isEmpty) {
    parts.removeLast();
  }
  if (parts.isEmpty) return text;
  final folder = parts.map(RegExp.escape).join(r'[/\\]+');
  return text.replaceAll(
    RegExp('$folder(?![\\w-]|\\.\\w)', caseSensitive: false),
    '~',
  );
}

String _withoutJsonPairs(String text) {
  final out = StringBuffer();
  var done = 0;
  for (final m in _jsonName.allMatches(text)) {
    if (m.start < done ||
        !isSensitiveName(m[1]!) ||
        _isPlainCode(m[1]!, text, m.end)) {
      continue;
    }
    final end = _jsonValueEnd(text, m.end);
    if (end == m.end) continue;
    out
      ..write(text.substring(done, m.end))
      ..write('"$redacted"');
    done = end;
  }
  out.write(text.substring(done));
  return out.toString();
}

/// Where the JSON value at [start] ends. A list or object goes to its own
/// closing bracket, or to the end of a text that was cut off.
int _jsonValueEnd(String text, int start) {
  var depth = 0;
  var at = start;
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

String _withoutPairs(String text) {
  final out = StringBuffer();
  var done = 0;
  for (final m in _pairName.allMatches(text)) {
    if (m.start < done || !isSensitiveName(m[1]!)) continue;
    final value = _pairValue.matchAsPrefix(text, m.end);
    if (value == null ||
        value[0]!.startsWith(redactionMark) ||
        _isPlainCode(m[1]!, text, m.end) ||
        _bearerMark.matchAsPrefix(text, m.end) != null) {
      continue;
    }
    out
      ..write(text.substring(done, m.end))
      ..write(redacted);
    done = value.end;
  }
  out.write(text.substring(done));
  return out.toString();
}
