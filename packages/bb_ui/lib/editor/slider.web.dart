// BbSlider on the web: the browser's own range input does the pointer and the
// keys, invisible over a drawn track and thumb.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/block.web.dart';
import '../tokens.dart';
import 'slider.dart';

/// Ticks are drawn up to this many steps.
const _ticked = 20;

/// How much of the range an arrow key moves by, as Flutter's slider does: plain,
/// with Alt and with Shift.
const _step = 0.05, _fineStep = 0.01, _coarseStep = 0.1;

Widget _span(Map<String, String> css, [String? ink]) => Dom(
  tag: 'span',
  // Flutter paints the slider as paths: the parity check leaves them to the
  // pictures.
  attrs: {'aria-hidden': 'true', 'data-ink': ?ink, 'data-paint': ''},
  css: {'position': 'absolute', 'pointer-events': 'none', ...css},
);

// A drag on the web is never cancelled.
// Not on the web, BbSlider: onChangeCancel
Widget webBbSlider(BuildContext context, BbSlider slider) {
  final c = context.colors;
  final intent = slider.intent;
  final enabled =
      intent != null && intentHandler(context, intent(slider.value)) != null ||
      slider.onChangeEnd != null;
  final diameter = context.touch ? IconSize.md.px : Sizes.switchThumb;
  final radius = diameter / 2;
  final span = slider.max - slider.min;
  final divisions = slider.divisions;
  final step = divisions == null ? span / 100 : span / divisions;
  final value = slider.value.clamp(slider.min, slider.max).toDouble();
  final part = (value - slider.min) / span;
  String number(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';
  final spoken =
      slider.semanticFormatter?.call(value) ??
      (slider.min == 0 && slider.max == 1
          ? '${(value * 100).round()}%'
          : value == value.roundToDouble()
          ? '${value.round()}'
          : value.toStringAsFixed(1));

  /// The value an arrow key, Home or End leads to, on a step where there are
  /// any.
  double? keyed(({String key, bool shift, bool alt}) pressed) {
    final amount = divisions != null
        ? span / divisions
        : span *
              (pressed.shift
                  ? _coarseStep
                  : pressed.alt
                  ? _fineStep
                  : _step);
    final to = switch (pressed.key) {
      'ArrowRight' || 'ArrowUp' => value + amount,
      'ArrowLeft' || 'ArrowDown' => value - amount,
      'Home' => slider.min,
      'End' => slider.max,
      _ => null,
    };
    if (to == null) return null;
    final held = to.clamp(slider.min, slider.max).toDouble();
    return divisions == null
        ? held
        : slider.min +
              ((held - slider.min) / span * divisions).round() *
                  span /
                  divisions;
  }

  /// The thumb's centre, [at] of the way along.
  String along(double at) =>
      'calc(${px(radius)} + (100% - ${px(diameter)}) * ${cssNum(at)})';
  String middle(double height) => 'calc(50% - ${px(height / 2)})';

  const track = Space.sm;
  // The octagon's share of the height, so the ends are cut evenly.
  final rail = BorderRadius.circular(track * .293);
  Widget strip(Color color, {String? width, String? clip, String? ink}) =>
      _span({
        'left': '0',
        if (width == null) 'right': '0' else 'width': width,
        'top': middle(track),
        'height': px(track),
        'background-color': color.css,
        'clip-path': clip ?? polygon(cutCorners(rail)),
      }, ink);
  final outline = between(
    cutCorners(rail),
    cutCorners(rail, less: Stroke.regular * .586, inset: Stroke.regular),
  );

  Widget octagon(
    double size,
    Color color, {
    double drop = 0,
    String? clip,
    bool shown = true,
    String? ink,
  }) {
    final corner = BorderRadius.circular(size / 2);
    return _span({
      'left': 'calc(${along(part)} - ${px(size / 2)})',
      'top': 'calc(50% - ${px(size / 2 - drop)})',
      'width': px(size),
      'height': px(size),
      'background-color': color.css,
      'display': shown ? 'block' : 'none',
      'clip-path': clip ?? polygon(cutCorners(corner)),
    }, ink);
  }

  /// A line of [width] just inside the cut outline of a box of [size].
  String hoop(double size, double width) {
    final corner = BorderRadius.circular(size / 2);
    return between(
      cutCorners(corner),
      cutCorners(corner, less: width * .586, inset: width),
    );
  }

  Widget input() => Dom(
    tag: 'input',
    attrs: {
      'type': 'range',
      'min': number(slider.min),
      'max': number(slider.max),
      'step': number(step),
      'value': number(value),
      'aria-label': ?slider.semanticLabel,
      'aria-valuetext': spoken,
      if (!enabled) 'disabled': '',
    },
    on: !enabled
        ? null
        : {
            // The keys move by Flutter's steps, not by the browser's.
            'keydown': (event) {
              final pressed = keyPressed(event);
              final next = pressed == null ? null : keyed(pressed);
              if (next == null) return;
              keepFocus(event);
              if (intent != null) intentHandler(context, intent(next))?.call();
              slider.onChangeEnd?.call(next);
            },
            if (intent != null)
              'input': (event) {
                final next = double.parse(eventValue(event)!);
                intentHandler(context, intent(next))?.call();
              },
            if (slider.onChangeEnd != null)
              'change': (event) =>
                  slider.onChangeEnd!(double.parse(eventValue(event)!)),
          },
    css: {
      'position': 'absolute',
      'inset': '0',
      'width': '100%',
      'height': '100%',
      'appearance': 'none',
      'background': 'transparent',
      'opacity': '0',
      'cursor': enabled ? 'pointer' : 'default',
      // The unseen thumb is as wide as the drawn one, so a press lands where
      // it is shown.
      '::-webkit-slider-thumb|appearance': 'none',
      '::-webkit-slider-thumb|width': px(diameter),
      '::-webkit-slider-thumb|height': px(context.metrics.target.height),
    },
  );

  Widget face({bool hovered = false, bool focused = false}) {
    final stroke = !enabled
        ? c.borderStrong
        : hovered
        ? c.accentInk
        : c.edge;
    final edge = enabled ? c.edge : c.borderStrong;
    return Dom(
      fill: true,
      css: {
        'position': 'relative',
        'height': px(context.metrics.target.height),
        'isolation': 'isolate',
      },
      children: [
        strip(enabled ? c.bgTertiary : c.bgSecondary),
        strip(
          enabled ? c.accent : c.textDisabled,
          width: along(part),
          ink: 'mark',
        ),
        if (divisions != null && divisions <= _ticked)
          for (var i = 1; i < divisions; i++)
            _span({
              'left': 'calc(${along(i / divisions)} - ${px(Stroke.hair)})',
              'top': middle(Stroke.hair * 2),
              'width': px(Stroke.hair * 2),
              'height': px(Stroke.hair * 2),
              'border-radius': '50%',
              'background-color': c.palette.knob.css,
            }),
        strip(edge, clip: outline, ink: 'line'),
        octagon(diameter, edge, drop: Space.hair, ink: 'line'),
        octagon(diameter, c.palette.knob, ink: 'line'),
        octagon(
          diameter,
          stroke,
          clip: hoop(diameter, Stroke.bold),
          ink: 'line',
        ),
        octagon(
          diameter + 2 * Sizes.focusGap + Stroke.bold,
          c.focus,
          clip: hoop(diameter + 2 * Sizes.focusGap + Stroke.bold, Stroke.bold),
          shown: focused,
          ink: 'mark',
        ),
        input(),
      ],
    );
  }

  return States(
    rest: face,
    states: {
      ':hover': () => face(hovered: true),
      ':active': () => face(hovered: true),
      ':has(:focus-visible)': () => face(focused: true),
    },
  );
}
