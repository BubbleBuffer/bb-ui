// Pressable on the web: a button or a link. Its builder runs once for each
// state; what they differ in becomes CSS, so a pointer runs no Dart.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../tokens.dart';
import 'block.web.dart';
import 'hover.dart';
import 'pressable.dart';
import 'run_tracker.dart';

/// A name tap presses the only control under [control], or focuses the first.
void web$Pressable$pressName(FocusNode control) => control.press();

// The names and the glyph are for ControlMark and the tooltip's shortcut hint,
// which the web does not draw.
// Not on the web, Pressable: label, shortcut, command, icon

// Which control this is serves the kit's own probes, which the web has none of.
// Not on the web, Pressable: control
Widget webPressable(BuildContext context, Pressable pressable) =>
    _WebPressable(pressable);

/// The button below opens (or with [action] `hide`, closes) the popover [id];
/// with [modal] it is a `<dialog>` instead, opened as a modal one or, with
/// [action] `close`, closed. The browser does it, also before the script is
/// there.
class PopoverInvoker extends InheritedWidget {
  const PopoverInvoker({
    super.key,
    required this.id,
    this.action,
    this.alone = false,
    this.modal = false,
    required super.child,
  });
  final String id;
  final String? action;
  final bool modal;

  /// Whether that is all the button does: it then asks for no script.
  final bool alone;

  @override
  bool updateShouldNotify(PopoverInvoker old) =>
      old.id != id ||
      old.action != action ||
      old.alone != alone ||
      old.modal != modal;
}

/// The control below is a link to the part [part] of the page it stands on:
/// the browser follows it by itself, so it needs no script.
class PartLink extends InheritedWidget {
  const PartLink({
    super.key,
    required this.part,
    this.current = false,
    required super.child,
  });
  final String part;

  /// Whether the written page marks it as the part being read.
  final bool current;

  @override
  bool updateShouldNotify(PartLink old) =>
      old.part != part || old.current != current;
}

class _WebPressable extends StatefulWidget {
  const _WebPressable(this.pressable);
  final Pressable pressable;
  @override
  State<_WebPressable> createState() => _WebPressableState();
}

class _WebPressableState extends State<_WebPressable> {
  late final _runs = RunTracker()..addListener(_changed);
  bool _failed = false;
  bool _listening = false;

  void _changed() => setState(() {});

  void _fail() => setState(() => _failed = true);

  @override
  void dispose() {
    _runs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.pressable;
    if (w.onLongPress != null || w.onSecondaryTap != null) {
      throw UnsupportedError(
        'Pressable long or secondary press (${w.control})',
      );
    }
    if (!_listening) {
      _listening = true;
      _runs.failures.addListener(_fail);
    }
    final intent = w.intent;
    _runs.current = w.isValue ? null : intent;
    final answered = w.enabled ? _runs.handler(context, intent) : null;
    // What is picked where the control asks is then run, as in Flutter.
    final handler = answered == null || w.choose == null
        ? answered
        : () async {
            final picked = await w.choose!(context);
            if (picked != null && mounted)
              _runs.handler(context, picked)?.call();
          };
    final running = _runs.runs(_runs.current);
    final busy = w.busy || running;
    final partLink = context.dependOnInheritedWidgetOfExactType<PartLink>();
    final part = partLink?.part;
    final href = w.linkUrl ?? (part == null ? null : Uri(fragment: part));
    final link = href != null;
    final enabled = handler != null && !busy;
    final interactive = enabled || link;
    final c = context.colors;
    final corners = pressCorners(context, w.radius, w.borderRadius);

    Color over(Color tint) => w.depth > 0 && w.background != null
        ? Color.alphaBlend(tint, w.background!)
        : tint;

    Widget face({
      bool hovered = false,
      bool pressed = false,
      bool focused = false,
    }) {
      final down = pressed && interactive;
      final hover = hovered && interactive;
      final background = down
          ? (w.pressedBackground ?? over(c.bgPressed))
          : w.selected
          ? (w.selectedColor ?? c.bgHover)
          : hover
          ? (w.hoverBackground ?? w.hoverColor ?? over(c.bgHover))
          : w.background;
      final lifted = w.depth > 0
          ? 0.0
          : down
          ? 1.0
          : hover
          ? -w.lift
          : 0.0;
      final sunk = w.depth > 0 && (down || w.held || running) ? 1.0 : 0.0;
      // Shown while the keyboard is on the block.
      final ring = focusRingLayer(context, corners, shown: focused);
      final child = w.builder(
        context,
        PressableState(
          enabled: enabled,
          hovered: hovered,
          focused: focused,
          selected: w.selected,
          busy: busy,
        ),
      );
      final box = Container(
        decoration: BlockDecoration(
          color: background,
          borderRadius: corners,
          border: w.border,
          depth: w.depth,
          press: w.depth > 0 ? AlwaysStoppedAnimation(sunk) : null,
          patch: w.selected ? w.patch : null,
          boxShadow: hover ? (w.hoverShadow ?? w.shadow) : w.shadow,
        ),
        child: Transform.translate(
          offset: Offset(0, w.depth * sunk),
          child: Padding(padding: w.padding, child: child),
        ),
      );
      final identifier = ControlMark.identifierOf(w.controlKey, intent);
      final invoker = context
          .dependOnInheritedWidgetOfExactType<PopoverInvoker>();
      final popover = invoker != null && !invoker.modal ? invoker : null;
      final dialog = invoker != null && invoker.modal ? invoker : null;
      // Read-only content is not a disabled button, as in Flutter.
      final content =
          !link &&
          w.intent == null &&
          invoker == null &&
          !w.link &&
          w.toggled == null &&
          w.checked == null;
      return Dom(
        tag: link
            ? 'a'
            : content
            ? 'div'
            : 'button',
        passes: true,
        attrs: {
          if (link) 'href': '$href' else if (!content) 'type': 'button',
          // Its reach takes no room, as in Flutter, for the parity check.
          if (w.reachTarget) 'data-reach': '',
          'aria-label': ?w.semanticLabel,
          'title': ?w.tooltip,
          'data-id': ?identifier,
          // A link that acts here has no address.
          if (w.link && !link) 'role': 'link',
          if (w.toggled != null) ...{
            'role': 'switch',
            'aria-checked': '${w.toggled}',
          },
          if (w.checked != null) ...{
            'role': w.oneOfMany ? 'radio' : 'checkbox',
            'aria-checked': '${w.checked}',
          },
          if (w.selected || w.selectable)
            link ? 'aria-current' : 'aria-pressed': '${w.selected}',
          if (partLink?.current ?? false) 'aria-current': 'true',
          if (w.expanded != null) 'aria-expanded': '${w.expanded}',
          if (busy) 'aria-busy': 'true',
          if (!link && !content && !enabled) 'disabled': '',
          if (_failed) 'data-failed': '',
          'data-eased': '',
          'popovertarget': ?popover?.id,
          'popovertargetaction': ?popover?.action,
          'commandfor': ?dialog?.id,
          if (dialog != null) 'command': dialog.action ?? 'show-modal',
        },
        on: handler == null || part != null || (invoker?.alone ?? false)
            ? null
            : {
                // A menu's button takes the focus, which the menu gives back.
                if (invoker == null) 'mousedown': keepTyping,
                'click': (event) {
                  if (_failed) setState(() => _failed = false);
                  (w.wrapHandler?.call(handler) ?? handler)();
                },
              },
        css: {
          // A finger's press lands on the control from the whole of its target,
          // as TouchArea's does.
          if (w.touchTarget && context.touch) ...{
            '::before|content': '""',
            '::before|position': 'absolute',
            '::before|top': '50%',
            '::before|left': '50%',
            // A switch is narrower than a finger even where it shares a line.
            '::before|width': w.reachTarget || w.wideTarget || w.toggled != null
                ? 'max(100%,${px(context.metrics.target.height)})'
                : '100%',
            '::before|height': 'max(100%,${px(context.metrics.target.height)})',
            '::before|transform': 'translate(-50%,-50%)',
          },
          'position': 'relative',
          'cursor': interactive ? 'pointer' : 'default',
          'transform': 'translate(0,${px(lifted)})',
          '--ease': '${Motion.fast.inMilliseconds}ms ${Motion.ease.css}',
        },
        children: [box, ring],
      );
    }

    final control = States(
      rest: face,
      states: {
        ':hover': () => face(hovered: true),
        ':active': () => face(pressed: true, hovered: true),
        ':focus-visible': () => face(focused: true),
      },
    );
    final node = w.focusNode;
    final focusable = node == null
        ? control
        : Focus(focusNode: node, child: control);
    if (!w.touchTarget || w.reachTarget) return focusable;
    // A finger gets the target's height; the control keeps its own look.
    final target = context.metrics.target.height;
    return Dom(
      css: context.touch
          ? {
              'display': 'flex',
              'justify-content': 'center',
              'min-height': px(target),
              if (w.wideTarget) 'min-width': px(target),
            }
          : {'display': 'contents'},
      children: [focusable],
    );
  }
}

/// A cut ring around a whole box, for where the keyboard is. It is shown as
/// [shown] says, or by a style of the caller's.
Dom focusRingLayer(BuildContext context, BorderRadius corners, {bool? shown}) =>
    Dom(
      tag: 'span',
      attrs: const {'aria-hidden': 'true', 'data-ring': ''},
      css: {
        'position': 'absolute',
        'inset': px(-(Sizes.focusGap + Stroke.bold / 2)),
        if (shown != null) 'display': shown ? 'block' : 'none',
        'pointer-events': 'none',
        'container-type': 'size',
      },
      children: [
        Dom(
          tag: 'span',
          css: {
            'position': 'absolute',
            'inset': '0',
            'background-color': context.colors.focus.css,
            'clip-path': _ring(corners),
          },
        ),
      ],
    );

/// The line between a cut box grown by the gap and the line, and one inside
/// it: around the outside, then around the inside, which even-odd leaves out.
final _rings = <BorderRadius, String>{};

String _ring(BorderRadius corners) => _rings[corners] ??= _cutRing(corners);

String _cutRing(BorderRadius corners) {
  const grow = Radius.circular(Sizes.focusGap);
  final outer = BorderRadius.only(
    topLeft: corners.topLeft + grow,
    topRight: corners.topRight + grow,
    bottomLeft: corners.bottomLeft + grow,
    bottomRight: corners.bottomRight + grow,
  );
  return between(
    cutCorners(outer, unit: 'cqmin'),
    cutCorners(
      outer,
      less: Stroke.bold * .586,
      inset: Stroke.bold,
      unit: 'cqmin',
    ),
  );
}
