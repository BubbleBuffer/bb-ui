// Comments on parts of a board, as they stand in comments.json.

import 'dart:convert';

const _formatVersion = 1;

class Comment {
  const Comment({
    required this.number,
    required this.version,
    required this.screen,
    required this.part,
    required this.text,
    required this.time,
    this.resolved = false,
  });

  /// Null when something it needs is missing.
  static Comment? fromJson(Object? json) => switch (json) {
    {
      'number': final int number,
      'version': final String version,
      'screen': final String screen,
      'part': final String part,
      'text': final String text,
      'time': final String time,
    } =>
      Comment(
        number: number,
        version: version,
        screen: screen,
        part: part,
        text: text,
        time: DateTime.tryParse(time) ?? DateTime.utc(0),
        resolved: json['resolved'] == true,
      ),
    _ => null,
  };

  /// Names the comment for good; a deleted one leaves a gap.
  final int number;

  /// The ids of the version and the screen it is on.
  final String version, screen;

  /// The id of a control or an item, or a path in the screen such as
  /// `/children/2` or `/shell`.
  final String part;
  final String text;
  final DateTime time;
  final bool resolved;

  Comment copyWith({String? text, bool? resolved}) => Comment(
    number: number,
    version: version,
    screen: screen,
    part: part,
    text: text ?? this.text,
    time: time,
    resolved: resolved ?? this.resolved,
  );

  Map<String, Object?> toJson() => {
    'number': number,
    'version': version,
    'screen': screen,
    'part': part,
    'text': text,
    'time': time.toUtc().toIso8601String(),
    if (resolved) 'resolved': true,
  };
}

/// Reads comments.json. Throws a [FormatException] when a part of it cannot be
/// read, so it is never written over.
List<Comment> readComments(String text) {
  if (jsonDecode(text) case {'comments': final List<Object?> list}) {
    return [
      for (final item in list)
        Comment.fromJson(item) ??
            (throw const FormatException('A comment is not complete')),
    ];
  }
  throw const FormatException('It has no list "comments"');
}

String writeComments(List<Comment> comments) =>
    '${const JsonEncoder.withIndent('  ').convert({
      'v': _formatVersion,
      'comments': [for (final comment in comments) comment.toJson()],
    })}\n';
