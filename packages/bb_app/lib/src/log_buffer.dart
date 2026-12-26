import 'dart:collection';

import 'redact.dart';

/// One line of a [LogBuffer], already redacted.
class LogLine {
  const LogLine(this.time, this.text);

  final DateTime time;
  final String text;
}

/// An error in a [LogBuffer], already redacted.
class LoggedError extends LogLine {
  const LoggedError(
    super.time,
    super.text, {
    required this.stack,
    required this.source,
  });

  String get error => text;

  /// Empty when there was no stack trace.
  final String stack;

  /// Where it was caught: `flutter` or `platform` for the error hooks.
  final String source;
}

/// The last lines and errors of an app, in memory. Everything is redacted on
/// the way in, so nothing that reads the buffer can leak a secret it was told
/// about. Logging never throws into the caller.
class LogBuffer {
  LogBuffer({
    this.maxLines = defaultMaxLines,
    this.maxErrors = defaultMaxErrors,
    this.maxLength = defaultMaxLength,
    this.home,
    this.keepPaths = false,
    this.sink,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const defaultMaxLines = 200;
  static const defaultMaxErrors = 20;
  static const defaultMaxLength = 8000;

  final int maxLines;
  final int maxErrors;

  /// Longer lines, errors and stack traces are cut here.
  final int maxLength;

  /// The person's home folder, shown as `~`.
  final String? home;

  /// Whether long paths stay readable in lines and errors, as they always do
  /// in stack traces; see [redactText].
  final bool keepPaths;

  /// Gets every redacted line and [LoggedError] as it is added, to print or
  /// store. What it throws is dropped, and what it logs itself stays in the
  /// buffer without coming back to it.
  final void Function(LogLine line)? sink;

  final DateTime Function() _now;
  final _lines = Queue<LogLine>();
  final _errors = Queue<LoggedError>();
  final _secrets = <String>{};
  bool _inSink = false;

  /// Oldest first.
  List<LogLine> get lines => List.unmodifiable(_lines);

  /// Oldest first.
  List<LoggedError> get errors => List.unmodifiable(_errors);

  /// Hides [secret] in everything added from now on. One of 1 to 3 characters
  /// is ignored, see [minSecretLength]; debug builds assert.
  void addSecret(String secret) {
    assert(!isShortSecret(secret), 'The secret is too short to be hidden.');
    _secrets.add(secret);
  }

  /// Adds [text], one entry per line that is not blank.
  void add(String text) {
    // Redacted as a whole: a secret can span lines.
    for (final line in _clean(text, keepPaths).split('\n')) {
      if (line.trim().isEmpty) continue;
      _keep(_lines, LogLine(_now(), _cut(line.trimRight())), maxLines);
    }
  }

  /// Adds an error. Fits `installErrorHooks(log.addError)`.
  void addError(Object error, StackTrace? stack, {required String source}) {
    String text;
    try {
      text = '$error';
    } catch (_) {
      text = '${error.runtimeType}';
    }
    _keep(
      _errors,
      LoggedError(
        _now(),
        _cut(_clean(text, keepPaths)),
        stack: _cut(_clean('${stack ?? ''}', true)),
        source: source,
      ),
      maxErrors,
    );
  }

  String _clean(String text, bool keepPaths) =>
      redactText(text, secrets: _secrets, home: home, keepPaths: keepPaths);

  String _cut(String text) =>
      text.length <= maxLength ? text : '${text.substring(0, maxLength)}...';

  void _keep<T extends LogLine>(Queue<T> queue, T entry, int max) {
    queue.addLast(entry);
    while (queue.length > max) {
      queue.removeFirst();
    }
    if (_inSink) return;
    _inSink = true;
    try {
      sink?.call(entry);
    } catch (_) {
      // Logging must not break what it logs.
    } finally {
      _inSink = false;
    }
  }
}
