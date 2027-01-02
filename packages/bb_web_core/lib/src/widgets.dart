// Flutter's layout widgets as boxes of CSS flexbox. A plain box is a column
// whose children stretch across it, like a block.
import 'dart:async';
import 'dart:math' as math;

import 'animation.dart';
import 'route_dom_vm.dart'
    if (dart.library.js_interop) 'route_dom_web.dart'
    as dom;
import 'scroll_behavior.dart';
import 'canvas.dart';
import 'draw.dart';
import 'env.dart';
import 'events_vm.dart' if (dart.library.js_interop) 'events_web.dart';
import 'text.dart';
import 'foundation.dart';
import 'gestures.dart';
import 'notifications.dart';
import 'shortcuts.dart';
import 'pointer.dart';
import 'framework.dart';
import 'node.dart';
import 'painting.dart';
import 'path.dart';
import 'tight.dart';
import 'ui.dart';
import 'window.dart';
import 'window_vm.dart'
    if (dart.library.js_interop) 'window_web.dart'
    show SizeWatch;

enum Axis { horizontal, vertical }

enum MainAxisAlignment {
  start,
  end,
  center,
  spaceBetween,
  spaceAround,
  spaceEvenly,
}

enum CrossAxisAlignment { start, end, center, stretch, baseline }

enum MainAxisSize { min, max }

enum VerticalDirection { up, down }

enum FlexFit { tight, loose }

enum WrapAlignment {
  start,
  end,
  center,
  spaceBetween,
  spaceAround,
  spaceEvenly,
}

enum WrapCrossAlignment { start, end, center }

const _justify = [
  'flex-start',
  'flex-end',
  'center',
  'space-between',
  'space-around',
  'space-evenly',
];

typedef IndexedWidgetBuilder = Widget Function(BuildContext context, int index);

typedef WidgetBuilder = Widget Function(BuildContext context);

/// Hidden with its room kept, and then out of reach of the keyboard and of a
/// screen reader, or not there at all.
class Visibility extends StatelessWidget {
  const Visibility({
    super.key,
    required this.child,
    this.visible = true,
    this.maintainSize = false,
    this.maintainState = false,
    this.maintainAnimation = false,
  });
  final Widget child;
  final bool visible, maintainSize, maintainState, maintainAnimation;
  @override
  Widget build(BuildContext context) {
    if (!maintainSize) return visible ? child : const SizedBox.shrink();
    return Dom(css: {if (!visible) 'visibility': 'hidden'}, children: [child]);
  }
}

class ExcludeFocus extends StatelessWidget {
  const ExcludeFocus({super.key, this.excluding = true, required this.child});
  final bool excluding;
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Merge(attrs: {if (excluding) 'inert': ''}, child: child);
}

/// The one view of a page.
abstract final class View {
  static Object of(BuildContext context) => const Object();
}

abstract final class SemanticsService {
  static void sendAnnouncement(
    Object view,
    String message,
    TextDirection direction,
  ) => announce(message);
}

class Builder extends StatelessWidget {
  const Builder({super.key, required this.builder});
  final Widget Function(BuildContext context) builder;
  @override
  Widget build(BuildContext context) => builder(context);
}

class StatefulBuilder extends StatefulWidget {
  const StatefulBuilder({super.key, required this.builder});
  final Widget Function(BuildContext context, void Function(VoidCallback))
  builder;
  @override
  State<StatefulBuilder> createState() => _StatefulBuilderState();
}

class _StatefulBuilderState extends State<StatefulBuilder> {
  @override
  Widget build(BuildContext context) => widget.builder(context, setState);
}

class KeyedSubtree extends StatelessWidget {
  const KeyedSubtree({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => switch (key) {
    final StyledKey key => _Styled(css: key.css, child: child),
    _ => child,
  };
}

/// The style of a [StyledKey] on its child, which needs a box for it: an anchor
/// on a `display: contents` element holds nothing.
class _Styled extends Merge {
  const _Styled({required super.css, required super.child});
  @override
  (Map<String, String>, Css) over(VNode node) => (
    attrs,
    css.isNotEmpty && node.css['display'] == 'contents'
        ? {...css, 'display': 'grid'}
        : css,
  );
}

/// A key that styles the child it is put on: for a web part, which hands keys
/// to a builder and never sees what they end up on. Equal by [value] alone.
class StyledKey extends ValueKey<Object> {
  const StyledKey(super.value, this.css);
  final Css css;
  @override
  bool operator ==(Object other) => other is StyledKey && other.value == value;
  @override
  int get hashCode => value.hashCode;
}

/// A widget with a child that only changes what Flutter's pipeline does.
class _Same extends StatelessWidget {
  const _Same({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

class RepaintBoundary extends _Same {
  const RepaintBoundary({super.key, required super.child});
}

class FocusTraversalGroup extends _Same {
  const FocusTraversalGroup({super.key, Object? policy, required super.child});
}

class TapRegion extends _Same {
  const TapRegion({super.key, required super.child});
}

class Padding extends StatelessWidget {
  const Padding({super.key, required this.padding, this.child});
  final EdgeInsetsGeometry padding;
  final Widget? child;
  @override
  bool looksAs(Widget old) =>
      old is Padding &&
      old.padding == padding &&
      Widget.looksTheSame(child, old.child);
  @override
  Widget build(BuildContext context) {
    final css = padding.resolve(TextDirection.ltr).css;
    // A box given more height than its content passes it on.
    return Dom(
      css: {'padding': ?css},
      attrs: const {'data-tight': ''},
      children: [?child],
    );
  }
}

class Align extends StatelessWidget {
  const Align({
    super.key,
    this.alignment = Alignment.center,
    this.widthFactor,
    this.heightFactor,
    this.child,
  });
  final AlignmentGeometry alignment;
  final double? widthFactor, heightFactor;
  final Widget? child;
  @override
  Widget build(BuildContext context) {
    final at = alignment.resolve(TextDirection.ltr);
    return Dom(
      fill: widthFactor == null,
      passes: false,
      loose: true,
      attrs: const {'data-offer': ''},
      css: {
        'align-items': Alignment.flex(at.x),
        'justify-content': Alignment.flex(at.y),
      },
      children: [?child],
    );
  }
}

class Center extends Align {
  const Center({super.key, super.widthFactor, super.heightFactor, super.child});
}

class SizedBox extends StatelessWidget {
  const SizedBox({super.key, this.width, this.height, this.child});
  const SizedBox.shrink({super.key, this.child}) : width = 0, height = 0;
  const SizedBox.expand({super.key, this.child})
    : width = double.infinity,
      height = double.infinity;
  SizedBox.square({super.key, double? dimension, this.child})
    : width = dimension,
      height = dimension;
  SizedBox.fromSize({super.key, Size? size, this.child})
    : width = size?.width,
      height = size?.height;
  final double? width, height;
  final Widget? child;
  @override
  bool looksAs(Widget old) =>
      old is SizedBox &&
      old.width == width &&
      old.height == height &&
      Widget.looksTheSame(child, old.child);
  @override
  Widget build(BuildContext context) => _Constrained(
    BoxConstraints.tightFor(width: width, height: height),
    child,
    shrink: false,
  );
}

class ConstrainedBox extends StatelessWidget {
  const ConstrainedBox({super.key, required this.constraints, this.child});
  final BoxConstraints constraints;
  final Widget? child;
  @override
  Widget build(BuildContext context) => _Constrained(constraints, child);
}

class _Constrained extends StatelessWidget {
  const _Constrained(this.constraints, this.child, {this.shrink = true});
  final BoxConstraints constraints;
  final Widget? child;
  final bool shrink;
  @override
  Widget build(BuildContext context) {
    final css = constraints.css;
    final tightHeight =
        css.containsKey('height') || css.containsKey('min-height');
    return Dom(
      fill: css['width'] == '100%',
      // One of all the height there is takes it in a column that shares it out.
      tall: css['height'] == '100%',
      passes: !css.containsKey('width'),
      // A box of a set size does not give way to its neighbours.
      css: {
        ...css,
        if (css.containsKey('width') || css.containsKey('height'))
          'flex-shrink': '0',
      },
      attrs: {if (tightHeight) 'data-tight': ''},
      children: [?child],
    );
  }
}

class ColoredBox extends StatelessWidget {
  const ColoredBox({super.key, required this.color, this.child});
  final Color color;
  final Widget? child;
  @override
  // As in Flutter, a box held to a height holds its child to it.
  Widget build(BuildContext context) => Dom(
    css: {'background-color': color.css},
    attrs: const {'data-tight': ''},
    children: [?child],
  );
}

class DecoratedBox extends StatelessWidget {
  const DecoratedBox({
    super.key,
    required this.decoration,
    this.position = DecorationPosition.background,
    this.child,
  });
  final DecorationPosition position;
  final Decoration decoration;
  final Widget? child;
  @override
  Widget build(BuildContext context) {
    // In front of the child: a box of the same size over it, which a pointer
    // goes through.
    if (position == DecorationPosition.foreground) {
      return Dom(
        css: const {'position': 'relative'},
        attrs: const {'data-tight': ''},
        children: [
          ?child,
          Dom(
            css: const {
              'position': 'absolute',
              'inset': '0',
              'pointer-events': 'none',
            },
            attrs: const {'data-tight': ''},
            children: [DecoratedBox(decoration: decoration)],
          ),
        ],
      );
    }
    final part = partFor(decoration);
    if (part != null) {
      return (part as Widget Function(BuildContext, Object, Widget?))(
        context,
        decoration,
        child,
      );
    }
    final d = decoration;
    if (d is! BoxDecoration)
      throw UnsupportedError('Unsupported decoration: ${d.runtimeType}');
    return Dom(css: d.css, attrs: const {'data-tight': ''}, children: [?child]);
  }
}

class Container extends StatelessWidget {
  Container({
    super.key,
    this.alignment,
    this.padding,
    this.color,
    this.decoration,
    this.foregroundDecoration,
    double? width,
    double? height,
    BoxConstraints? constraints,
    this.margin,
    this.transform,
    this.child,
    this.clipBehavior = Clip.none,
  }) : constraints = width != null || height != null
           ? BoxConstraints(
               minWidth: width ?? constraints?.minWidth ?? 0,
               maxWidth: width ?? constraints?.maxWidth ?? double.infinity,
               minHeight: height ?? constraints?.minHeight ?? 0,
               maxHeight: height ?? constraints?.maxHeight ?? double.infinity,
             )
           : constraints;
  final AlignmentGeometry? alignment;
  final EdgeInsetsGeometry? padding, margin;
  final Color? color;
  final Decoration? decoration, foregroundDecoration;
  final BoxConstraints? constraints;
  final Matrix4? transform;
  final Widget? child;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    if (foregroundDecoration != null)
      throw UnsupportedError('Container.foregroundDecoration');
    var inner = child;
    if (alignment != null) inner = Align(alignment: alignment!, child: inner);
    // With nothing in it and no width of its own it takes what it is offered.
    if (inner == null &&
        (constraints?.maxWidth ?? double.infinity) == double.infinity)
      inner = const Dom(fill: true);
    final inset =
        decoration?.padding.resolve(TextDirection.ltr) ?? EdgeInsets.zero;
    final space =
        inset + (padding?.resolve(TextDirection.ltr) ?? EdgeInsets.zero);
    if (space.css != null) inner = Padding(padding: space, child: inner);
    if (color != null) inner = ColoredBox(color: color!, child: inner);
    if (decoration != null)
      inner = DecoratedBox(decoration: decoration!, child: inner);
    if (constraints != null) inner = _Constrained(constraints!, inner);
    if (margin != null) inner = Padding(padding: margin!, child: inner);
    if (transform != null)
      inner = Merge(
        css: {'transform': transform!.css},
        child: inner ?? const Dom(),
      );
    return inner ?? const Dom();
  }
}

/// A container whose changes CSS eases.
class AnimatedContainer extends StatelessWidget {
  const AnimatedContainer({
    super.key,
    required this.duration,
    this.curve = Curves.linear,
    this.alignment,
    this.padding,
    this.color,
    this.decoration,
    this.width,
    this.height,
    this.constraints,
    this.margin,
    this.transform,
    this.child,
  });
  final Duration duration;
  final Curve curve;
  final AlignmentGeometry? alignment;
  final EdgeInsetsGeometry? padding, margin;
  final Color? color;
  final Decoration? decoration;
  final double? width, height;
  final BoxConstraints? constraints;
  final Matrix4? transform;
  final Widget? child;
  @override
  Widget build(BuildContext context) => Eased(
    duration: duration,
    curve: curve,
    child: Container(
      alignment: alignment,
      padding: padding,
      color: color,
      decoration: decoration,
      width: width,
      height: height,
      constraints: constraints,
      margin: margin,
      transform: transform,
      child: child,
    ),
  );
}

/// Eases the changes of colour and place of [child] and what is in it.
class Eased extends StatelessWidget {
  const Eased({
    super.key,
    required this.duration,
    this.curve = Curves.ease,
    required this.child,
  });
  final Duration duration;
  final Curve curve;
  final Widget child;
  @override
  Widget build(BuildContext context) => Merge(
    attrs: const {'data-eased': ''},
    css: {'--ease': '${duration.inMilliseconds}ms ${curve.css}'},
    child: child,
  );
}

class Tween<T extends Object?> extends Animatable<T> {
  Tween({this.begin, this.end});
  T? begin, end;
  T lerp(double t) => switch (begin) {
    final Offset from => Offset.lerp(from, end as Offset?, t) as T,
    final double from => lerpDouble(from, end as double?, t) as T,
    _ => throw UnsupportedError('Tween of a ${begin.runtimeType}'),
  };
  @override
  T transform(double t) => t == 0
      ? begin as T
      : t == 1
      ? end as T
      : lerp(t);
  Animation<T> animate(Animation<double> parent) => parent.drive(this);
}

class ColorTween extends Tween<Color?> {
  ColorTween({super.begin, super.end});
  @override
  Color? lerp(double t) => Color.lerp(begin, end, t);
}

/// Built at its end value; CSS eases from one build to the next.
class TweenAnimationBuilder<T extends Object?> extends StatefulWidget {
  const TweenAnimationBuilder({
    super.key,
    required this.tween,
    required this.duration,
    this.curve = Curves.linear,
    required this.builder,
    this.child,
    this.onEnd,
  });
  final Tween<T> tween;
  final Duration duration;
  final Curve curve;
  final Widget Function(BuildContext context, T value, Widget? child) builder;
  final Widget? child;
  final VoidCallback? onEnd;
  @override
  State<TweenAnimationBuilder<T>> createState() => _TweenAnimationState<T>();
}

class _TweenAnimationState<T extends Object?>
    extends State<TweenAnimationBuilder<T>> {
  Timer? _end;

  /// Says [TweenAnimationBuilder.onEnd] once a change that begins now is over.
  void _began() {
    _end?.cancel();
    void wait() => _end = Timer(widget.duration, () => widget.onEnd?.call());
    // Where the page is written nothing runs: it only hears that this moves.
    retained ? wait() : nextFrame((_) {});
  }

  @override
  void initState() {
    super.initState();
    final tween = widget.tween;
    if (widget.onEnd != null && tween.begin != null && tween.begin != tween.end)
      _began();
  }

  @override
  void didUpdateWidget(TweenAnimationBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onEnd != null && widget.tween.end != oldWidget.tween.end)
      _began();
  }

  @override
  void dispose() {
    _end?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Eased(
    duration: widget.duration,
    curve: widget.curve,
    child: widget.builder(context, widget.tween.end as T, widget.child),
  );
}

class Opacity extends StatelessWidget {
  const Opacity({
    super.key,
    required this.opacity,
    this.alwaysIncludeSemantics = false,
    this.child,
  });

  /// What is see-through is read in a web page as it is.
  final bool alwaysIncludeSemantics;
  final double opacity;
  final Widget? child;
  @override
  Widget build(BuildContext context) => Dom(
    css: {if (opacity != 1) 'opacity': cssNum(opacity)},
    children: [?child],
  );
}

class IgnorePointer extends StatelessWidget {
  const IgnorePointer({super.key, this.ignoring = true, this.child});
  final bool ignoring;
  final Widget? child;
  @override
  Widget build(BuildContext context) => Merge(
    css: {if (ignoring) 'pointer-events': 'none'},
    child: child ?? const Dom(),
  );
}

class TickerModeData {
  const TickerModeData({this.enabled = true});
  final bool enabled;
}

class _AlwaysOn extends ValueListenable<TickerModeData> {
  const _AlwaysOn();
  @override
  TickerModeData get value => const TickerModeData();
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
}

/// The browser stops the frames of a page that cannot be seen by itself.
abstract final class TickerMode {
  static ValueListenable<TickerModeData> getValuesNotifier(
    BuildContext context,
  ) => const _AlwaysOn();
}

class Transform extends StatelessWidget {
  const Transform.translate({super.key, required this.offset, this.child})
    : scaleX = 1,
      scaleY = 1;
  const Transform.scale({
    super.key,
    double? scale,
    double? scaleX,
    double? scaleY,
    this.child,
  }) : offset = Offset.zero,
       scaleX = scaleX ?? scale ?? 1,
       scaleY = scaleY ?? scale ?? 1;
  final Offset offset;
  final double scaleX, scaleY;
  final Widget? child;
  @override
  Widget build(BuildContext context) => Dom(
    attrs: {
      if (offset != Offset.zero)
        'data-shift': '${cssNum(offset.dx)} ${cssNum(offset.dy)}',
    },
    css: {
      if (offset != Offset.zero)
        'transform': 'translate(${px(offset.dx)},${px(offset.dy)})',
      if (scaleX != 1 || scaleY != 1)
        'transform': 'scale(${cssNum(scaleX)},${cssNum(scaleY)})',
    },
    children: [?child],
  );
}

class Flex extends StatelessWidget {
  const Flex({
    super.key,
    required this.direction,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.mainAxisSize = MainAxisSize.max,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.textDirection,
    this.verticalDirection = VerticalDirection.down,
    this.textBaseline,
    this.spacing = 0,
    this.children = const [],
  });
  final Axis direction;
  final MainAxisAlignment mainAxisAlignment;
  final MainAxisSize mainAxisSize;
  final CrossAxisAlignment crossAxisAlignment;
  final TextDirection? textDirection;
  final VerticalDirection verticalDirection;
  final TextBaseline? textBaseline;
  final double spacing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final row = direction == Axis.horizontal;
    final stretch = crossAxisAlignment == CrossAxisAlignment.stretch;
    return Dom(
      fill: row ? mainAxisSize == MainAxisSize.max : stretch,
      loose: !row && !stretch,
      // A column that shares out its height has to be given all of it.
      tall:
          !row &&
          mainAxisSize == MainAxisSize.max &&
          children.any(
            (c) => c is Spacer || c is Flexible && c.fit == FlexFit.tight,
          ),
      attrs: {'data-flex': row ? 'row' : 'column'},
      css: {
        'flex-direction': row ? 'row' : 'column',
        'align-items': switch (crossAxisAlignment) {
          CrossAxisAlignment.start => 'flex-start',
          CrossAxisAlignment.end => 'flex-end',
          CrossAxisAlignment.center => 'center',
          CrossAxisAlignment.stretch => 'stretch',
          CrossAxisAlignment.baseline => 'baseline',
        },
        if (mainAxisAlignment != MainAxisAlignment.start)
          'justify-content': _justify[mainAxisAlignment.index],
        if (spacing != 0) 'gap': px(spacing),
        if (!row && stretch && _shares) ...{
          'display': 'grid',
          'grid-template-columns': 'minmax(0,1fr)',
          '>[data-gap]|height': 'var(--gap)',
          'grid-template-rows': [
            for (final c in children)
              c is Flexible ? 'minmax(0,max-content)' : 'max-content',
          ].join(' '),
        },
      },
      children: children,
    );
  }

  /// Whether this is a column as high as its children, several of which give
  /// way alike. A flex box would take from all of them by their height; here,
  /// as in Flutter, one that fits in its share keeps its height, and what it
  /// leaves goes to the others.
  bool get _shares =>
      mainAxisSize == MainAxisSize.min &&
      !children.any(
        (c) =>
            c is Spacer ||
            c is Flexible && (c.fit == FlexFit.tight || c.flex != 1),
      ) &&
      children.whereType<Flexible>().length > 1;
}

class Row extends Flex {
  const Row({
    super.key,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.textBaseline,
    super.spacing,
    super.children,
  }) : super(direction: Axis.horizontal);
}

class Column extends Flex {
  const Column({
    super.key,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.textBaseline,
    super.spacing,
    super.children,
  }) : super(direction: Axis.vertical);
}

class Flexible extends StatelessWidget {
  const Flexible({
    super.key,
    this.flex = 1,
    this.fit = FlexFit.loose,
    required this.child,
  });
  final int flex;
  final FlexFit fit;
  final Widget child;
  @override
  Widget build(BuildContext context) => Dom(
    fill: fit == FlexFit.tight && flex > 0,
    css: {
      'flex': flex == 0
          ? 'none'
          : fit == FlexFit.tight
          ? '$flex 1 0'
          : '0 $flex auto',
    },
    attrs: {if (fit == FlexFit.tight) 'data-tight': ''},
    // A loose child that takes what it is offered takes the room that is left.
    filled: fit == FlexFit.loose && flex > 0 ? {'flex': '$flex 1 0'} : null,
    children: [child],
  );
}

class Expanded extends Flexible {
  const Expanded({super.key, super.flex, required super.child})
    : super(fit: FlexFit.tight);
}

class Spacer extends StatelessWidget {
  const Spacer({super.key, this.flex = 1});
  final int flex;
  @override
  Widget build(BuildContext context) =>
      Expanded(flex: flex, child: const SizedBox.shrink());
}

class Wrap extends StatelessWidget {
  const Wrap({
    super.key,
    this.direction = Axis.horizontal,
    this.alignment = WrapAlignment.start,
    this.spacing = 0,
    this.runAlignment = WrapAlignment.start,
    this.runSpacing = 0,
    this.crossAxisAlignment = WrapCrossAlignment.start,
    this.textDirection,
    this.children = const [],
  });
  final Axis direction;
  final WrapAlignment alignment, runAlignment;
  final double spacing, runSpacing;
  final WrapCrossAlignment crossAxisAlignment;
  final TextDirection? textDirection;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (direction != Axis.horizontal)
      throw UnsupportedError('Wrap in a column');
    return Dom(
      // Spreading lines out takes the whole width.
      fill: alignment != WrapAlignment.start,
      passes: false,
      css: {
        'flex-direction': 'row',
        'flex-wrap': 'wrap',
        'align-content': _justify[runAlignment.index],
        'align-items': const [
          'flex-start',
          'flex-end',
          'center',
        ][crossAxisAlignment.index],
        if (alignment != WrapAlignment.start)
          'justify-content': _justify[alignment.index],
        if (spacing != 0) 'column-gap': px(spacing),
        if (runSpacing != 0) 'row-gap': px(runSpacing),
      },
      children: children,
    );
  }
}

enum StackFit { loose, expand, passthrough }

/// Children over each other in one grid cell; positioned ones absolute.
class Stack extends StatelessWidget {
  const Stack({
    super.key,
    this.alignment = AlignmentDirectional.topStart,
    this.fit = StackFit.loose,
    this.clipBehavior = Clip.hardEdge,
    this.children = const [],
  });
  final AlignmentGeometry alignment;
  final StackFit fit;
  final Clip clipBehavior;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final at = alignment.resolve(TextDirection.ltr);
    return Dom(
      // A loose child that takes the width it is offered takes the stack's.
      loose: fit == StackFit.loose,
      css: {
        'position': 'relative',
        'display': 'grid',
        'grid-template-columns': 'minmax(0,1fr)',
        if (fit == StackFit.loose) 'align-items': Alignment.flex(at.y),
        if (fit == StackFit.loose) 'justify-items': Alignment.flex(at.x),
        if (clipBehavior != Clip.none) 'overflow': 'clip',
      },
      attrs: const {'data-stack': ''},
      children: children,
    );
  }
}

class Positioned extends StatelessWidget {
  const Positioned({
    super.key,
    this.left,
    this.top,
    this.right,
    this.bottom,
    this.width,
    this.height,
    required this.child,
  });
  const Positioned.fill({
    super.key,
    this.left = 0,
    this.top = 0,
    this.right = 0,
    this.bottom = 0,
    required this.child,
  }) : width = null,
       height = null;
  Positioned.fromRect({super.key, required Rect rect, required this.child})
    : left = rect.left,
      top = rect.top,
      width = rect.width,
      height = rect.height,
      right = null,
      bottom = null;
  final double? left, top, right, bottom, width, height;
  final Widget child;
  @override
  Widget build(BuildContext context) => Dom(
    passes: false,
    // Where its height is settled, so is that of what is in it.
    attrs: {
      if (height != null || top != null && bottom != null) 'data-tight': '',
    },
    css: {
      'position': 'absolute',
      if (left != null) 'left': px(left!),
      if (top != null) 'top': px(top!),
      if (right != null) 'right': px(right!),
      if (bottom != null) 'bottom': px(bottom!),
      if (width != null) 'width': px(width!),
      if (height != null) 'height': px(height!),
    },
    children: [child],
  );
}

class DefaultTextStyle extends InheritedWidget {
  const DefaultTextStyle({
    super.key,
    required this.style,
    this.textAlign,
    this.softWrap = true,
    this.overflow = TextOverflow.clip,
    this.maxLines,
    required super.child,
  });
  static Widget merge({
    Key? key,
    TextStyle? style,
    TextAlign? textAlign,
    required Widget child,
  }) => Builder(
    builder: (context) => DefaultTextStyle(
      key: key,
      style: DefaultTextStyle.of(context).style.merge(style),
      textAlign: textAlign ?? DefaultTextStyle.of(context).textAlign,
      child: child,
    ),
  );
  final TextStyle style;
  final TextAlign? textAlign;
  final bool softWrap;
  final TextOverflow overflow;
  final int? maxLines;

  static DefaultTextStyle of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DefaultTextStyle>() ??
      const DefaultTextStyle(style: TextStyle(), child: SizedBox.shrink());

  @override
  bool updateShouldNotify(DefaultTextStyle oldWidget) =>
      oldWidget.style != style ||
      oldWidget.textAlign != textAlign ||
      oldWidget.softWrap != softWrap ||
      oldWidget.overflow != overflow ||
      oldWidget.maxLines != maxLines;
}

class TextScaler {
  const TextScaler._();
  static const noScaling = TextScaler._();
  double scale(double size) => size;

  /// Text grows with the browser's own setting, which nothing here holds back.
  TextScaler clamp({
    double minScaleFactor = 0,
    double maxScaleFactor = double.infinity,
  }) => this;
}

enum TextWidthBasis { parent, longestLine }

class Text extends StatelessWidget {
  const Text.rich(
    TextSpan this.span, {
    super.key,
    this.style,
    this.textAlign,
    this.softWrap,
    this.overflow,
    this.maxLines,
    this.semanticsLabel,
    this.textScaler,
    this.textWidthBasis,
  }) : data = null;
  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.softWrap,
    this.overflow,
    this.maxLines,
    this.semanticsLabel,
    this.textScaler,
    this.textWidthBasis,
  }) : span = null;
  final TextWidthBasis? textWidthBasis;
  final String? data;
  final TextSpan? span;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool? softWrap;
  final TextOverflow? overflow;
  final int? maxLines;
  final String? semanticsLabel;
  final TextScaler? textScaler;

  @override
  bool looksAs(Widget old) =>
      old is Text &&
      data != null &&
      data == old.data &&
      style == old.style &&
      textAlign == old.textAlign &&
      softWrap == old.softWrap &&
      overflow == old.overflow &&
      maxLines == old.maxLines &&
      semanticsLabel == old.semanticsLabel &&
      textWidthBasis == old.textWidthBasis;

  @override
  Widget build(BuildContext context) {
    final around = DefaultTextStyle.of(context);
    final own = style;
    final full = own == null || own.inherit ? around.style.merge(own) : own;
    final lines = maxLines ?? around.maxLines;
    final wraps = softWrap ?? around.softWrap;
    final cut = overflow ?? full.overflow ?? around.overflow;
    final align = textAlign ?? around.textAlign;
    return Dom(
      tag: 'span',
      text: data,
      children: [if (span case final span?) _spans(span)],
      attrs: {'aria-label': ?semanticsLabel},
      css: {
        ...full.css,
        'display': 'block',
        if (textWidthBasis == TextWidthBasis.longestLine)
          'width': 'fit-content',
        'white-space': wraps && lines != 1 ? 'pre-wrap' : 'pre',
        if (align != null) 'text-align': align.name,
        // No wider than where it stands, also in a column that does not stretch.
        if (lines == 1 || !wraps) ...{
          'max-width': '100%',
          'overflow': 'hidden',
          if (cut == TextOverflow.ellipsis) 'text-overflow': 'ellipsis',
        },
        if (lines != null && lines > 1) ...{
          'display': '-webkit-box',
          '-webkit-line-clamp': '$lines',
          '-webkit-box-orient': 'vertical',
          'overflow': 'hidden',
        },
      },
    );
  }
}

/// The spans of a rich text, each a `span` with its own style.
Widget _spans(TextSpan span) => Dom(
  tag: 'span',
  css: {if (span.style case final style?) ...style.css},
  children: [
    if (span.text case final text?) Dom(tag: 'span', text: text),
    for (final child in span.children ?? const <TextSpan>[]) _spans(child),
  ],
);

/// A landmark element's name, such as `header`.
class SemanticsTag {
  const SemanticsTag(this.name);
  final String name;
}

class Semantics extends StatelessWidget {
  const Semantics({
    super.key,
    this.container = false,
    this.explicitChildNodes = false,
    this.excludeSemantics = false,
    this.enabled,
    this.checked,
    this.selected,
    this.toggled,
    this.button,
    this.link,
    this.header,
    this.headingLevel,
    this.image,
    this.liveRegion,
    this.label,
    this.value,
    this.hint,
    this.identifier,
    this.role,
    this.inMutuallyExclusiveGroup,
    this.scopesRoute,
    this.namesRoute,
    this.validationResult = SemanticsValidationResult.none,
    this.sortKey,
    this.onTap,
    this.onFocus,
    this.expanded,
    this.textField,
    this.tag,
    this.tagForChildren,
    this.child,
  });
  final SemanticsTag? tagForChildren;
  final bool container, explicitChildNodes, excludeSemantics;
  final bool? enabled,
      checked,
      selected,
      toggled,
      button,
      link,
      header,
      image,
      liveRegion;
  final bool? inMutuallyExclusiveGroup, scopesRoute, namesRoute;
  final int? headingLevel;
  final String? label, value, hint, identifier, tag;
  final SemanticsRole? role;
  final SemanticsValidationResult validationResult;
  final Object? sortKey;
  final VoidCallback? onTap;

  /// Not called: the control that takes the focus is the browser's own, which
  /// a reader focuses itself.
  final VoidCallback? onFocus;
  final bool? expanded;

  /// Nothing to add: the field below is an input, which says so itself.
  final bool? textField;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final landmark = switch (role) {
      SemanticsRole.main => 'main',
      SemanticsRole.navigation => 'nav',
      _ => null,
    };
    final named = switch (role) {
      SemanticsRole.radioGroup => 'radiogroup',
      SemanticsRole.list => 'list',
      SemanticsRole.listItem => 'listitem',
      SemanticsRole.status => 'status',
      _ => null,
    };
    // What the flags make it.
    final radio = checked != null && (inMutuallyExclusiveGroup ?? false);
    final as = radio
        ? 'radio'
        : (button ?? false) && label != null
        ? 'button'
        : (image ?? false) && label != null
        ? 'img'
        : explicitChildNodes && label != null
        ? 'group'
        : null;
    final level = headingLevel ?? 0;
    // A heading is an element of its own, h1 to h6, so it needs no role.
    final heading = level > 0 && level <= 6;
    final attrs = {
      // A landmark says what it is by its element; a name does not undo that.
      'role': ?(named ?? (landmark == null ? as : null)),
      if (radio) 'aria-checked': '$checked',
      // A heading or a region of its own is something a link leads to.
      if (identifier != null) ...{
        // A heading keeps both: what finds it by name asks for `data-id`.
        if (heading || container) 'id': identifier!,
        if (heading || !container) 'data-id': identifier!,
      },
      'aria-label': ?label,
      // The dialog of a route is named by this.
      if (namesRoute ?? false) 'data-names': '',
      if (validationResult == SemanticsValidationResult.invalid)
        'aria-invalid': 'true',
      if (level > 6) ...{'role': 'heading', 'aria-level': '$level'},
      // The page's skip link leads here.
      if (role == SemanticsRole.main) ...{'id': 'main', 'tabindex': '-1'},
      if (liveRegion ?? false) 'aria-live': 'polite',
    };
    final element = tag ?? tagForChildren?.name ?? landmark;
    var inner = child ?? const Dom();
    // What is under it is not read, only the label.
    final only = excludeSemantics && label != null && as != 'img';
    if (expanded != null) {
      inner = _Expanded(expanded: expanded!, child: inner);
    }
    if (heading && only) {
      attrs.remove('aria-label');
      inner = Dom(
        children: [
          Dom(tag: 'span', text: label, attrs: const {'class': 'said'}),
          Merge(attrs: const {'aria-hidden': 'true'}, child: inner),
        ],
      );
    }
    if (heading) return _Heading(level: level, attrs: attrs, child: inner);
    // A screen reader's press. A pointer's goes by what is drawn.
    final press = onTap == null || as != 'radio' && as != 'button'
        ? null
        : <String, Handler>{
            'click': (event) {
              if (!pointed(event)) onTap!();
            },
          };
    if (only) {
      attrs.remove('aria-label');
      return _Only(
        label: label!,
        say: attrs,
        tag: element,
        on: press,
        child: inner,
      );
    }
    return attrs.isEmpty && element == null
        ? inner
        : Merge(tag: element, attrs: attrs, on: press, child: inner);
  }
}

/// A [Semantics] that has only its label read. Where there is a control below,
/// it is what says so, and what is around and inside it is hidden from a
/// screen reader: hiding the control would leave the focus on something a
/// reader cannot see. Else the words stand beside what they are of.
class _Only extends Merge {
  const _Only({
    required this.label,
    required this.say,
    super.tag,
    super.on,
    required super.child,
  });
  final String label;
  final Map<String, String> say;

  // On the box too, by which a change below it is seen.
  @override
  (Map<String, String>, Css) over(VNode node) =>
      ({'data-said': '$label ${say.values.join(' ')}'}, const {});

  @override
  VNode decorate(VNode node) {
    final named = _named(node);
    final box =
        named ??
        VNode(
          'div',
          children: [
            VNode('span', attrs: {'class': 'said'}, text: label),
            _hidden(node),
          ],
        );
    final under = named != null;
    // What says it is the control; the rest goes on the box around.
    return super.decorate(box)..attrs.addAll(under ? const {} : say);
  }

  static VNode _hidden(VNode node) =>
      node.copy()..attrs['aria-hidden'] = 'true';

  static bool _control(VNode node) =>
      const {'button', 'input', 'textarea', 'select', 'a'}.contains(node.tag) ||
      node.attrs.containsKey('tabindex');

  /// [node] with its first control naming it all, or null where it has none.
  VNode? _named(VNode node) {
    if (_control(node)) {
      return node.copy([for (final child in node.children) _hidden(child)])
        ..attrs.addAll(say)
        ..attrs['aria-label'] = label;
    }
    for (final (i, child) in node.children.indexed) {
      if (_named(child) case final found?) {
        return node.copy([
          for (final (j, other) in node.children.indexed)
            i == j
                ? found
                : other.tag == 'style' || other.children.any(_control)
                ? other
                : _hidden(other),
        ]);
      }
    }
    return null;
  }
}

/// Says on the control below whether what it opens is open: a plain box that
/// says so tells a reader nothing.
class _Expanded extends Merge {
  const _Expanded({required this.expanded, required super.child});
  final bool expanded;

  // Marked on the box too, by which a change is seen.
  @override
  (Map<String, String>, Css) over(VNode node) =>
      ({'data-expanded': '$expanded'}, const {});

  @override
  VNode decorate(VNode node) {
    final found = _on(node);
    return (found ?? node)
      ..attrs['data-expanded'] = '$expanded'
      ..attrs.addAll(found == null ? {'aria-expanded': '$expanded'} : const {});
  }

  VNode? _on(VNode node) {
    if (node.tag == 'button' || node.tag == 'a') {
      return node.copy()..attrs['aria-expanded'] = '$expanded';
    }
    for (final (i, child) in node.children.indexed) {
      if (_on(child) case final found?) {
        return node.copy([...node.children]..[i] = found);
      }
    }
    return null;
  }
}

/// A heading: the box [child] yields under the heading's tag, or a heading
/// around it where that box already is an element of its own, such as a link.
class _Heading extends Merge {
  const _Heading({
    required this.level,
    required super.attrs,
    required super.child,
  });
  final int level;

  @override
  VNode decorate(VNode node) {
    final heading = node.tag == 'div' || node.tag == 'span'
        ? (node..tag = 'h$level')
        : (VNode('h$level', children: [node])
            ..fill = node.fills
            ..passes = node.passes);
    heading.attrs.addAll(attrs);
    return heading;
  }
}

class ExcludeSemantics extends StatelessWidget {
  const ExcludeSemantics({super.key, this.excluding = true, this.child});
  final bool excluding;
  final Widget? child;
  @override
  Widget build(BuildContext context) => Merge(
    attrs: {if (excluding) 'aria-hidden': 'true'},
    child: child ?? const Dom(),
  );
}

class MergeSemantics extends _Same {
  const MergeSemantics({super.key, required super.child});
}

enum HitTestBehavior { deferToChild, opaque, translucent }

class GestureDetector extends StatefulWidget {
  const GestureDetector({
    super.key,
    this.child,
    this.behavior,
    this.excludeFromSemantics = false,
    this.onTap,
    this.onTapDown,
    this.onTapUp,
    this.onTapCancel,
    this.onLongPress,
    this.onSecondaryTap,
    this.onPanDown,
    this.onPanStart,
    this.onPanUpdate,
    this.onPanEnd,
    this.onPanCancel,
    this.onHorizontalDragDown,
    this.onHorizontalDragStart,
    this.onHorizontalDragUpdate,
    this.onHorizontalDragEnd,
    this.onHorizontalDragCancel,
    this.onVerticalDragDown,
    this.onVerticalDragStart,
    this.onVerticalDragUpdate,
    this.onVerticalDragEnd,
    this.onVerticalDragCancel,
  });
  final Widget? child;
  final HitTestBehavior? behavior;
  final bool excludeFromSemantics;
  final VoidCallback? onTap, onTapCancel, onLongPress, onSecondaryTap;
  final void Function(TapDownDetails details)? onTapDown;
  final void Function(TapUpDetails details)? onTapUp;
  final void Function(DragDownDetails details)? onPanDown,
      onHorizontalDragDown,
      onVerticalDragDown;
  final void Function(DragStartDetails details)? onPanStart,
      onHorizontalDragStart,
      onVerticalDragStart;
  final void Function(DragUpdateDetails details)? onPanUpdate,
      onHorizontalDragUpdate,
      onVerticalDragUpdate;
  final void Function(DragEndDetails details)? onPanEnd,
      onHorizontalDragEnd,
      onVerticalDragEnd;
  final VoidCallback? onPanCancel, onHorizontalDragCancel, onVerticalDragCancel;

  @override
  State<GestureDetector> createState() => _GestureDetectorState();
}

class _GestureDetectorState extends State<GestureDetector> {
  Drag? _drag;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final inner = w.child ?? const Dom();
    final along = [
      w.onHorizontalDragDown,
      w.onHorizontalDragStart,
      w.onHorizontalDragUpdate,
      w.onHorizontalDragEnd,
    ];
    final down = [
      w.onVerticalDragDown,
      w.onVerticalDragStart,
      w.onVerticalDragUpdate,
      w.onVerticalDragEnd,
    ];
    final any = [w.onPanDown, w.onPanStart, w.onPanUpdate, w.onPanEnd];
    Axis? axis;
    Drag? drag;
    if (any.any((c) => c != null)) {
      drag = (_drag ??= Drag())
        ..axis = null
        ..onDown = w.onPanDown
        ..onStart = w.onPanStart
        ..onUpdate = w.onPanUpdate
        ..onEnd = w.onPanEnd
        ..onCancel = w.onPanCancel;
    } else if (along.any((c) => c != null)) {
      drag = (_drag ??= Drag())
        ..axis = axis = Axis.horizontal
        ..onDown = w.onHorizontalDragDown
        ..onStart = w.onHorizontalDragStart
        ..onUpdate = w.onHorizontalDragUpdate
        ..onEnd = w.onHorizontalDragEnd
        ..onCancel = w.onHorizontalDragCancel;
    } else if (down.any((c) => c != null)) {
      drag = (_drag ??= Drag())
        ..axis = axis = Axis.vertical
        ..onDown = w.onVerticalDragDown
        ..onStart = w.onVerticalDragStart
        ..onUpdate = w.onVerticalDragUpdate
        ..onEnd = w.onVerticalDragEnd
        ..onCancel = w.onVerticalDragCancel;
    }
    final taps = w.onTap != null || w.onTapUp != null;
    final presses =
        w.onTapDown != null || w.onTapCancel != null || w.onLongPress != null;
    final other = w.onSecondaryTap != null || w.onLongPress != null;
    if (drag == null && !taps && !presses && !other) return inner;
    final css = <String, String>{};
    if (drag != null) {
      final slop = drag.touchSlop = MediaQuery.of(context)
          .gestureSettings
          .touchSlop;
      // The page scrolls where Flutter's list would win the finger: across the
      // drag, or when the drag needs more of a way than the list does.
      final early = axis == null && (slop ?? 18) * 2 < 18;
      css['touch-action'] = switch (axis) {
        Axis.vertical => 'pan-x pinch-zoom',
        Axis.horizontal => 'pan-y pinch-zoom',
        null => early ? 'pinch-zoom' : 'pan-y pinch-zoom',
      };
      css['user-select'] = css['-webkit-user-select'] =
          css['-webkit-touch-callout'] = 'none';
    }
    // A finger held down is the long press's, not the browser's selection.
    if (w.onLongPress != null && currentEnv.touch) {
      css['user-select'] = css['-webkit-user-select'] =
          css['-webkit-touch-callout'] = 'none';
    }
    return Merge(
      css: css,
      on: {
        if (other)
          'contextmenu': (event) {
            keepFocus(event);
            // A finger's menu is the long press, which has its own call.
            if (byTouch() != true) widget.onSecondaryTap?.call();
          },
        if (drag != null || presses)
          'pointerdown': (event) {
            if (widget.onTapCancel != null || widget.onLongPress != null) {
              pressHeld(
                event!,
                wait: kLongPressTimeout,
                held: widget.onLongPress == null
                    ? null
                    : () {
                        widget.onTapCancel?.call();
                        widget.onLongPress?.call();
                      },
                cancelled: () => widget.onTapCancel?.call(),
              );
            }
            if (widget.onTapDown case final tapped?) {
              final at = pointerOf(event);
              tapped(
                TapDownDetails(
                  globalPosition: at.position,
                  localPosition: at.localPosition,
                  kind: at.kind,
                ),
              );
            }
            drag?.down(event);
          },
        if (taps)
          'click': (event) {
            if (widget.onTapUp case final tapped? when pointed(event)) {
              final at = pointerOf(event);
              tapped(
                TapUpDetails(
                  globalPosition: at.position,
                  localPosition: at.localPosition,
                  kind: at.kind,
                ),
              );
            }
            widget.onTap?.call();
          },
      },
      child: inner,
    );
  }
}

class MouseCursor {
  const MouseCursor(this.css);
  final String css;
  static const defer = MouseCursor('auto');
}

abstract final class SystemMouseCursors {
  static const basic = MouseCursor('default');
  static const click = MouseCursor('pointer');
  static const text = MouseCursor('text');
  static const forbidden = MouseCursor('not-allowed');
  static const grab = MouseCursor('grab');
  static const resizeLeftRight = MouseCursor('ew-resize');
}

/// The cursor is CSS; a pointer that only moves runs Dart only where asked.
class MouseRegion extends StatelessWidget {
  const MouseRegion({
    super.key,
    this.cursor = MouseCursor.defer,
    this.onEnter,
    this.onExit,
    this.onHover,
    this.opaque = true,
    this.child,
  });
  final MouseCursor cursor;
  final void Function(PointerEnterEvent event)? onEnter;
  final void Function(PointerExitEvent event)? onExit;
  final void Function(PointerHoverEvent event)? onHover;
  final bool opaque;
  final Widget? child;
  @override
  Widget build(BuildContext context) {
    final inner = child ?? const Dom();
    if (cursor == MouseCursor.defer &&
        onEnter == null &&
        onExit == null &&
        onHover == null)
      return inner;
    void mouse(Object? event, void Function(PointerEvent at) tell) {
      final at = pointerOf(event);
      if (at.kind != PointerDeviceKind.touch) tell(at);
    }

    return Merge(
      css: {if (cursor != MouseCursor.defer) 'cursor': cursor.css},
      on: {
        if (onEnter != null)
          'pointerenter': (event) =>
              mouse(event, (at) => onEnter!(at as PointerEnterEvent)),
        if (onExit != null)
          'pointerleave': (event) =>
              mouse(event, (at) => onExit!(at as PointerExitEvent)),
        if (onHover != null)
          'pointermove': (event) => mouse(event, (at) {
            if (at is PointerHoverEvent) onHover!(at);
          }),
      },
      child: inner,
    );
  }
}

/// Every pointer over its child, whatever else takes it.
class Listener extends StatelessWidget {
  const Listener({
    super.key,
    this.onPointerDown,
    this.onPointerMove,
    this.onPointerUp,
    this.onPointerCancel,
    this.onPointerHover,
    this.behavior = HitTestBehavior.deferToChild,
    this.child,
  });
  final void Function(PointerDownEvent event)? onPointerDown;
  final void Function(PointerMoveEvent event)? onPointerMove;
  final void Function(PointerUpEvent event)? onPointerUp;
  final void Function(PointerCancelEvent event)? onPointerCancel;
  final void Function(PointerHoverEvent event)? onPointerHover;
  final HitTestBehavior behavior;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Merge(
    on: {
      if (onPointerDown != null)
        'pointerdown': (event) =>
            onPointerDown!(pointerOf(event) as PointerDownEvent),
      if (onPointerUp != null)
        'pointerup': (event) =>
            onPointerUp!(pointerOf(event) as PointerUpEvent),
      if (onPointerCancel != null)
        'pointercancel': (event) =>
            onPointerCancel!(pointerOf(event) as PointerCancelEvent),
      if (onPointerMove != null || onPointerHover != null)
        'pointermove': (event) {
          final at = pointerOf(event);
          if (at is PointerMoveEvent) onPointerMove?.call(at);
          if (at is PointerHoverEvent) onPointerHover?.call(at);
        },
    },
    child: child ?? const Dom(),
  );
}

class FocusNode extends ChangeNotifier {
  FocusNode({
    String? debugLabel,
    this.canRequestFocus = true,
    this.skipTraversal = false,
    this.onKeyEvent,
  });

  bool canRequestFocus, skipTraversal;
  FocusOnKeyEventCallback? onKeyEvent;

  /// The element of the [Focus] that has this node, set as it is built.
  String? mark;
  static int _marks = 0;

  /// Presses the only control under the node, or focuses the first.
  static void Function(String mark)? presser;
  void press() {
    if (mark != null) presser?.call(mark!);
  }

  /// Gives the focus to the control after the node's, or before it.
  static void Function(String mark, bool forward)? mover;
  bool nextFocus() => _move(true);
  bool previousFocus() => _move(false);
  bool _move(bool forward) {
    if (mark == null || mover == null) return false;
    mover!(mark!, forward);
    return true;
  }

  /// Focuses the field under the node, or its first control.
  static void Function(String mark)? focuser;

  /// Takes the focus from what is under the node.
  static void Function(String mark)? unfocuser;

  /// Focuses the node's own element, where it takes the focus.
  static void Function(String mark)? autofocuser;

  /// Where the [Focus] that has this node stands.
  BuildContext? get context => _context;
  BuildContext? _context;

  bool _has = false;
  bool get hasFocus => _has;
  bool get hasPrimaryFocus => _has;
  void requestFocus() {
    if (mark != null) focuser?.call(mark!);
  }

  void unfocus() {
    if (mark != null) unfocuser?.call(mark!);
  }

  void _focused(bool has) {
    if (has == _has) return;
    _has = has;
    notifyListeners();
  }
}

typedef FocusOnKeyEventCallback = KeyEventResult Function(
  FocusNode node,
  KeyEvent event,
);

enum FocusHighlightMode { touch, traditional }

class FocusManager {
  FocusManager._();
  static final instance = FocusManager._();
  FocusHighlightMode get highlightMode => byTouch() ?? currentEnv.touch
      ? FocusHighlightMode.touch
      : FocusHighlightMode.traditional;

  /// A node for what has the focus in the page now, set where routes are.
  static FocusNode? Function()? holder;

  /// The node of the field being typed into, which says more than [holder].
  static FocusNode? editing;

  /// What has the focus, to give it back to later.
  FocusNode? get primaryFocus => editing ?? holder?.call();

  final _early = <KeyEventResult Function(KeyEvent), bool Function(KeyEvent)>{};
  void addEarlyKeyEventHandler(
    KeyEventResult Function(KeyEvent event) handler,
  ) => HardwareKeyboard.instance.addHandler(
    _early[handler] ??= (event) => handler(event) == KeyEventResult.handled,
  );
  void removeEarlyKeyEventHandler(
    KeyEventResult Function(KeyEvent event) handler,
  ) {
    final known = _early.remove(handler);
    if (known != null) HardwareKeyboard.instance.removeHandler(known);
  }
}

/// The node of a [FocusScope]: asking it for the focus asks the node given.
class FocusScopeNode extends FocusNode {
  FocusScopeNode({super.debugLabel});

  @override
  void requestFocus([FocusNode? node]) =>
      node == null ? super.requestFocus() : node.requestFocus();

  /// As far as it is used: what takes the focus first in the scope.
  Iterable<FocusNode> get traversalDescendants => [
    if (mark != null) FocusNode()..mark = mark,
  ];

  /// Gives [node] the focus where its own element takes it.
  void autofocus(FocusNode node) {
    if (node.mark case final mark?) FocusNode.autofocuser?.call(mark);
  }
}

class Focus extends StatefulWidget {
  const Focus({
    super.key,
    this.focusNode,
    this.autofocus = false,
    this.canRequestFocus,
    this.skipTraversal,
    this.includeSemantics = true,
    this.onKeyEvent,
    this.onFocusChange,
    required this.child,
  });
  final FocusNode? focusNode;
  final bool autofocus, includeSemantics;
  final bool? canRequestFocus, skipTraversal;
  final FocusOnKeyEventCallback? onKeyEvent;
  final void Function(bool hasFocus)? onFocusChange;
  final Widget child;

  /// The node of the nearest Focus above. What depends on it is built again
  /// as the focus comes and goes.
  static FocusNode? maybeOf(
    BuildContext context, {
    bool createDependency = true,
  }) =>
      (createDependency
              ? context.dependOnInheritedWidgetOfExactType<_FocusScope>()
              : context.getInheritedWidgetOfExactType<_FocusScope>())
          ?.notifier;

  @override
  State<Focus> createState() => _FocusState();
}

/// A [Focus] whose node holds the focus of what is below it.
class FocusScope extends StatelessWidget {
  const FocusScope({
    super.key,
    this.node,
    this.autofocus = false,
    this.canRequestFocus,
    this.onFocusChange,
    this.onKeyEvent,
    required this.child,
  });
  final FocusScopeNode? node;
  final bool autofocus;
  final bool? canRequestFocus;
  final void Function(bool hasFocus)? onFocusChange;
  final FocusOnKeyEventCallback? onKeyEvent;
  final Widget child;

  /// The scope above: a route has one of its own.
  static FocusScopeNode of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ScopeProvider>()?.node ??
      FocusScopeNode();

  @override
  Widget build(BuildContext context) {
    final node = this.node ?? FocusScopeNode();
    return ScopeProvider(
      node: node,
      child: Focus(
        focusNode: node,
        canRequestFocus: canRequestFocus,
        // A scope is not a stop of its own.
        skipTraversal: true,
        onFocusChange: onFocusChange,
        onKeyEvent: onKeyEvent,
        child: child,
      ),
    );
  }
}

/// Says which scope holds the focus of what is below.
class ScopeProvider extends InheritedWidget {
  const ScopeProvider({super.key, required this.node, required super.child});
  final FocusScopeNode node;
  @override
  bool updateShouldNotify(ScopeProvider old) => !identical(old.node, node);
}

class _FocusScope extends InheritedNotifier<FocusNode> {
  const _FocusScope({super.notifier, required super.child});
}

class _FocusState extends State<Focus> {
  /// The node of a Focus that was given none.
  FocusNode? _own;

  @override
  void initState() {
    super.initState();
    if (!widget.autofocus) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final node = widget.focusNode ?? _own;
      // A scope that has the focus somewhere keeps it there.
      if (mounted)
        if (node?.mark case final mark?) FocusNode.autofocuser?.call(mark);
    });
  }

  @override
  void dispose() {
    // A field taken off the page may leave without saying so.
    if (identical(FocusManager.editing, widget.focusNode ?? _own))
      FocusManager.editing = null;
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final node = widget.focusNode ?? (_own ??= FocusNode());
    final keys = widget.onKeyEvent ?? node.onKeyEvent;
    final changed = widget.onFocusChange;
    final owner = (context as Element).owner;
    // Numbered as first built: the same order in the VM and in the browser.
    node
      ..mark ??= owner?.name('f') ?? 'f${FocusNode._marks++}'
      .._context = context;
    void key(Object? event) {
      // A key of an input method that is composing is its own.
      if (composing(event)) return;
      switch (keys!(node, keyOf(event)!)) {
        case KeyEventResult.handled:
          keyTaken(event);
        case KeyEventResult.skipRemainingHandlers:
          keyKept(event);
        case KeyEventResult.ignored:
      }
    }

    void focus(Object? event, bool has) {
      // A field is the primary focus itself, told by the nearest node first.
      if (typing(event)) {
        if (has) {
          FocusManager.editing ??= node;
        } else if (identical(FocusManager.editing, node)) {
          FocusManager.editing = null;
        }
      }
      if (within(event)) return;
      node._focused(has);
      changed?.call(has);
    }

    final takes = widget.canRequestFocus ?? node.canRequestFocus;
    final skips = widget.skipTraversal ?? node.skipTraversal;
    // A node is told of the focus only where script runs. Keys and a callback
    // ask for it anywhere, so that a page without it there is told.
    final told = owner != null || keys != null || changed != null;
    return _FocusScope(
      notifier: node,
      child: _Focused(
        // Where nothing inside takes the focus, this element does.
        stop:
            takes &&
                (widget.autofocus ||
                    widget.focusNode != null ||
                    keys != null ||
                    changed != null)
            ? (skips ? '-1' : '0')
            : null,
        attrs: {'data-focus': node.mark!},
        on: !told
            ? null
            : {
                if (keys != null) 'keydown': key,
                if (keys != null) 'keyup': key,
                'focusin': (event) => focus(event, true),
                'focusout': (event) => focus(event, false),
              },
        child: widget.child,
      ),
    );
  }
}

class _Focused extends Merge {
  const _Focused({
    required this.stop,
    super.attrs,
    super.on,
    required super.child,
  });
  final String? stop;

  @override
  (Map<String, String>, Css) over(VNode node) {
    // An element can be that of several nodes, one within the other.
    final marks = node.attrs['data-focus'];
    final own = marks == null
        ? attrs
        : {...attrs, 'data-focus': '$marks ${attrs['data-focus']}'};
    if (stop case final index?) {
      if (!_takes(node, but: attrs)) {
        return ({...own, 'tabindex': index}, {...css, 'outline': 'none'});
      }
      // The node is around the control that takes the focus: the next one
      // from it is that control.
      return ({...own, 'data-around': '${attrs['data-focus']}'}, css);
    }
    return (own, css);
  }

  static bool _takes(VNode node, {Map<String, String> but = const {}}) =>
      const {'button', 'input', 'textarea', 'select', 'a'}.contains(node.tag) ||
      node.attrs.containsKey('tabindex') ||
      but.containsKey('tabindex') ||
      // What is not built yet may hold one: the written page has it right.
      node.later != null ||
      node.children.any(_takes);
}

/// A painter that fills its box with one colour becomes that background.
/// Anything else it draws needs a web part.
/// A drawing of its own size, scaled to sit whole in the box around it. Only a
/// [CustomPaint] can be scaled so: it draws at any scale, where other widgets
/// are laid out by the browser.
class FittedBox extends StatelessWidget {
  const FittedBox({
    super.key,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.clipBehavior = Clip.none,
    required this.child,
  });
  final BoxFit fit;
  final Alignment alignment;
  final Clip clipBehavior;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final child = this.child;
    if (fit == BoxFit.scaleDown) {
      return _Scaled(alignment: alignment, child: child);
    }
    if (fit != BoxFit.contain ||
        child is! CustomPaint ||
        child.size.isEmpty ||
        !child.size.width.isFinite) {
      throw UnsupportedError(
        'FittedBox: only scaleDown, and contain around a CustomPaint of its own size',
      );
    }
    return _Fitted(child: child);
  }
}

/// The child at its own size, shrunk as a whole where that is wider than the
/// box: CSS has no way to tell, so the two are measured.
class _Scaled extends StatefulWidget {
  const _Scaled({required this.alignment, required this.child});
  final Alignment alignment;
  final Widget child;
  @override
  State<_Scaled> createState() => _ScaledState();
}

class _ScaledState extends State<_Scaled> {
  var _scale = 1.0, _height = 0.0;
  SizeWatch? _sizes;

  void _measure() {
    if (!mounted) return;
    final element = domOf?.call(context);
    if (element == null) return;
    (_sizes ??= SizeWatch()).watch(sizedIn(element), _measure);
    final room = (context.findRenderObject()! as RenderBox).size.width;
    final (width, height) = dom.childSize(element);
    final scale = width > room && width > 0 ? room / width : 1.0;
    if ((scale - _scale).abs() < .001 && height == _height) return;
    setState(() {
      _scale = scale;
      _height = height;
    });
  }

  @override
  void dispose() {
    _sizes?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SchedulerBinding.instance.addPostFrameCallback((_) => _measure());
    final at = widget.alignment;
    final small = _scale < 1;
    return Dom(
      css: {
        'flex-direction': 'row',
        'justify-content': Alignment.flex(at.x),
        'align-items': Alignment.flex(at.y),
        'min-width': '0',
        if (small) 'height': px(_height * _scale),
      },
      children: [
        Dom(
          css: {
            'flex': '0 0 auto',
            'width': 'max-content',
            if (small) ...{
              'scale': cssNum(_scale),
              'transform-origin':
                  '${cssNum((at.x + 1) * 50)}% ${cssNum((at.y + 1) * 50)}%',
            },
          },
          children: [widget.child],
        ),
      ],
    );
  }
}

/// Builds around [child], text held to a number of lines, with whether it has
/// more than it shows: only the browser knows. While not [held] the last answer
/// stands.
class Clipped extends StatefulWidget {
  const Clipped({
    super.key,
    required this.held,
    required this.child,
    required this.builder,
  });
  final bool held;
  final Widget child;
  final Widget Function(Widget child, bool clipped) builder;
  @override
  State<Clipped> createState() => _ClippedState();
}

class _ClippedState extends State<Clipped> {
  var _clipped = false;
  BuildContext? _at;
  SizeWatch? _sizes;

  void _measure() {
    final at = _at;
    if (!mounted || !widget.held || at == null) return;
    final element = domOf?.call(at);
    if (element == null) return;
    (_sizes ??= SizeWatch()).watch(sizedIn(element), _measure);
    final clipped = (at.findRenderObject()! as RenderBox).clipped;
    if (clipped != _clipped) setState(() => _clipped = clipped);
  }

  @override
  void dispose() {
    _sizes?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SchedulerBinding.instance.addPostFrameCallback((_) => _measure());
    return widget.builder(
      Builder(
        builder: (context) {
          _at = context;
          return widget.child;
        },
      ),
      _clipped,
    );
  }
}

class _Fitted extends InheritedWidget {
  const _Fitted({required super.child});
  @override
  bool updateShouldNotify(_Fitted old) => false;
}

class CustomPaint extends StatefulWidget {
  const CustomPaint({
    super.key,
    this.painter,
    this.foregroundPainter,
    this.size = Size.zero,
    this.child,
  });
  final CustomPainter? painter, foregroundPainter;
  final Size size;
  final Widget? child;

  @override
  State<CustomPaint> createState() => _CustomPaintState();
}

class _CustomPaintState extends State<CustomPaint> {
  Painting? _behind, _before;
  CustomPainter? _painter, _foreground;
  // Asking paints twice over, so a painter that drew more is not asked again,
  // and one that says it need not repaint keeps its answer.
  var _plain = true;
  CustomPainter? _asked;
  String? _colour;

  @override
  void dispose() {
    _painter?.removeListener(_again);
    _foreground?.removeListener(_front);
    _behind?.dispose();
    _before?.dispose();
    super.dispose();
  }

  void _again() {
    _asked = null;
    _behind?.again();
  }

  String? _fill(CustomPainter painter) {
    final last = _asked;
    if (last == null ||
        last.runtimeType != painter.runtimeType ||
        !identical(last, painter) && painter.shouldRepaint(last)) {
      _colour = _oneColour(painter);
    }
    _asked = painter;
    return _colour;
  }

  void _front() => _before?.again();

  CustomPainter? _listen(
    CustomPainter? old,
    CustomPainter? now,
    VoidCallback again,
  ) {
    if (!identical(old, now)) {
      old?.removeListener(again);
      now?.addListener(again);
    }
    return now;
  }

  @override
  Widget build(BuildContext context) {
    final element = context as Element;
    final size = widget.size, child = widget.child;
    _painter = _listen(_painter, widget.painter, _again);
    _foreground = _listen(_foreground, widget.foregroundPainter, _front);
    if (child == null &&
        context.dependOnInheritedWidgetOfExactType<_Fitted>() != null) {
      return Dom(
        fill: true,
        tall: true,
        // What a pointer finds the drawing's own units by.
        attrs: {'data-fit': '${cssNum(size.width)} ${cssNum(size.height)}'},
        css: const {'position': 'relative', 'isolation': 'isolate'},
        children: [
          if (_painter case final painter?)
            _Surface(_behind ??= Painting(), painter, size, const {
              'position': 'absolute',
              'inset': '0',
              'pointer-events': 'none',
            }, fitted: true),
        ],
      );
    }
    // A box of one colour, as a swatch is, needs no drawing at all.
    final fill = _plain && _foreground == null && _painter != null
        ? _fill(_painter!)
        : null;
    if (_painter != null && fill == null) _plain = false;
    if (fill != null || _painter == null && _foreground == null) {
      // What is drawn keeps its colour in high contrast, as a canvas does.
      return Dom(
        fill: child == null,
        tall: child == null,
        css: {
          'background-color': ?fill,
          if (fill != null && child == null) 'forced-color-adjust': 'none',
        },
        children: [?child],
      );
    }
    final box = child == null ? boxAbove(element) : null;
    final wide =
        child == null &&
        size.width > 0 &&
        size.width.isFinite &&
        box!.width == null;
    final high =
        child == null &&
        size.height > 0 &&
        size.height.isFinite &&
        box!.height == null;
    Widget surface(
      Painting painting,
      CustomPainter painter, {
      required bool behind,
    }) => _Surface(painting, painter, size, {
      'position': 'absolute',
      'inset': '0',
      'pointer-events': 'none',
      if (behind) 'z-index': '-1',
    });
    return Dom(
      fill: child == null && !wide,
      tall: child == null && !high,
      css: {
        'position': 'relative',
        'isolation': 'isolate',
        if (wide) ...{'width': px(size.width), 'max-width': '100%'},
        if (high) 'height': px(size.height),
        if (wide || high) 'flex-shrink': '0',
      },
      children: [
        if (_painter case final painter?)
          surface(_behind ??= Painting(), painter, behind: true),
        ?child,
        if (_foreground case final painter?)
          surface(_before ??= Painting(), painter, behind: false),
      ],
    );
  }

  /// The colour [painter] fills its whole box with, when that is all it does.
  static String? _oneColour(CustomPainter painter) {
    String? colour;
    for (final size in const [Size(16, 16), Size(31, 23)]) {
      final canvas = _Tried();
      paintOn(painter, canvas, size);
      final (path, paint) = canvas.drawn ?? (null, null);
      if (canvas.more ||
          path == null ||
          paint!.shader != null ||
          paint.style != PaintingStyle.fill)
        return null;
      if (path.svg != (Path()..addRect(Offset.zero & size)).svg) return null;
      colour = paint.color.css;
    }
    return colour;
  }
}

/// Notes whether a painter draws more than one shape.
class _Tried extends Canvas {
  (Path, Paint)? drawn;
  var more = false;
  @override
  void save() {}
  @override
  void restore() {}
  @override
  void saveLayer(Rect? bounds, Paint paint) => more = true;
  @override
  void translate(double dx, double dy) => more = true;
  @override
  void scale(double sx, [double? sy]) => more = true;
  @override
  void rotate(double radians) => more = true;
  @override
  void clipPath(Path path, {bool doAntiAlias = true}) => more = true;
  @override
  void drawPath(Path path, Paint paint) {
    if (drawn != null) more = true;
    drawn = (path, paint);
  }

  @override
  void drawText(String text, TextStyle style, Offset at, double baseline) =>
      more = true;
}

class _Surface extends NodeWidget {
  const _Surface(
    this.painting,
    this.painter,
    this.own,
    this.css, {
    this.fitted = false,
  });
  final bool fitted;
  final Painting painting;
  final CustomPainter painter;
  final Size own;
  final Css css;
  @override
  VNode render(Element element) =>
      painting.surface(element, painter, own, css, fitted: fitted);
}

class LayoutBuilder extends NodeWidget {
  const LayoutBuilder({super.key, required this.builder});
  final Widget Function(BuildContext context, BoxConstraints constraints)
  builder;
  @override
  VNode render(Element element) => layoutBox(element, builder);
}

/// How a LayoutBuilder is built: by trying widths, or for the box's own.
late VNode Function(
  Element element,
  Widget Function(BuildContext, BoxConstraints) builder,
)
layoutBox;

class MediaQueryData {
  const MediaQueryData({this.gestureSettings = const DeviceGestureSettings()});
  final DeviceGestureSettings gestureSettings;
  MediaQueryData copyWith({DeviceGestureSettings? gestureSettings}) =>
      MediaQueryData(gestureSettings: gestureSettings ?? this.gestureSettings);
  bool get disableAnimations => currentEnv.still;
  bool get accessibleNavigation => false;
  bool get highContrast => false;
  Size get size => windowSize;
  Brightness get platformBrightness =>
      currentEnv.dark ? Brightness.dark : Brightness.light;
  TextScaler get textScaler => TextScaler.noScaling;
  EdgeInsets get padding => EdgeInsets.zero;
  EdgeInsets get viewInsets => EdgeInsets.zero;
  EdgeInsets get viewPadding => EdgeInsets.zero;
}

/// Reduced motion is left to CSS; the window's size is not known.
class MediaQuery extends InheritedWidget {
  const MediaQuery({super.key, required this.data, required super.child});
  final MediaQueryData data;
  @override
  bool updateShouldNotify(MediaQuery oldWidget) =>
      oldWidget.data.gestureSettings.touchSlop !=
      data.gestureSettings.touchSlop;

  static MediaQueryData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MediaQuery>()?.data ??
      const MediaQueryData();
  static MediaQueryData? maybeOf(BuildContext context) => of(context);
  static bool disableAnimationsOf(BuildContext context) => currentEnv.still;
  static bool? maybeDisableAnimationsOf(BuildContext context) =>
      currentEnv.still;

  /// The written page is built for a window of 1200; CSS lays out any other.
  static Size sizeOf(BuildContext context) => windowSize;
  static Size? maybeSizeOf(BuildContext context) => windowSize;
  static double devicePixelRatioOf(BuildContext context) => pixelRatio;
  static Brightness platformBrightnessOf(BuildContext context) =>
      of(context).platformBrightness;
  static TextScaler textScalerOf(BuildContext context) => TextScaler.noScaling;

  // A browser keeps its own keyboard and bars off the page.
  static EdgeInsets paddingOf(BuildContext context) => of(context).padding;
  static EdgeInsets viewInsetsOf(BuildContext context) =>
      of(context).viewInsets;
  static bool accessibleNavigationOf(BuildContext context) => false;
  static Widget removeViewInsets({
    required BuildContext context,
    bool removeLeft = false,
    bool removeTop = false,
    bool removeRight = false,
    bool removeBottom = false,
    required Widget child,
  }) => child;
  static Widget withClampedTextScaling({
    Key? key,
    double minScaleFactor = 0,
    double maxScaleFactor = double.infinity,
    required Widget child,
  }) => child;
}

abstract final class Directionality {
  static TextDirection of(BuildContext context) => TextDirection.ltr;
  static TextDirection? maybeOf(BuildContext context) => TextDirection.ltr;
}

class Intent {
  const Intent();
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {}
}

class ActivateIntent extends Intent {
  const ActivateIntent();
}

class DismissIntent extends Intent {
  const DismissIntent();
}

abstract class Action<T extends Intent> {
  Object? invoke(T intent);
  bool isEnabled(T intent) => true;
}

/// An action that is told where it was invoked from.
abstract class ContextAction<T extends Intent> extends Action<T> {
  @override
  bool isEnabled(T intent, [BuildContext? context]) => true;
  @override
  Object? invoke(T intent, [BuildContext? context]);
}

class CallbackAction<T extends Intent> extends Action<T> {
  CallbackAction({required this.onInvoke});
  final Object? Function(T intent) onInvoke;
  @override
  Object? invoke(T intent) => onInvoke(intent);
}

class ActionDispatcher {
  const ActionDispatcher();
  Object? invokeAction(
    Action<Intent> action,
    Intent intent, [
    BuildContext? context,
  ]) => action is ContextAction<Intent>
      ? action.invoke(intent, context)
      : action.invoke(intent);
}

class Actions extends InheritedWidget {
  const Actions({super.key, required this.actions, required super.child});
  final Map<Type, Action<Intent>> actions;

  /// The action of the nearest Actions above that has one for [type], however
  /// many others stand nearer.
  static Action<Intent>? _find(BuildContext context, Type type) =>
      (context as Element)
          .dependOnWhere<Actions>((above) => above.actions.containsKey(type))
          ?.actions[type];

  // A ContextAction is told where it is asked from.
  static bool _enabled(
    Action<Intent> action,
    Intent intent,
    BuildContext context,
  ) => action is ContextAction<Intent>
      ? action.isEnabled(intent, context)
      : action.isEnabled(intent);
  static Object? _invoke(
    Action<Intent> action,
    Intent intent,
    BuildContext context,
  ) => action is ContextAction<Intent>
      ? action.invoke(intent, context)
      : action.invoke(intent);

  static VoidCallback? handler<T extends Intent>(
    BuildContext context,
    T intent,
  ) {
    final action = _find(context, intent.runtimeType);
    if (action == null || !_enabled(action, intent, context)) return null;
    // It may have been disabled since.
    return () {
      if (_enabled(action, intent, context)) _invoke(action, intent, context);
    };
  }

  static Object? maybeInvoke<T extends Intent>(BuildContext context, T intent) {
    final action = _find(context, intent.runtimeType);
    return action == null || !_enabled(action, intent, context)
        ? null
        : _invoke(action, intent, context);
  }

  static Action<T>? maybeFind<T extends Intent>(
    BuildContext context, {
    T? intent,
  }) => _find(context, intent?.runtimeType ?? T) as Action<T>?;

  @override
  bool updateShouldNotify(Actions oldWidget) => oldWidget.actions != actions;
}

abstract class ThemeExtension<T extends ThemeExtension<T>> {
  const ThemeExtension();
  ThemeExtension<T> copyWith();
  ThemeExtension<T> lerp(covariant ThemeExtension<T>? other, double t);
}

/// Turned by CSS, over [duration].
class AnimatedRotation extends StatelessWidget {
  const AnimatedRotation({
    super.key,
    required this.turns,
    required this.duration,
    this.curve = Curves.linear,
    this.child,
  });
  final double turns;
  final Duration duration;
  final Curve curve;
  final Widget? child;
  @override
  Widget build(BuildContext context) => Eased(
    duration: duration,
    curve: curve,
    child: Dom(
      css: {'transform': 'rotate(${cssNum(turns)}turn)'},
      children: [?child],
    ),
  );
}

/// Scrolls on its own where its parent bounds its height; a page scrolls as
/// the document does. The positions are those of the scroll views in the page
/// that have this controller.
class ScrollController extends ChangeNotifier {
  ScrollController({
    this.initialScrollOffset = 0,
    this.keepScrollOffset = true,
    String? debugLabel,
  });
  final double initialScrollOffset;
  final bool keepScrollOffset;
  final _views = <ScrollableState>[];

  void _changed() => notifyListeners();

  List<ScrollPosition> get positions => [
    for (final view in _views)
      if (view._element != null) view.position,
  ];
  bool get hasClients => positions.isNotEmpty;
  ScrollPosition get position => positions.single;
  double get offset => position.pixels;
  void jumpTo(double offset) {
    for (final position in positions) {
      position.jumpTo(offset);
    }
  }

  /// The browser's own smooth scroll, which has its own timing.
  Future<void> animateTo(
    double offset, {
    required Duration duration,
    required Curve curve,
  }) => Future.wait([
    for (final position in positions)
      position.animateTo(offset, duration: duration, curve: curve),
  ]);
}

enum ScrollPositionAlignmentPolicy {
  explicit,
  keepVisibleAtEnd,
  keepVisibleAtStart,
}

class ScrollPosition extends ChangeNotifier with ScrollMetrics {
  ScrollPosition._(this._view);
  final ScrollableState _view;
  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _view._listen();
  }

  (double, double, double) get _at => switch (_view._element) {
    final element? => scrollAt(element),
    null => (0, 0, 0),
  };
  @override
  double get pixels => _at.$1;
  @override
  double get viewportDimension => _at.$2;
  @override
  double get maxScrollExtent => _at.$3;
  void jumpTo(double offset) => _view._jump(offset);
  Future<void> animateTo(
    double offset, {
    required Duration duration,
    required Curve curve,
  }) => _view._animate(offset, duration);

  /// Brings [object] into view, moving as little as that takes.
  Future<void> ensureVisible(
    RenderObject object, {
    ScrollPositionAlignmentPolicy alignmentPolicy =
        ScrollPositionAlignmentPolicy.explicit,
  }) {
    if (_view._element case final element? when object is RenderBox) {
      final box = object.localToGlobal(Offset.zero) & object.size;
      scrollIntoBox(element, box.top, box.bottom);
    }
    return Future.value();
  }
}

/// What a scroll view stands in: it tells the listeners above what the view
/// does, and is what [Scrollable.maybeOf] finds.
class ScrollHost extends ViewportWidget {
  const ScrollHost({super.key, this.controller, required this.builder});
  final ScrollController? controller;

  /// The scroll view; [told] is to have its `scroll` events, and is null while
  /// nothing asks about them, as in a page no script runs on.
  final Widget Function(BuildContext context, Handler? told) builder;

  @override
  ScrollableState createState() => ScrollableState();
}

/// The one scroll view below a [ScrollHost]. A scroll the code made is told as
/// Flutter tells it; any other is the person's.
class ScrollableState extends State<ScrollHost> {
  late final position = ScrollPosition._(this);

  /// A smooth scroll ends, and a person's, when nothing moves for this long.
  static const _rest = Duration(milliseconds: 150);

  /// Where it was when last told of.
  var _pixels = 0.0;
  var _moving = false;
  var _way = ScrollDirection.idle;
  Timer? _quiet;

  /// The smooth scroll of the code that runs, and where it goes.
  Completer<void>? _run;
  var _goal = 0.0;
  SizeWatch? _sizes;
  (double, double)? _size;

  /// Whether the [position] has a listener.
  var _asked = false;

  void _listen() {
    if (_asked) return;
    _asked = true;
    // Asked for while something builds, as often as not.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  Object? get _element {
    if (!mounted) return null;
    final element = domOf?.call(context);
    return element == null ? null : scrollerIn(element);
  }

  FixedScrollMetrics get _metrics {
    final (pixels, viewport, max) = position._at;
    return FixedScrollMetrics(
      pixels: pixels,
      viewportDimension: viewport,
      maxScrollExtent: max,
    );
  }

  @override
  void initState() {
    super.initState();
    widget.controller?._views.add(this);
    _soon();
  }

  @override
  void didUpdateWidget(ScrollHost old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._views.remove(this);
      widget.controller?._views.add(this);
    }
    _soon();
  }

  @override
  void dispose() {
    widget.controller?._views.remove(this);
    _quiet?.cancel();
    _sizes?.stop();
    super.dispose();
  }

  /// A listener is told of the sizes once the view is laid out.
  void _soon() {
    if (listened(context)) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _measure());
    }
  }

  void _measure() {
    final element = _element;
    if (element == null || !listened(context)) return;
    (_sizes ??= SizeWatch()).watch(sizedIn(element), _measure);
    final (_, viewport, max) = position._at;
    if (_size == (viewport, max)) return;
    _size = (viewport, max);
    ScrollMetricsNotification(
      metrics: _metrics,
      context: context,
    ).dispatch(context);
  }

  void _told() {
    position.notifyListeners();
    widget.controller?._changed();
  }

  void _update(double delta) => ScrollUpdateNotification(
    metrics: _metrics,
    context: context,
    scrollDelta: delta,
  ).dispatch(context);

  void _turn(ScrollDirection way) {
    if (way == _way) return;
    _way = way;
    UserScrollNotification(
      metrics: _metrics,
      context: context,
      direction: way,
    ).dispatch(context);
  }

  void _start() {
    if (_moving) return;
    _moving = true;
    ScrollStartNotification(
      metrics: _metrics,
      context: context,
    ).dispatch(context);
  }

  void _stop() {
    _quiet?.cancel();
    final run = _run;
    _run = null;
    if (_moving) {
      _moving = false;
      ScrollEndNotification(
        metrics: _metrics,
        context: context,
      ).dispatch(context);
      _turn(ScrollDirection.idle);
    }
    run?.complete();
  }

  /// The view's `scroll` event, which comes after every scroll, whoever made it.
  void _scrolled(Object? event) {
    final element = _element;
    if (element == null) return;
    final made = takeSet(element);
    final now = scrollAt(element).$1;
    final delta = now - _pixels;
    _pixels = now;
    if (listened(context)) _measure();
    if (delta.abs() <= .5) return;
    // Where the code put it, which told what there was to tell.
    if (made != null && (made - now).abs() < 1) return _told();
    if (_run != null && delta * (_goal - now + delta) < 0) {
      // Against the way the code was going: the person took over.
      _stop();
    }
    _start();
    if (_run == null) {
      _turn(delta < 0 ? ScrollDirection.forward : ScrollDirection.reverse);
    }
    _update(delta);
    _told();
    if (_run != null && (_goal - now).abs() < 1) return _stop();
    _quiet?.cancel();
    _quiet = Timer(_rest, _stop);
  }

  void _jump(double offset) {
    final element = _element;
    if (element == null) return;
    _stop();
    final before = scrollAt(element).$1;
    scrollTo(element, offset);
    final now = scrollAt(element).$1;
    if (now == before) return;
    _pixels = now;
    _start();
    _update(now - before);
    _stop();
    _told();
  }

  Future<void> _animate(double offset, Duration duration) {
    final element = _element;
    if (element == null) return Future.value();
    final (now, _, max) = scrollAt(element);
    final goal = offset.clamp(0.0, max < 0 ? 0.0 : max).toDouble();
    if (duration == Duration.zero ||
        reducedMotion() ||
        (goal - now).abs() < 1) {
      _jump(goal);
      return Future.value();
    }
    _stop();
    _pixels = now;
    _goal = goal;
    final run = _run = Completer<void>();
    // Should no scroll event come.
    _quiet = Timer(duration > _rest * 2 ? duration : _rest * 2, _stop);
    scrollTo(element, goal, smooth: true);
    return run.future;
  }

  @override
  Widget build(BuildContext context) => _ScrollScope(
    this,
    child: widget.builder(
      context,
      widget.controller != null || _asked || listened(context)
          ? _scrolled
          : null,
    ),
  );
}

class _ScrollScope extends InheritedWidget {
  const _ScrollScope(this.view, {required super.child});
  final ScrollableState view;
  @override
  bool updateShouldNotify(_ScrollScope old) => view != old.view;
}

abstract final class Scrollable {
  /// Brings [context]'s box into view: to the start, the middle or the end for
  /// an [alignment] nearest 0, .5 or 1, and with a policy only as far as it
  /// takes. The page around the list moves with it.
  static Future<void> ensureVisible(
    BuildContext context, {
    double alignment = 0,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
    ScrollPositionAlignmentPolicy alignmentPolicy =
        ScrollPositionAlignmentPolicy.explicit,
  }) {
    if (domOf?.call(context) case final element?) {
      intoView(
        element,
        alignmentPolicy != ScrollPositionAlignmentPolicy.explicit
            ? 'nearest'
            : alignment < .25
            ? 'start'
            : alignment > .75
            ? 'end'
            : 'center',
        smooth: duration != Duration.zero && !reducedMotion(),
      );
    }
    return Future<void>.delayed(duration);
  }

  /// The scroll view [context] is in; null in the page itself, which scrolls
  /// as the document does.
  static ScrollableState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ScrollScope>()?.view;
}

/// The box that takes the room and in it the one that scrolls, which reaches a
/// little past it while it has nothing to scroll (`data-scroll` in the reset).
Widget _scrollBox(
  ScrollController? controller,
  Widget? inner, {
  Map<String, String> attrs = const {},
  Css css = const {},
  Handler? onScroll,
  Handler? onDown,
}) => ScrollHost(
  controller: controller,
  builder: (context, told) => Dom(
    attrs: const {'data-room': '', 'data-tight': ''},
    children: [
      Dom(
        attrs: {'data-scroll': '', ...attrs},
        css: css,
        on: told == null && onScroll == null && onDown == null
            ? null
            : {
                if (told != null || onScroll != null)
                  'scroll': (event) {
                    told?.call(event);
                    onScroll?.call(event);
                  },
                'pointerdown': ?onDown,
              },
        children: [?inner],
      ),
    ],
  ),
);

class SingleChildScrollView extends StatelessWidget {
  const SingleChildScrollView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.controller,
    this.primary,
    this.padding,
    this.child,
  });
  final ScrollController? controller;
  final bool? primary;
  final EdgeInsetsGeometry? padding;
  final Widget? child;
  final Axis scrollDirection;

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);
    final inner = padding == null
        ? child
        : Padding(padding: padding!, child: child);
    if (scrollDirection == Axis.vertical) {
      return _scrollBox(
        controller,
        inner,
        // It goes one way, and what is in it is as high as it asks to be.
        css: {
          'overflow-x': 'hidden',
          '>*|flex-shrink': '0',
          if (!behavior.scrollbars) 'scrollbar-width': 'none',
        },
      );
    }
    final dragged =
        behavior.dragDevices?.contains(PointerDeviceKind.mouse) ?? false;
    return _scrollBox(
      controller,
      inner,
      attrs: const {'data-scroll': 'x'},
      // Flutter gives a view that goes sideways no bar of its own.
      css: {
        'flex-direction': 'row',
        'scrollbar-width': 'none',
        '>*|flex-shrink': '0',
        if (dragged) ...{'user-select': 'none', '-webkit-user-select': 'none'},
      },
      onDown: dragged ? _dragged : null,
    );
  }
}

/// The coasting that goes on, which a new press ends.
var _coasting = 0;

/// A mouse drags what a sideways view shows, and lets it coast.
void _dragged(Object? event) {
  _coasting++;
  final view = mousePressed(event);
  if (view == null) return;
  follow(
    Drag()
      ..axis = Axis.horizontal
      ..onUpdate = (details) {
        scrollSideways(view, details.delta.dx);
      }
      ..onEnd = (details) {
        final turn = _coasting;
        var speed = details.primaryVelocity ?? 0;
        double? last;
        void coast(double now) {
          final passed = last == null ? 16.0 : now - last!;
          last = now;
          if (turn != _coasting || speed.abs() < 40) return;
          scrollSideways(view, speed * passed / 1000);
          speed *= math.exp(-passed / 325);
          nextFrame(coast);
        }

        if (!reducedMotion()) nextFrame(coast);
      },
    event!,
  );
}

/// A list that scrolls. Only the rows near the view are there: see [Windowed].
class ListView extends StatelessWidget {
  ListView({
    super.key,
    this.controller,
    this.padding,
    this.shrinkWrap = false,
    this.primary,
    this.itemExtent,
    this.addAutomaticKeepAlives = true,
    List<Widget> children = const [],
  }) : itemCount = children.length,
       itemBuilder = ((_, i) => children[i]);
  const ListView.builder({
    super.key,
    this.controller,
    this.padding,
    this.shrinkWrap = false,
    this.primary,
    this.itemExtent,
    this.addAutomaticKeepAlives = true,
    required this.itemBuilder,
    required int this.itemCount,
  });
  ListView.separated({
    super.key,
    this.controller,
    this.padding,
    this.shrinkWrap = false,
    this.primary,
    this.addAutomaticKeepAlives = true,
    required Widget? Function(BuildContext, int) itemBuilder,
    required IndexedWidgetBuilder separatorBuilder,
    required int itemCount,
  }) : itemExtent = null,
       itemCount = itemCount == 0 ? 0 : itemCount * 2 - 1,
       itemBuilder = ((context, i) => i.isOdd
           ? separatorBuilder(context, i ~/ 2)
           : itemBuilder(context, i ~/ 2));
  final ScrollController? controller;
  final EdgeInsetsGeometry? padding;
  final bool shrinkWrap;
  final bool? primary;
  final double? itemExtent;

  /// A row far from the view goes, unless it holds the focus or a selection.
  final bool addAutomaticKeepAlives;
  final Widget? Function(BuildContext context, int index) itemBuilder;
  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final to = controller;
    final extent = itemExtent;
    final view = Windowed(
      count: itemCount,
      extent: extent,
      offset: to?.initialScrollOffset ?? 0,
      item: (context, i) {
        final row = Builder(
          builder: (context) => itemBuilder(context, i) ?? const Dom(),
        );
        return extent == null ? row : SizedBox(height: extent, child: row);
      },
      box: (context, mark, onScroll, rows, _) {
        final list = Dom(
          attrs: {'data-rows': mark},
          css: const {'>*|flex-shrink': '0'},
          children: rows,
        );
        return _scrollBox(
          to,
          padding == null ? list : Padding(padding: padding!, child: list),
          attrs: const {'data-window': ''},
          onScroll: onScroll,
        );
      },
    );
    return shrinkWrap
        ? Flex(
            direction: Axis.vertical,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Flexible(child: view)],
          )
        : SizedBox.expand(child: view);
  }
}

/// Takes the room it is offered and holds its child to a share of it.
class FractionallySizedBox extends StatelessWidget {
  const FractionallySizedBox({
    super.key,
    this.widthFactor,
    this.heightFactor,
    this.alignment = Alignment.center,
    this.child,
  });
  final double? widthFactor, heightFactor;
  final AlignmentGeometry alignment;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final at = alignment.resolve(TextDirection.ltr);
    return Dom(
      fill: true,
      tall: heightFactor != null,
      // Where its parent does not stretch it, it is no wider than its share,
      // and the parent places it (see settle).
      attrs: {if (widthFactor != null) 'data-share': ''},
      css: {
        if (widthFactor != null) 'align-items': Alignment.flex(at.x),
        if (heightFactor != null) 'justify-content': Alignment.flex(at.y),
      },
      children: [
        Dom(
          // A height of the share is the child's height.
          attrs: {if (heightFactor != null) 'data-tight': ''},
          css: {
            if (widthFactor case final share?)
              'width': '${cssNum(share * 100)}%',
            if (heightFactor case final share?)
              'height': '${cssNum(share * 100)}%',
          },
          children: [?child],
        ),
      ],
    );
  }
}

class AspectRatio extends StatelessWidget {
  const AspectRatio({super.key, required this.aspectRatio, this.child});
  final double aspectRatio;
  final Widget? child;
  @override
  Widget build(BuildContext context) => Dom(
    css: {'aspect-ratio': cssNum(aspectRatio), 'width': '100%'},
    fill: true,
    children: [?child],
  );
}

abstract class ImageProvider {
  const ImageProvider();
  String get url;
}

class AssetImage extends ImageProvider {
  const AssetImage(this.assetName);
  final String assetName;
  @override
  String get url => assetName;
}

enum BoxFit { fill, contain, cover, fitWidth, fitHeight, none, scaleDown }

class Image extends StatelessWidget {
  const Image({
    super.key,
    required this.image,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.semanticLabel,
    this.excludeFromSemantics = false,
  });
  final ImageProvider image;
  final double? width, height;
  final bool excludeFromSemantics;
  final BoxFit fit;
  final Alignment alignment;
  final String? semanticLabel;
  @override
  Widget build(BuildContext context) => Dom(
    tag: 'img',
    attrs: {
      'src': image.url,
      'alt': excludeFromSemantics ? '' : semanticLabel ?? '',
      if (width != null) 'width': cssNum(width!),
      if (height != null) 'height': cssNum(height!),
    },
    css: {
      'width': width == null ? '100%' : px(width!),
      'height': height == null ? '100%' : px(height!),
      if (width != null || height != null) 'flex-shrink': '0',
      'object-fit': switch (fit) {
        BoxFit.fill => 'fill',
        BoxFit.cover => 'cover',
        BoxFit.contain => 'contain',
        BoxFit.scaleDown => 'scale-down',
        BoxFit.none => 'none',
        _ => throw UnsupportedError('Image: $fit'),
      },
      if (alignment == Alignment.topCenter) 'object-position': 'top',
    },
  );
}

enum DecorationPosition { background, foreground }
