// Generated copy of bb_ui_testing/lib/src/journey_steps.dart. Edit that file and run
// scripts/sync-shared-sources.sh; CI fails when the copy is stale.

/// The scroll drag a journey uses when a scroll step gives no `dy`.
const journeyDefaultScrollDy = -200.0;

/// The most drags a scroll step makes when it gives no `maxScrolls`.
const journeyDefaultMaxScrolls = 50;

/// The four ways a journey names a control.
const journeySelectorKinds = {'key', 'text', 'tooltip', 'semanticsLabel'};

/// A parsed finder of a journey step: exactly one of `key`, `text`, `tooltip`
/// or `semanticsLabel`, with its string.
class JourneySelector {
  const JourneySelector(this.kind, this.text);

  final String kind;
  final String text;

  @override
  String toString() => '$kind "$text"';
}

/// Parses a finder map such as `{key: save}`.
JourneySelector parseJourneySelector(Object? value) {
  final selector = journeyMap(value, 'selector');
  if (selector.length != 1 || selector.values.single is! String) {
    throw const FormatException(
      'A selector needs exactly one string property.',
    );
  }
  final kind = selector.keys.single;
  if (!journeySelectorKinds.contains(kind)) {
    throw FormatException('Unknown selector: $kind.');
  }
  return JourneySelector(kind, selector.values.single as String);
}

/// A map with string keys, copied; anything else is a [FormatException].
Map<String, dynamic> journeyMap(Object? value, String name) {
  if (value is! Map || value.keys.any((key) => key is! String)) {
    throw FormatException('$name must be an object.');
  }
  return Map<String, dynamic>.from(value);
}

/// A step's configuration map, with only [allowed] keys and all [required].
Map<String, dynamic> journeyConfig(
  Object? value,
  Set<String> allowed,
  Set<String> required,
) {
  final config = journeyMap(value, 'action configuration');
  if (!allowed.containsAll(config.keys) ||
      !config.keys.toSet().containsAll(required)) {
    throw FormatException(
      'Expected required keys $required and only keys $allowed.',
    );
  }
  return config;
}

double journeyNumber(Object? value, String name) {
  if (value is! num || !value.isFinite) {
    throw FormatException('$name must be finite.');
  }
  return value.toDouble();
}

int journeyInteger(Object? value, String name) {
  if (value is! int || value < 0) {
    throw FormatException('$name must be a nonnegative integer.');
  }
  return value;
}
