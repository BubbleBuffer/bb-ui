// Maps the node names of the parity scenarios to bb_ui widgets. To cover a
// new component, add one entry to [registry]; nothing else knows its name.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

typedef Json = Map<String, Object?>;

/// The intent every scenario control sends: a value intent, logged by name.
class ProbeIntent extends ValueIntent {
  const ProbeIntent(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

/// What a scenario run shares with the widgets it builds.
class RunContext {
  RunContext({
    required this.log,
    required this.disabled,
    required this.opens,
    required this.opener,
  });

  /// Adds a line to the log of the frame being recorded.
  final void Function(String line) log;

  /// Intents that have no enabled handler.
  final Set<String> disabled;

  /// What an intent opens: `showPopover`, `showModalPanel` or `showConfirm`.
  final Json opens;

  /// The context and global rectangle of the control that opens a route.
  final (BuildContext, Rect) Function() opener;

  final List<void Function()> disposers = [];

  void disposeAll() {
    for (final d in disposers) {
      d();
    }
    disposers.clear();
  }
}

/// The Action behind every [ProbeIntent].
class ProbeAction extends Action<ProbeIntent> {
  ProbeAction(this.run);
  final RunContext run;

  @override
  bool isEnabled(ProbeIntent intent) {
    final value = intent.value;
    final colon = value.indexOf(':');
    return !run.disabled.contains(value) &&
        !(colon > 0 && run.disabled.contains(value.substring(0, colon)));
  }

  @override
  Object? invoke(ProbeIntent intent) {
    run.log(intent.value);
    final open = run.opens[intent.value];
    if (open is Json) openRoute(run, open);
    return null;
  }
}

/// Shows the route of an `opens` entry; its result is logged when it closes.
void openRoute(RunContext run, Json spec) {
  final (context, rect) = run.opener();
  final kind = spec.keys.single;
  final props = spec[kind]! as Json;
  void result(Object? v) => run.log('result ${v ?? 'null'}');
  switch (kind) {
    case 'showPopover':
      showPopover<String>(
        context,
        rect,
        (c) => buildNode(c, props['child'], run),
      ).then(result);
    case 'showModalPanel':
      showModalPanel<String>(
        context,
        (c) => buildNode(c, props['child'], run),
        width: _num(props, 'width') ?? Widths.content,
        height: _num(props, 'height') ?? Heights.dialog,
        shrink: props['shrink'] == true,
      ).then(result);
    case 'showConfirm':
      showConfirm(
        context,
        title: _str(props, 'title')!,
        message: _str(props, 'message'),
        confirmLabel: _str(props, 'confirmLabel')!,
        cancelLabel: _str(props, 'cancelLabel') ?? 'Cancel',
        danger: props['danger'] == true,
        sideBySide: props['sideBySide'] == true,
      ).then(result);
    default:
      throw ArgumentError('Unknown route: $kind');
  }
}

String? _str(Json p, String k) => p[k] as String?;
double? _num(Json p, String k) => (p[k] as num?)?.toDouble();
int? _int(Json p, String k) => (p[k] as num?)?.toInt();
bool _bool(Json p, String k) => p[k] == true;
Key? _key(Json p) =>
    p['key'] == null ? null : ValueKey<String>(p['key']! as String);

Intent _intent(Json p) {
  final s = p['intent']! as String;
  return s.startsWith('pick:')
      ? PickIntent<String>(s.substring(5))
      : ProbeIntent(s);
}

T _enum<T extends Enum>(List<T> values, Json p, String k, T fallback) {
  final name = p[k] as String?;
  return name == null ? fallback : values.byName(name);
}

Ico? _ico(Json p, String k) {
  final name = p[k] as String?;
  return name == null ? null : Ico.values.byName(name);
}

ControlSize _size(Json p, ControlSize fallback) =>
    _enum(ControlSize.values, p, 'size', fallback);

Color? _color(BuildContext context, Json p, String k) {
  final name = p[k] as String?;
  return name == null ? null : colorRoles[name]!(context.colors);
}

/// Every colour role of [AppColors], by name. The scenarios and the token
/// export use the same list.
final Map<String, Color Function(AppColors)> colorRoles = {
  'bgPrimary': (c) => c.bgPrimary,
  'bgSecondary': (c) => c.bgSecondary,
  'bgTertiary': (c) => c.bgTertiary,
  'bgElevated': (c) => c.bgElevated,
  'bgHover': (c) => c.bgHover,
  'bgPressed': (c) => c.bgPressed,
  'bgSelectedBlock': (c) => c.bgSelectedBlock,
  'textSelection': (c) => c.textSelection,
  'textPrimary': (c) => c.textPrimary,
  'textSecondary': (c) => c.textSecondary,
  'textTertiary': (c) => c.textTertiary,
  'textDisabled': (c) => c.textDisabled,
  'iconPrimary': (c) => c.iconPrimary,
  'iconSecondary': (c) => c.iconSecondary,
  'iconTertiary': (c) => c.iconTertiary,
  'border': (c) => c.border,
  'borderSubtle': (c) => c.borderSubtle,
  'borderStrong': (c) => c.borderStrong,
  'borderTranslucent': (c) => c.borderTranslucent,
  'divider': (c) => c.divider,
  'accent': (c) => c.accent,
  'accentHover': (c) => c.accentHover,
  'inlineCodeBg': (c) => c.inlineCodeBg,
  'inlineCodeText': (c) => c.inlineCodeText,
  'overlay': (c) => c.overlay,
  'desk': (c) => c.desk,
  'stage': (c) => c.stage,
  'accentInk': (c) => c.accentInk,
  'onAccent': (c) => c.onAccent,
  'focus': (c) => c.focus,
  'thread': (c) => c.thread,
  'threadStrong': (c) => c.threadStrong,
  'okBg': (c) => c.okBg,
  'infoBg': (c) => c.infoBg,
  'attnBg': (c) => c.attnBg,
  'dangerBg': (c) => c.dangerBg,
  'pawBg': (c) => c.pawBg,
  'darkRail': (c) => c.darkRail,
  'darkRail2': (c) => c.darkRail2,
  'darkRailInk': (c) => c.darkRailInk,
  'darkRailMuted': (c) => c.darkRailMuted,
  'darkRailLine': (c) => c.darkRailLine,
};

/// The shadow roles of [AppColors].
final Map<String, List<BoxShadow> Function(AppColors)> shadowRoles = {
  'shadow': (c) => c.shadow,
  'shadowHover': (c) => c.shadowHover,
  'shadowStack': (c) => c.shadowStack,
};

/// Every role of the type scale, by name.
final Map<String, TypeSpec Function(TypeScale)> typeRoles = {
  'pageTitle': (t) => t.pageTitle,
  'display': (t) => t.display,
  'h1': (t) => t.h1,
  'h2': (t) => t.h2,
  'h3': (t) => t.h3,
  'title': (t) => t.title,
  'body': (t) => t.body,
  'item': (t) => t.item,
  'ui': (t) => t.ui,
  'uiSmall': (t) => t.uiSmall,
  'caption': (t) => t.caption,
  'micro': (t) => t.micro,
  'code': (t) => t.code,
  'codeSmall': (t) => t.codeSmall,
};

typedef NodeBuilder = Widget Function(
  BuildContext context,
  Json props,
  RunContext run,
);

/// Builds the widget of a scenario node: an object with one key, the
/// component, and its props as the value.
Widget buildNode(BuildContext context, Object? node, RunContext run) {
  final map = node! as Json;
  final name = map.keys.single;
  final build = registry[name];
  if (build == null) throw ArgumentError('No builder for $name');
  return build(context, (map[name] ?? <String, Object?>{}) as Json, run);
}

List<Widget> _children(BuildContext c, Json p, RunContext run) => [
  for (final n in (p['children'] as List<Object?>? ?? const []))
    buildNode(c, n, run),
];

Widget? _child(BuildContext c, Json p, String k, RunContext run) =>
    p[k] == null ? null : buildNode(c, p[k], run);

VoidCallback? _callback(RunContext run, Json p, String name) =>
    _bool(p, name) ? () => run.log(name) : null;

ValueChanged<T>? _valueCallback<T>(RunContext run, Json p, String name) =>
    _bool(p, name) ? (v) => run.log('$name $v') : null;

(TextEditingController, FocusNode) _fieldState(RunContext run, Json p) {
  final controller = TextEditingController(text: _str(p, 'text'));
  final focus = FocusNode();
  run.disposers
    ..add(controller.dispose)
    ..add(focus.dispose);
  return (controller, focus);
}

final Map<String, NodeBuilder> registry = {
  // Layout only.
  'Text': (c, p, run) =>
      Text(_str(p, 'text')!, style: ts(c.type.ui, c.colors.textPrimary)),
  'Box': (c, p, run) => SizedBox(
    width: _num(p, 'width'),
    height: _num(p, 'height'),
    child: _child(c, p, 'child', run),
  ),
  'Column': (c, p, run) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: _num(p, 'gap') ?? 0,
    children: _children(c, p, run),
  ),
  'Row': (c, p, run) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: _num(p, 'gap') ?? 0,
    children: _children(c, p, run),
  ),
  // Buttons.
  'PrimaryButton': (c, p, run) => Button.primary(
    key: _key(p),
    label: _str(p, 'label')!,
    intent: _intent(p),
    size: _size(p, ControlSize.xl),
    icon: _ico(p, 'icon'),
    expand: _bool(p, 'expand'),
    keyHint: _str(p, 'keyHint'),
    touchTarget: false,
  ),
  'SecondaryButton': (c, p, run) => Button(
    key: _key(p),
    label: _str(p, 'label')!,
    intent: _intent(p),
    size: _size(p, ControlSize.xl),
    icon: _ico(p, 'icon'),
    tone: _bool(p, 'danger') ? ButtonTone.danger : ButtonTone.neutral,
    expand: _bool(p, 'expand'),
    keyHint: _str(p, 'keyHint'),
    touchTarget: false,
  ),
  'TextBtn': (c, p, run) => Button.quiet(
    label: _str(p, 'label')!,
    key: _key(p),
    intent: _intent(p),
    size: _size(p, ControlSize.sm),
    color: _color(c, p, 'color'),
    icon: _ico(p, 'icon'),
    keyHint: _str(p, 'keyHint'),
    touchTarget: false,
  ),
  'IconBtn': (c, p, run) => Button.icon(
    _ico(p, 'icon')!,
    key: _key(p),
    intent: _intent(p),
    size: _size(p, ControlSize.sm),
    glyph: _enum(IconSize.values, p, 'glyph', IconSize.lg),
    color: _color(c, p, 'color'),
    radius: _num(p, 'radius') ?? Radii.md,
    selected: _bool(p, 'selected'),
    width: _num(p, 'width'),
    semanticLabel: _str(p, 'semanticLabel'),
    tooltip: _str(p, 'tooltip'),
    command: _str(p, 'command'),
    touchTarget: false,
  ),
  'DialogButton': (c, p, run) {
    final height = _num(p, 'height');
    final filled = _bool(p, 'filled');
    return Button(
      key: _key(p),
      label: _str(p, 'label')!,
      intent: _intent(p),
      fill: filled,
      outline: !filled,
      tone: !filled
          ? ButtonTone.neutral
          : _color(c, p, 'color') == null
          ? ButtonTone.accent
          : ButtonTone.danger,
      size: height == null
          ? c.metrics.control
          : ControlSize.values.firstWhere((s) => s.height >= height),
      expand: true,
      touchTarget: false,
    );
  },

  // Menus.
  'MenuSurface': (c, p, run) => MenuSurface(
    key: _key(p),
    radius: _num(p, 'radius'),
    padding: _num(p, 'padding') == null
        ? null
        : EdgeInsets.all(_num(p, 'padding')!),
    width: _num(p, 'width'),
    child: _child(c, p, 'child', run)!,
  ),
  'MenuHeader': (c, p, run) => MenuHeader(_str(p, 'text')!),
  'MenuItem': (c, p, run) => MenuItem(
    key: _key(p),
    label: _str(p, 'label')!,
    detail: _str(p, 'detail'),
    intent: _intent(p),
    icon: _ico(p, 'icon'),
    leading: _child(c, p, 'leading', run),
    trailing: _child(c, p, 'trailing', run),
    selected: _bool(p, 'selected'),
    danger: _bool(p, 'danger'),
    onHover: _callback(run, p, 'onHover'),
    firstLine: _bool(p, 'firstLine'),
    enabled: p['enabled'] != false,
    closesMenu: _bool(p, 'closesMenu'),
  ),
  'MenuSeparator': (c, p, run) => const MenuSeparator(),
  'TabStrip': (c, p, run) => TabStrip<String>(
    value: _str(p, 'value')!,
    intent: (v) => ProbeIntent('${_str(p, 'intent')!}:$v'),
    semanticLabel: _str(p, 'semanticLabel'),
    tabs: [
      for (final t in (p['tabs'] as List<Object?>? ?? const []).cast<Json>())
        TabOption<String>(
          value: t['value']! as String,
          label: _str(t, 'label')!,
          icon: _ico(t, 'icon'),
          count: (t['count'] as num?)?.toInt(),
          key: t['key'] == null ? null : ValueKey<String>(t['key']! as String),
        ),
    ],
  ),
  'ResizeHandle': (c, p, run) => ResizeHandle(
    axis: _enum(Axis.values, p, 'axis', Axis.horizontal),
    onDragStart: _callback(run, p, 'onDragStart'),
    onDragUpdate: _valueCallback<double>(run, p, 'onDragUpdate'),
    onDragEnd: _valueCallback<bool>(run, p, 'onDragEnd'),
    onNudge: _valueCallback<double>(run, p, 'onNudge'),
    onEven: _callback(run, p, 'onEven'),
    dragging: _bool(p, 'dragging'),
    semanticLabel: _str(p, 'semanticLabel') ?? 'Resize panes',
  ),
  'MenuList': (c, p, run) {
    // Dart takes the header as a string; a scenario may give a MenuHeader.
    final header = p['header'];
    final text = header is Json
        ? (header['MenuHeader']! as Json)['text']! as String
        : header as String?;
    return MenuList(
      key: _key(p),
      width: _num(p, 'width') ?? Widths.menu,
      header: text,
      children: _children(c, p, run),
    );
  },
  'AppTooltip': (c, p, run) => AppTooltip(
    key: _key(p),
    label: _str(p, 'label')!,
    shortcut: _str(p, 'shortcut'),
    command: _str(p, 'command'),
    child: _child(c, p, 'child', run)!,
  ),

  // Dialogs.
  'ConfirmBox': (c, p, run) => ConfirmBox(
    key: _key(p),
    title: _str(p, 'title')!,
    message: _str(p, 'message'),
    confirmLabel: _str(p, 'confirmLabel')!,
    cancelLabel: _str(p, 'cancelLabel') ?? 'Cancel',
    danger: _bool(p, 'danger'),
    sideBySide: _bool(p, 'sideBySide'),
    onDone: _valueCallback<bool>(run, p, 'onDone') ?? (_) {},
  ),

  // Fields.
  'FieldFrame': (c, p, run) => FieldFrame(
    key: _key(p),
    height: _num(p, 'height'),
    padding: _num(p, 'padding') == null
        ? const EdgeInsets.symmetric(horizontal: Space.sm)
        : EdgeInsets.symmetric(horizontal: _num(p, 'padding')!),
    child: _child(c, p, 'child', run)!,
  ),
  'InputBox': (c, p, run) => InputBox(
    key: _key(p),
    height: _num(p, 'height'),
    child: _child(c, p, 'child', run)!,
  ),
  'PlainField': (c, p, run) {
    final (controller, focus) = _fieldState(run, p);
    final role = typeRoles[_str(p, 'style') ?? 'ui']!(c.type);
    return PlainField(
      key: _key(p),
      controller: controller,
      focusNode: focus,
      style: ts(role, c.colors.textPrimary),
      placeholder: _str(p, 'placeholder') ?? '',
      onChanged: _valueCallback<String>(run, p, 'onChanged'),
      onSubmitted: _valueCallback<String>(run, p, 'onSubmitted'),
      autofocus: _bool(p, 'autofocus'),
      semanticLabel: _str(p, 'semanticLabel'),
      leading: _ico(p, 'leading'),
      minLines: _int(p, 'minLines'),
      maxLines: _int(p, 'maxLines') ?? 1,
      readOnly: _bool(p, 'readOnly'),
    );
  },
  'SystemInsets': (c, p, run) => SystemInsets(
    color: _color(c, p, 'color')!,
    child: _child(c, p, 'child', run)!,
  ),
  'ObscuredField': (c, p, run) {
    final (controller, focus) = _fieldState(run, p);
    return Field(
      key: _key(p),
      controller: controller,
      focusNode: focus,
      placeholder: _str(p, 'placeholder') ?? 'Passphrase',
      autofocus: _bool(p, 'autofocus'),
      onChanged: _valueCallback<String>(run, p, 'onChanged'),
      onSubmitted: _valueCallback<String>(run, p, 'onSubmitted'),
      semanticLabel: _str(p, 'semanticLabel'),
      obscured: true,
      size: c.metrics.listRow,
    );
  },
  'SearchField': (c, p, run) {
    final (controller, focus) = _fieldState(run, p);
    return SearchField(
      key: _key(p),
      controller: controller,
      focusNode: focus,
      placeholder: _str(p, 'placeholder'),
      onChanged: _valueCallback<String>(run, p, 'onChanged') ?? (_) {},
    );
  },
};

/// The command shortcuts the scenarios know: `probe` is Ctrl+K.
List<SingleActivator>? commandShortcuts(String id) => id == 'probe'
    ? const [SingleActivator(LogicalKeyboardKey.keyK, control: true)]
    : null;
