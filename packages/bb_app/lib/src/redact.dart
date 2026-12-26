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
bool isSensitiveName(String name) {
  final words = name
      .replaceAll(_camelHump, '_')
      .toLowerCase()
      .replaceAll(_allowed, '')
      .split(_nameBreak);
  return words.any(
    (w) => _sensitiveWord.hasMatch(w) || _sensitivePart.hasMatch(w),
  );
}

/// URL parameters are judged more strictly: any `key` inside the name counts.
bool _isSensitiveParam(String name) {
  final lower = name.toLowerCase();
  return lower == 'sig' ||
      lower.replaceAll(_allowed, '').contains('key') ||
      isSensitiveName(name);
}

final _userInfo = RegExp(r'(://)[^\s/@:"]*:[^\s/@"]*@');
final _urlParam = RegExp(r'''([?&#;]([\w.\-]+)=)[^&\s#"'<>]*''');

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

/// `"name": value` in JSON; a list or object goes as a whole.
final _jsonPair = RegExp(
  r'"([\w.\-]+)"(\s*:\s*)'
  r'("(?:[^"\\]|\\.)*"|\[[^\]]*\]|\{[^}]*\}|[^\s,}\]]+)',
);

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
/// opaque runs. The folder [home] shows as `~`.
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
      (m) => _isSensitiveParam(m[2]!) ? '${m[1]}$redacted' : m[0]!,
    );
    out = out.replaceAllMapped(
      _authorization,
      (m) => '${m[1]}${m[2] == null ? '' : 'Bearer '}$redacted',
    );
    out = out.replaceAll(_bearer, 'Bearer $redacted');
    out = out.replaceAllMapped(_pairingKey, (m) => '${m[1]}$redacted');
    out = out.replaceAllMapped(
      _jsonPair,
      (m) => isSensitiveName(m[1]!) ? '"${m[1]}"${m[2]}"$redacted"' : m[0]!,
    );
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
    if (isSensitiveName(name)) return redacted;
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

String _withoutPairs(String text) {
  final out = StringBuffer();
  var done = 0;
  for (final m in _pairName.allMatches(text)) {
    if (m.start < done || !isSensitiveName(m[1]!)) continue;
    final value = _pairValue.matchAsPrefix(text, m.end);
    if (value == null ||
        value[0]!.startsWith(redactionMark) ||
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
