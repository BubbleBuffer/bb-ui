// Reads the JSON form of a motion, format version 1.

import 'package:flutter/widgets.dart';

import 'motion_data.dart';
import 'path_data.dart';

/// The version of the format this reads.
const _version = 1;

/// Reads [json]. Throws a [FormatException] that starts with the field at
/// fault: `parts[2].strokeWidth: must be above 0`.
MotionData motionFromJson(Map<String, Object?> json) {
  final root = _Field('', json);
  if (root['version'].value != _version) {
    root['version'].fail('must be $_version');
  }
  final viewBox = root['viewBox'];
  final Rect box;
  if (viewBox.numbers case [final x, final y, final w, final h]
      when w > 0 && h > 0) {
    box = Rect.fromLTWH(x, y, w, h);
  } else {
    viewBox.fail('must be x, y, a width and a height above 0');
  }

  final parts = <String, MotionPart>{};
  for (final part in root['parts'].items) {
    final id = part['id'].text;
    if (parts.containsKey(id)) part['id'].fail('is there twice');
    parts[id] = _part(part);
  }
  if (parts.isEmpty) root['parts'].fail('must not be empty');

  final chains = <String, MotionChain>{};
  for (final chain in root['chains'].orNull((f) => f.items) ?? <_Field>[]) {
    final id = chain['id'].text;
    if (chains.containsKey(id)) chain['id'].fail('is there twice');
    final hung = chain['parts'].items;
    for (final part in hung) {
      if (!parts.containsKey(part.text)) part.fail('no part has this name');
      if (chains.values.any((other) => other.parts.contains(part.text))) {
        part.fail('is on another chain');
      }
    }
    chains[id] = _chain(chain, [for (final part in hung) part.text]);
  }
  for (final (i, id) in parts.keys.indexed) {
    if (!chains.values.any((chain) => chain.parts.contains(id))) continue;
    _pathData(root['parts'].items[i]['d'], PlainPath.new);
  }

  // The entries of a field, which must be named after parts or chains.
  Map<String, _Field> named(
    _Field field,
    Map<String, Object> known,
    String kind,
  ) {
    final entries = field.entries;
    for (final MapEntry(key: id, value: entry) in entries.entries) {
      if (!known.containsKey(id)) entry.fail('no $kind has this name');
    }
    return entries;
  }

  Map<String, _Field> ofParts(_Field field) => named(field, parts, 'part');

  Map<String, MotionAction> actions(_Field field, {bool loops = false}) => {
    for (final MapEntry(key: name, value: action) in field.entries.entries)
      name: MotionAction(
        action['duration'].seconds(above: true),
        {
          for (final MapEntry(key: id, value: keys) in ofParts(
            action['parts'],
          ).entries)
            id: _keys(keys, _poseKey),
        },
        {
          if (loops)
            for (final MapEntry(key: id, value: keys) in named(
              action['chains'],
              chains,
              'chain',
            ).entries)
              id: _keys(keys, _bendKey),
        },
      ),
  };

  final states = {
    for (final MapEntry(key: name, value: state)
        in root['states'].entries.entries)
      name: MotionState(
        set: {
          for (final MapEntry(key: id, value: pose) in ofParts(
            state['set'],
          ).entries)
            id: _pose(pose),
        },
        spring: state['enter']['spring'].orNull(_spring),
        delays: {
          for (final MapEntry(key: id, value: part) in ofParts(
            state['enter']['parts'],
          ).entries)
            id: part['delay'].orNull((f) => f.seconds()) ?? Duration.zero,
        },
      ),
  };
  final initial = root['initial'].text;
  if (!states.containsKey(initial)) {
    root['initial'].fail('no state is called "$initial"');
  }

  final stroke = root['stroke'];
  return MotionData(
    name: root['name'].text,
    viewBox: box,
    cap: stroke['cap'].orNull((f) => f.oneOf(_caps)) ?? StrokeCap.round,
    join: stroke['join'].orNull((f) => f.oneOf(_joins)) ?? StrokeJoin.miter,
    miterLimit:
        stroke['miterLimit'].orNull((f) => f.above0) ?? MotionData.miter,
    spring: _spring(root['enter']['spring']),
    parts: parts,
    chains: chains,
    initial: initial,
    states: states,
    actions: actions(root['actions']),
    loops: actions(root['loops'], loops: true),
  );
}

const _caps = {
  'butt': StrokeCap.butt,
  'round': StrokeCap.round,
  'square': StrokeCap.square,
};
const _joins = {
  'miter': StrokeJoin.miter,
  'round': StrokeJoin.round,
  'bevel': StrokeJoin.bevel,
};
const _easings = {
  'linear': MotionEasing.linear,
  'ease-in': MotionEasing.easeIn,
  'ease-out': MotionEasing.easeOut,
  'ease-in-out': MotionEasing.easeInOut,
};

/// Fails at [d] with what [read] has against it.
void _pathData(_Field d, Object Function(String d) read) {
  try {
    read(d.text);
  } on FormatException catch (e) {
    d.fail(e.message);
  }
}

Offset _point(_Field f) => switch (f.numbers) {
  [final x, final y] => Offset(x, y),
  _ => f.fail('must be x and y'),
};

MotionPart _part(_Field part) {
  final d = part['d'];
  _pathData(d, pathOf);
  final stroke = part['stroke'].orNull(_color);
  return MotionPart(
    d.text,
    fill: part['fill'].orNull(_color),
    stroke: stroke,
    width: stroke == null ? 0 : part['strokeWidth'].above0,
    pivot: part['pivot'].orNull(_point),
  );
}

MotionChain _chain(_Field chain, List<String> parts) {
  final line = [for (final point in chain['line'].items) _point(point)];
  if (line.length != MotionChain.linePoints) {
    chain['line'].fail('must have ${MotionChain.linePoints} points');
  }
  if (line.every((point) => point == line.first)) {
    chain['line'].fail('must not be a single point');
  }
  final joints = chain['joints'];
  if (joints.above0 % 1 != 0) joints.fail('must be a whole number');
  final ratio = chain['ratio'];
  if (ratio.above0 > 1) ratio.fail('must not be above 1');
  return MotionChain(
    parts: parts,
    joints: joints.number.toInt(),
    line: line,
    stiffness: chain['stiffness'].above0,
    ratio: ratio.number,
    kick: chain['kick'].above0,
    limit: chain['limit'].above0,
  );
}

final _hex = RegExp(r'^#[0-9a-fA-F]{6}$');
const _radix = 16;
const _opaque = 0xFF000000;

PartColor _color(_Field f) => switch (f.text) {
  'ink' => PartColor.ink,
  'accent' => PartColor.accent,
  // The artwork's own colour.
  final hex when _hex.hasMatch(hex) => PartColor.own(
    // ignore: bb_lints/no_raw_colors
    Color(_opaque | int.parse(hex.substring(1), radix: _radix)),
  ),
  _ => f.fail('must be ink, accent or a colour like #1a2b3c'),
};

SpringDescription _spring(_Field f) => SpringDescription(
  mass: f['mass'].above0,
  stiffness: f['stiffness'].above0,
  damping: f['damping'].above0,
);

PartPose _pose(_Field f) {
  final scale = f['scale'];
  final (x, y) = switch (scale.value) {
    null => (1.0, 1.0),
    num() => (scale.number, scale.number),
    _ => switch (scale.numbers) {
      [final x, final y] => (x, y),
      _ => scale.fail('must be a number, or one for x and one for y'),
    },
  };
  return PartPose(
    x: f['x'].orNull((f) => f.number) ?? 0,
    y: f['y'].orNull((f) => f.number) ?? 0,
    rotate: f['rotate'].orNull((f) => f.number) ?? 0,
    scaleX: x,
    scaleY: y,
    opacity: f['opacity'].orNull((f) => f.share) ?? 1,
    drawn: f['drawn'].orNull((f) => f.share) ?? 1,
  );
}

MotionKey _poseKey(_Field key, double t, MotionEasing easing) =>
    MotionKey(t, _pose(key), easing);

BendKey _bendKey(_Field key, double t, MotionEasing easing) =>
    BendKey(t, key['bend'].orNull((f) => f.number) ?? 0, easing);

List<K> _keys<K>(
  _Field f,
  K Function(_Field key, double t, MotionEasing easing) read,
) {
  final items = f.items;
  if (items.length < 2) f.fail('must have two keys or more');
  final keys = <K>[];
  var last = 0.0;
  for (final key in items) {
    final t = key['t'];
    if (keys.isEmpty) {
      if (t.number != 0) t.fail('must be 0 in the first key');
    } else if (t.number <= last) {
      t.fail('must be above that of the key before');
    }
    last = t.number;
    final easing = key['easing'].orNull((f) => f.oneOf(_easings));
    keys.add(read(key, last, easing ?? MotionEasing.easeInOut));
  }
  if (last != 1) items.last['t'].fail('must be 1 in the last key');
  return keys;
}

/// A value and where it is, so that what is wrong can be found.
class _Field {
  const _Field(this.place, this.value);
  final String place;
  final Object? value;

  Never fail(String what) => throw FormatException('$place: $what');

  /// A field of an object. One in an object that is not there is not there.
  _Field operator [](String key) => _Field(_within(key), _object[key]);

  String _within(String key) => place.isEmpty ? key : '$place.$key';

  Map<Object?, Object?> get _object => switch (value) {
    null => const {},
    final Map<Object?, Object?> map => map,
    _ => fail('must be an object'),
  };

  /// The fields by name; none when this is not there.
  Map<String, _Field> get entries => {
    for (final MapEntry(:key, :value) in _object.entries)
      '$key': _Field(_within('$key'), value),
  };

  List<_Field> get items => switch (value) {
    final List<Object?> list => [
      for (final (i, item) in list.indexed) _Field('$place[$i]', item),
    ],
    _ => fail('must be a list'),
  };

  T? orNull<T extends Object>(T Function(_Field field) read) =>
      value == null ? null : read(this);

  String get text => switch (value) {
    final String text when text.isNotEmpty => text,
    _ => fail('must be a text'),
  };

  double get number => switch (value) {
    final num n when n.isFinite => n.toDouble(),
    _ => fail('must be a number'),
  };

  double get above0 => number > 0 ? number : fail('must be above 0');

  double get share =>
      number >= 0 && number <= 1 ? number : fail('must be from 0 to 1');

  List<double> get numbers => [for (final item in items) item.number];

  Duration seconds({bool above = false}) {
    final time = above ? above0 : number;
    if (time < 0) fail('must not be below 0');
    return Duration(
      microseconds: (time * Duration.microsecondsPerSecond).round(),
    );
  }

  T oneOf<T extends Object>(Map<String, T> known) =>
      known[value] ?? fail('must be ${known.keys.join(', ')}');
}
