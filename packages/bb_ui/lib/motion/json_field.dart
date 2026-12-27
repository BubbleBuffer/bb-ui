// JSON values that know where they are in the file.

/// A value and where it is, so that what is wrong can be found.
class JsonField {
  const JsonField(this.place, this.value);
  final String place;
  final Object? value;

  Never fail(String what) => throw FormatException('$place: $what');

  /// A field of an object. One in an object that is not there is not there.
  JsonField operator [](String key) => JsonField(_within(key), _object[key]);

  String _within(String key) => place.isEmpty ? key : '$place.$key';

  Map<Object?, Object?> get _object => switch (value) {
    null => const {},
    final Map<Object?, Object?> map => map,
    _ => fail('must be an object'),
  };

  /// The fields by name; none when this is not there.
  Map<String, JsonField> get entries => {
    for (final MapEntry(:key, :value) in _object.entries)
      '$key': JsonField(_within('$key'), value),
  };

  List<JsonField> get items => switch (value) {
    final List<Object?> list => [
      for (final (i, item) in list.indexed) JsonField('$place[$i]', item),
    ],
    _ => fail('must be a list'),
  };

  /// The items, of which there must be one.
  List<JsonField> get someItems =>
      items.isEmpty ? fail('must not be empty') : items;

  List<JsonField> get itemsOrNone => value == null ? const [] : items;

  T? orNull<T extends Object>(T Function(JsonField field) read) =>
      value == null ? null : read(this);

  String get text => switch (value) {
    final String text when text.isNotEmpty => text,
    _ => fail('must be a text'),
  };

  /// A text that one of [known] is called.
  String oneNamed(Map<String, Object> known, String kind) =>
      known.containsKey(text) ? text : fail('no $kind has this name');

  /// Whether this is there and true.
  bool get isTrue => switch (value) {
    null => false,
    final bool value => value,
    _ => fail('must be true or false'),
  };

  double get number => switch (value) {
    final num n when n.isFinite => n.toDouble(),
    _ => fail('must be a number'),
  };

  int get whole =>
      number % 1 == 0 ? number.toInt() : fail('must be a whole number');

  double get notBelow0 => number >= 0 ? number : fail('must be at least 0');

  double get above0 => number > 0 ? number : fail('must be above 0');

  double get share =>
      number >= 0 && number <= 1 ? number : fail('must be from 0 to 1');

  List<double> get numbers => [for (final item in items) item.number];

  Duration seconds({bool above = false}) {
    final time = above ? above0 : notBelow0;
    return Duration(
      microseconds: (time * Duration.microsecondsPerSecond).round(),
    );
  }

  T oneOf<T extends Object>(Map<String, T> known) =>
      known[value] ?? fail('must be ${known.keys.join(', ')}');
}
