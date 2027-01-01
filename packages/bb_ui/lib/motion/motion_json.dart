// Reads the JSON form of a motion, format version 1.

import 'dart:ui';

import 'package:flutter/physics.dart';

import 'json_field.dart';
import 'motion_data.dart';
import 'path_data.dart';

/// The version of the format this reads.
const _version = 1;

/// Reads [json]. Throws a [FormatException] that starts with the field at
/// fault: `parts[2].strokeWidth: must be above 0`.
MotionData motionFromJson(Map<String, Object?> json) =>
    motionReading(json).last!;

/// [motionFromJson] a piece at a time, for a page that has other things to do
/// in between: every step reads one outline, part, state, move, action or
/// loop and gives null, and the last gives what was read.
Iterable<MotionData?> motionReading(Map<String, Object?> json) sync* {
  final root = JsonField('', json);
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

  final outlines = <String, MotionOutline>{};
  for (final MapEntry(key: id, value: outline)
      in root['outlines'].entries.entries) {
    outlines[id] = _outline(outline);
    yield null;
  }
  final parts = <String, MotionPart>{};
  for (final part in root['parts'].items) {
    final id = part['id'].text;
    if (parts.containsKey(id)) part['id'].fail('is there twice');
    parts[id] = _part(part, outlines);
    yield null;
  }
  if (parts.isEmpty) root['parts'].fail('must not be empty');

  final chains = <String, MotionChain>{};
  for (final chain in root['chains'].itemsOrNone) {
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
    if (parts[id]!.outline != null) continue;
    if (!chains.values.any((chain) => chain.parts.contains(id))) continue;
    _pathData(root['parts'].items[i]['d'], PlainPath.new);
  }

  // The entries of a field, which must be named after parts or the like. A
  // text stands for what the entry of that name above has.
  Map<String, T> named<T extends Object>(
    JsonField field,
    Map<String, Object> known,
    String kind,
    T Function(JsonField entry) read,
  ) {
    final out = <String, T>{};
    for (final MapEntry(key: id, value: entry) in field.entries.entries) {
      if (!known.containsKey(id)) entry.fail('no $kind has this name');
      out[id] = entry.value is String
          ? out[entry.value] ?? entry.fail('no entry above has this name')
          : read(entry);
    }
    return out;
  }

  Map<String, T> ofParts<T extends Object>(
    JsonField field,
    T Function(JsonField entry) read,
  ) => named(field, parts, 'part', read);

  final lead = root['lead'].orNull((f) => f.oneNamed(parts, 'part'));
  // How close the leading part has to be.
  double near(JsonField field) =>
      lead == null ? field.fail('needs lead') : field.above0;

  MotionAction act(JsonField action, {bool loops = false}) => MotionAction(
    action['duration'].seconds(above: true),
    ofParts(action['parts'], (keys) => _keys(keys, _poseKey)),
    chains: loops
        ? named(
            action['chains'],
            chains,
            'chain',
            (keys) => _keys(keys, _bendKey),
          )
        : const {},
    near: loops ? null : action['near'].orNull(near),
  );

  final orders = {
    for (final MapEntry(key: name, value: order)
        in root['orders'].entries.entries)
      name: [for (final part in order.items) part.oneNamed(parts, 'part')],
  };
  for (final MapEntry(key: name, value: order) in orders.entries) {
    if (order.length != parts.length || order.toSet().length != parts.length) {
      root['orders'][name].fail('must have every part once');
    }
  }

  PartPaint paint(JsonField field) => PartPaint(
    width: field['strokeWidth'].orNull((f) => f.notBelow0),
    fill: field['fill'].orNull(_ownColor),
    pivot: field['pivot'].orNull(_point),
  );
  final states = <String, MotionState>{};
  for (final MapEntry(key: name, value: state)
      in root['states'].entries.entries) {
    states[name] = MotionState(
      shape: [
        for (final shape in state['shape'].itemsOrNone)
          outlines.values.any((o) => o.shapes.containsKey(shape.value))
              ? shape.text
              : shape.fail('no outline has this shape'),
      ],
      order: state['order'].orNull((f) => f.oneNamed(orders, 'order')),
      set: ofParts(state['set'], _pose),
      paint: ofParts(state['paint'], paint),
      spring: state['enter']['spring'].orNull(_spring),
      delays: ofParts(
        state['enter']['parts'],
        (part) => part['delay'].orNull((f) => f.seconds()) ?? Duration.zero,
      ),
    );
    yield null;
  }
  for (final MapEntry(key: name, value: state) in states.entries) {
    for (final MapEntry(key: id, value: paint) in state.paint.entries) {
      if (paint.fill != null && parts[id]!.fill?.channels == null) {
        root['states'][name]['paint'][id].fail(
          'can only change between fixed colours',
        );
      }
    }
  }
  final initial = root['initial'].text;
  if (!states.containsKey(initial)) {
    root['initial'].fail('no state is called "$initial"');
  }

  final transitions = <MotionTransition>[];
  for (final field in root['transitions'].itemsOrNone) {
    List<String> names(JsonField f) => [
      for (final state in f.items) state.oneNamed(states, 'state'),
    ];
    final stops = named(field['outlines'], outlines, 'outline', _stops);
    for (final MapEntry(key: id, value: list) in stops.entries) {
      for (final MotionStop(:shape) in list) {
        if (shape == null || outlines[id]!.shapes.containsKey(shape)) continue;
        field['outlines'][id].fail('$id has no shape $shape');
      }
    }
    transitions.add(
      MotionTransition(
        from: field['from'].orNull(names),
        to: field['to'].orNull(names),
        through: field['through'].orNull(
          (f) => [
            for (final passage in f.someItems)
              (
                state: passage['state'].oneNamed(states, 'state'),
                near: near(passage['near']),
              ),
          ],
        ),
        spring: field['spring'].orNull(_spring),
        order: field['order'].orNull(
          (f) => [
            for (final change in f.someItems)
              (
                at: change['at'].notBelow0,
                order: change['order'].orNull(
                  (f) => f.oneNamed(orders, 'order'),
                ),
              ),
          ],
        ),
        outlines: stops,
        parts: ofParts(field['parts'], _stops),
      ),
    );
    yield null;
  }

  final actions = <String, MotionAction>{};
  for (final MapEntry(key: name, value: action)
      in root['actions'].entries.entries) {
    actions[name] = act(action);
    yield null;
  }
  final loops = <String, MotionAction>{};
  for (final MapEntry(key: name, value: loop)
      in root['loops'].entries.entries) {
    loops[name] = act(loop, loops: true);
    yield null;
  }

  final stroke = root['stroke'];
  yield MotionData(
    name: root['name'].text,
    viewBox: box,
    cap: stroke['cap'].orNull((f) => f.oneOf(_caps)) ?? StrokeCap.round,
    join: stroke['join'].orNull((f) => f.oneOf(_joins)) ?? StrokeJoin.miter,
    miterLimit:
        stroke['miterLimit'].orNull((f) => f.above0) ?? MotionData.miter,
    spring: _spring(root['enter']['spring']),
    outlines: outlines,
    parts: parts,
    chains: chains,
    edges: [
      for (final edge in root['edges'].itemsOrNone)
        MotionEdge(
          y: edge['y'].number,
          over: edge['over'].orNull((f) => f.notBelow0) ?? 0,
          by: edge['by'].oneNamed(parts, 'part'),
          parts: [
            for (final part in edge['parts'].items)
              part.oneNamed(parts, 'part'),
          ],
        ),
    ],
    lead: lead,
    orders: orders,
    initial: initial,
    states: states,
    transitions: transitions,
    actions: actions,
    loops: loops,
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
void _pathData(JsonField d, Object Function(String d) read) {
  try {
    read(d.text);
  } on FormatException catch (e) {
    d.fail(e.message);
  }
}

Offset _point(JsonField f) => switch (f.numbers) {
  [final x, final y] => Offset(x, y),
  _ => f.fail('must be x and y'),
};

MotionOutline _outline(JsonField outline) {
  final open = outline['open'].isTrue;
  final shapes = <String, List<double>>{};
  for (final MapEntry(key: name, value: shape)
      in outline['shapes'].entries.entries) {
    final numbers = shape.numbers;
    if (numbers.length.isOdd || numbers.length < _fewestNumbers) {
      shape.fail('must be 2 or more points');
    }
    final count = shapes.values.firstOrNull?.length ?? numbers.length;
    if (numbers.length != count) {
      shape.fail('must have as many points as the first shape');
    }
    shapes[name] = numbers;
  }
  if (shapes.isEmpty) outline['shapes'].fail('must not be empty');
  final points = shapes.values.first.length ~/ 2;
  final breaks = <int>[];
  for (final start in outline['breaks'].itemsOrNone) {
    if (start.whole <= (breaks.lastOrNull ?? 0) || start.whole >= points) {
      start.fail('must be ascending points of the outline');
    }
    breaks.add(start.whole);
  }
  final curve = outline['curve'].isTrue;
  if (curve && (!open || breaks.isNotEmpty)) {
    outline['curve'].fail('needs an open outline without breaks');
  }
  return MotionOutline(shapes, open: open, curve: curve, breaks: breaks);
}

/// Two points.
const _fewestNumbers = 4;

MotionPart _part(JsonField part, Map<String, MotionOutline> outlines) {
  final d = part['d'];
  final name = part['outline'].orNull((f) => f.oneNamed(outlines, 'outline'));
  if ((name == null) == (d.value == null)) {
    part.fail('needs either d or outline');
  }
  if (name == null) _pathData(d, pathOf);
  final outline = outlines[name];
  final stroke = part['stroke'].orNull(_color);
  return MotionPart(
    outline == null ? d.text : '',
    fill: part['fill'].orNull(_color),
    stroke: stroke,
    width: stroke == null ? 0 : part['strokeWidth'].above0,
    pivot: part['pivot'].orNull(_point),
    outline: name,
    span: part['span'].orNull((f) {
      if (outline != null && outline.open && outline.breaks.isEmpty) {
        if ([for (final point in f.items) point.whole]
            case [final first, final last] when 0 <= first && first < last) {
          if (last < outline.shapes.values.first.length ~/ 2) {
            return (first, last);
          }
        }
      }
      return f.fail(
        'must be two ascending points of an open outline without breaks',
      );
    }),
    hideBelow: part['hideBelow'].orNull(
      (f) => outline == null ? f.fail('needs an outline') : f.above0,
    ),
    clip: [
      for (final id in part['clip'].itemsOrNone)
        if (outlines[id.oneNamed(outlines, 'outline')]!.open)
          id.fail('needs closed outlines')
        else
          id.text,
    ],
  );
}

List<MotionStop> _stops(JsonField field) {
  final stops = <MotionStop>[];
  for (final stop in field.someItems) {
    final at = stop['at'].notBelow0;
    if (stops.isNotEmpty && at < stops.last.at) {
      stop['at'].fail('must not be before the one above');
    }
    stops.add(
      MotionStop(
        at,
        shape: stop['shape'].orNull((f) => f.text),
        pose: _pose(stop, share: (f) => f.notBelow0),
        spring: stop['spring'].orNull(_spring),
        jump: stop['jump'].isTrue,
        settled: stop['settled'].isTrue,
      ),
    );
  }
  final MotionStop(:shape, :settled) = stops.last;
  if (settled) field.items.last['settled'].fail('the last stop always counts');
  if (shape != null) {
    field.items.last['shape'].fail('the last stop is the shape of the state');
  }
  return stops;
}

MotionChain _chain(JsonField chain, List<String> parts) {
  final line = [for (final point in chain['line'].items) _point(point)];
  if (line.length != MotionChain.linePoints) {
    chain['line'].fail('must have ${MotionChain.linePoints} points');
  }
  if (line.every((point) => point == line.first)) {
    chain['line'].fail('must not be a single point');
  }
  final joints = chain['joints'];
  if (joints.whole < 1) joints.fail('must be above 0');
  final ratio = chain['ratio'];
  if (ratio.above0 > 1) ratio.fail('must not be above 1');
  return MotionChain(
    parts: parts,
    joints: joints.whole,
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

PartColor _color(JsonField f) => switch (f.text) {
  'ink' => PartColor.ink,
  'accent' => PartColor.accent,
  _ => _ownColor(f, 'ink, accent or '),
};

PartColor _ownColor(JsonField f, [String others = '']) {
  if (!_hex.hasMatch(f.text)) f.fail('must be ${others}a colour like #1a2b3c');
  final rgb = int.parse(f.text.substring(1), radix: _radix);
  // The artwork's own colour.
  // ignore: bb_lints/no_raw_colors
  return PartColor.own(Color(_opaque | rgb));
}

SpringDescription _spring(JsonField f) => SpringDescription(
  mass: f['mass'].above0,
  stiffness: f['stiffness'].above0,
  damping: f['damping'].above0,
);

double _share(JsonField f) => f.share;

PartPose _pose(JsonField f, {double Function(JsonField f) share = _share}) {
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
    opacity: f['opacity'].orNull(share) ?? 1,
    drawn: f['drawn'].orNull(share) ?? 1,
  );
}

MotionKey _poseKey(JsonField key, double t, MotionEasing easing) =>
    MotionKey(t, _pose(key), easing);

BendKey _bendKey(JsonField key, double t, MotionEasing easing) =>
    BendKey(t, key['bend'].orNull((f) => f.number) ?? 0, easing);

List<K> _keys<K>(
  JsonField f,
  K Function(JsonField key, double t, MotionEasing easing) read,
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
