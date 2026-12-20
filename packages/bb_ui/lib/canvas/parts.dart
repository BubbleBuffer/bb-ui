// How a custom-painted widget describes its parts to tools. A canvas paints
// handles and shapes itself and hit-tests them itself, so the semantics tree
// knows nothing of them; BbParts adds one described node per part.

import 'package:flutter/widgets.dart';

/// One part of a custom-painted widget: a handle, a shape, a cell.
class BbPart {
  const BbPart({
    required this.identifier,
    required this.label,
    required this.rect,
    this.value,
    this.tapPoint,
  });

  /// The stable id tools address the part by (`bb tap '#handle-1'`). Keep it
  /// the same across rebuilds for the same part.
  final String identifier;

  /// What a person would call the part.
  final String label;

  /// Where the part is, in the local coordinates of the [BbParts] child.
  final Rect rect;

  /// The part's state as text (a position, a size), if it has one.
  final String? value;

  /// Where `bb tap` presses the part, in the same coordinates as [rect];
  /// the centre of [rect] when null. For concave shapes whose centre lies
  /// outside the shape.
  final Offset? tapPoint;
}

/// Describes the [parts] of [child], a custom painter or any widget that
/// paints and hit-tests its own content, as semantics nodes: tools that read
/// the semantics tree (assistive technology, `bb_agent`) then see each part
/// with its identifier, label, value and bounds. Adds nothing to painting,
/// layout or hit testing.
///
/// ```dart
/// BbParts(
///   parts: [
///     for (final h in handles)
///       BbPart(identifier: 'handle-${h.id}', label: h.name, rect: h.bounds),
///   ],
///   child: CustomPaint(painter: EditorPainter(handles), ...),
/// )
/// ```
class BbParts extends StatelessWidget {
  const BbParts({super.key, required this.parts, required this.child});

  final List<BbPart> parts;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    clipBehavior: Clip.none,
    children: [
      child,
      for (final p in parts)
        Positioned.fromRect(
          key: ValueKey('bb-part-${p.identifier}'),
          rect: p.rect,
          child: IgnorePointer(
            child: Semantics(
              container: true,
              identifier: p.identifier,
              label: p.label,
              value: p.value,
              child: const SizedBox.expand(),
            ),
          ),
        ),
    ],
  );
}
