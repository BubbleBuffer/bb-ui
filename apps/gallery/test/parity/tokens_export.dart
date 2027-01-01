// The resolved tokens of the kit, as parity/reference/tokens.json, and the
// check that the hand-written lists below miss no field of the token source.

import 'dart:io';

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import 'extract.dart' show hex;
import 'registry.dart';

/// A look the scenarios run in.
class ParityTheme {
  const ParityTheme(this.name, this.profile, this.dark, this.density);
  final String name;
  final ThemeProfile profile;
  final bool dark;
  final Density density;

  /// The theme the kit itself builds for this look.
  AppTheme get theme => AppTheme.profile(
    profile: profile,
    dark: dark,
    density: density,
    child: const SizedBox.shrink(),
  );

  Widget wrap(Widget child) => AppTheme.profile(
    profile: profile,
    dark: dark,
    density: density,
    child: child,
  );
}

final List<ParityTheme> parityThemes = [
  ParityTheme('light', ThemeProfile.standard, false, Density.pointer),
  ParityTheme('dark', ThemeProfile.standard, true, Density.pointer),
  ParityTheme('touch', ThemeProfile.standard, false, Density.touch),
  ParityTheme('pawth', ThemeProfile.pawth, false, Density.pointer),
  ParityTheme('pawth-dark', ThemeProfile.pawth, true, Density.pointer),
];

/// Token numbers are written as they are; [normalize] drops zero fractions.
num n(num v) => v;

List<Json> _shadowList(List<BoxShadow> shadows) => [
  for (final s in shadows)
    {
      'color': hex(s.color),
      'x': n(s.offset.dx),
      'y': n(s.offset.dy),
      'blur': n(s.blurRadius),
      'spread': n(s.spreadRadius),
    },
];

Object _corners(BorderRadius r) {
  final c = [r.topLeft.x, r.topRight.x, r.bottomRight.x, r.bottomLeft.x];
  return c.every((v) => v == c.first) ? n(c.first) : [for (final v in c) n(v)];
}

Json _themeJson(ParityTheme t) {
  final theme = t.theme;
  final colors = theme.colors;
  final type = theme.type;
  final m = theme.metrics;
  return {
    'colors': {
      for (final e in colorRoles.entries) e.key: hex(e.value(colors)),
      for (final e in shadowRoles.entries) e.key: _shadowList(e.value(colors)),
    },
    'type': {
      for (final e in typeRoles.entries)
        e.key: {
          'size': n(e.value(type).size),
          'line': n(e.value(type).line),
          'weight': n(e.value(type).weight.axis),
        },
    },
    'metrics': {
      'row': n(m.row.height),
      'listRow': n(m.listRow.height),
      'tallRow': n(m.tallRow),
      'field': n(m.field.height),
      'control': n(m.control.height),
      'block': n(m.block.height),
      'blockPadX': n(m.blockPadX),
      'target': n(m.target.height),
      'icon': n(m.icon.px),
      'iconSmall': n(m.iconSmall.px),
      'iconGap': n(m.iconGap),
      'padX': n(m.padX),
      'insetX': n(m.insetX),
    },
    'shape': {
      'ctl': _corners(theme.shape.ctl),
      'field': _corners(theme.shape.field),
      'panel': _corners(theme.shape.panel),
    },
  };
}

List<Object> _cubic(Cubic c) => [n(c.a), n(c.b), n(c.c), n(c.d)];

Json _scales() => {
  'Space': {
    'hair': Space.hair,
    'xxs': Space.xxs,
    'xs': Space.xs,
    'sm': Space.sm,
    'md': Space.md,
    'lg': Space.lg,
    'xl': Space.xl,
    'xxl': Space.xxl,
    'xxxl': Space.xxxl,
  },
  'ControlSize': {for (final s in ControlSize.values) s.name: n(s.height)},
  'IconSize': {for (final s in IconSize.values) s.name: n(s.px)},
  'Stroke': {
    'hair': Stroke.hair,
    'regular': Stroke.regular,
    'bold': Stroke.bold,
    'seam': Stroke.seam,
  },
  'Alpha': {
    'tint': Alpha.tint,
    'wash': Alpha.wash,
    'muted': Alpha.muted,
    'strong': Alpha.strong,
  },
  'Widths': {
    'label': Widths.label,
    'stat': Widths.stat,
    'tile': Widths.tile,
    'card': Widths.card,
    'popover': Widths.popover,
    'menu': Widths.menu,
    'tooltip': Widths.tooltip,
    'panel': Widths.panel,
    'dialog': Widths.dialog,
    'picker': Widths.picker,
    'notice': Widths.notice,
    'form': Widths.form,
    'sheet': Widths.sheet,
    'palette': Widths.palette,
    'content': Widths.content,
  },
  'Heights': {
    'list': Heights.list,
    'dialog': Heights.dialog,
    'dialogMin': Heights.dialogMin,
    'preview': Heights.preview,
    'previewMin': Heights.previewMin,
    'log': Heights.log,
    'tile': Heights.tile,
  },
  'Sizes': {
    'dot': Sizes.dot,
    'bullet': Sizes.bullet,
    'barWidth': Sizes.barWidth,
    'barHeight': Sizes.barHeight,
    'edge': Sizes.edge,
    'checkbox': Sizes.checkbox,
    'tile': Sizes.tile,
    'tileSmall': Sizes.tileSmall,
    'emptyMark': Sizes.emptyMark,
    'pill': Sizes.pill,
    'switchWidth': Sizes.switchWidth,
    'switchHeight': Sizes.switchHeight,
    'switchThumb': Sizes.switchThumb,
    'grabWidth': Sizes.grabWidth,
    'grabHeight': Sizes.grabHeight,
    'labelColumn': Sizes.labelColumn,
    'qr': Sizes.qr,
    'qrQuietZone': Sizes.qrQuietZone,
    'sparkline': Sizes.sparkline,
    'rule': Sizes.rule,
    'selectionHandle': Sizes.selectionHandle,
    'focusGap': Sizes.focusGap,
    'displayMap': Sizes.displayMap,
    'dockItem': Sizes.dockItem,
    'dockLabelled': Sizes.dockLabelled,
    'arrowKeyWidth': Sizes.arrowKeyWidth,
    'arrowKeyHeight': Sizes.arrowKeyHeight,
    'latchDot': Sizes.latchDot,
    'latchBar': Sizes.latchBar,
    'partTile': Sizes.partTile,
    'partPicture': Sizes.partPicture,
  },
  'Radii': {
    'sm': Radii.sm,
    'md': Radii.md,
    'lg': Radii.lg,
    'sheet': Radii.sheet,
    'ctl': _corners(Radii.ctl),
    'field': _corners(Radii.field),
    'panel': _corners(Radii.panel),
    'pill': _corners(Radii.pill),
  },
  'Weight': {for (final w in Weight.values) w.name: n(w.axis)},
  'Motion': {
    'pressDown': Motion.pressDown.inMilliseconds,
    'fast': Motion.fast.inMilliseconds,
    'standard': Motion.standard.inMilliseconds,
    'sheet': Motion.sheet.inMilliseconds,
    'wiggle': Motion.wiggle.inMilliseconds,
    'hoverDelay': Motion.hoverDelay.inMilliseconds,
    'linger': Motion.linger.inMilliseconds,
    'confirm': Motion.confirm.inMilliseconds,
    'toast': Motion.toast.inMilliseconds,
    'toastAction': Motion.toastAction.inMilliseconds,
    'warm': Motion.warm.inMilliseconds,
    'spin': Motion.spin.inMilliseconds,
    'failure': Motion.failure.inMilliseconds,
    'ease': _cubic(Motion.ease),
    'settle': _cubic(Motion.settle),
  },
  'Layout': {
    'contentWidth': Layout.contentWidth,
    'textWidth': Layout.textWidth,
    'blockPaddingX': Layout.blockPaddingX,
    'blockRowGap': Layout.blockRowGap,
    'textBlockHeight': Layout.textBlockHeight,
    'topbarHeight': Layout.topbarHeight,
    'sidebarWidth': Layout.sidebarWidth,
    'railWidth': Layout.railWidth,
    'sidebarRowHeight': Layout.sidebarRowHeight,
    'handleOffset': Layout.handleOffset,
    'gutter': Layout.gutter,
    'keyboardToolbarHeight': Layout.keyboardToolbarHeight,
    'minTapTarget': Layout.minTapTarget,
    'listRowHeight': Layout.listRowHeight,
    'indent': Layout.indent,
    'paletteTop': Layout.paletteTop,
    'paletteHeight': Layout.paletteHeight,
    'sheetHeight': Layout.sheetHeight,
  },
  'SizeClass': {
    'mediumWidth': SizeClass.mediumWidth,
    'expandedWidth': SizeClass.expandedWidth,
  },
};

/// The private opsz clamp of the display face is read from the source.
Json _fonts(String source) {
  double constant(String name) {
    final m = RegExp('$name = ([0-9.]+)').firstMatch(source);
    if (m == null) throw StateError('$name not found in the token source');
    return double.parse(m.group(1)!);
  }

  final sample = tsDisplay(TypeScale.pointer.h1, kMaskOpaque);
  final wdth = sample.fontVariations!.firstWhere((v) => v.axis == 'wdth');
  return {
    'sans': sansFamily,
    'mono': monoFamily,
    'display': displayFamily,
    'monoFallback': monoFallback,
    'displayTracking':
        (sample.letterSpacing! / sample.fontSize! * 1e6).round() / 1e6,
    'displayWidth': n(wdth.value),
    'opsz': {'min': constant('_opszMin'), 'max': constant('_opszMax')},
  };
}

/// Where the token source lives, relative to apps/gallery.
const tokenSource = '../../packages/bb_tokens/lib/tokens.dart';

Object? _normalize(Object? v) {
  if (v is double && v == v.roundToDouble()) return v.round();
  if (v is Map) {
    return <String, Object?>{
      for (final e in v.entries) e.key as String: _normalize(e.value),
    };
  }
  if (v is List) return [for (final e in v) _normalize(e)];
  return v;
}

/// Every token of every look, as written to tokens.json.
Json exportTokens() => _normalize({
  'themes': {for (final t in parityThemes) t.name: _themeJson(t)},
  'scales': _scales(),
  'fonts': _fonts(File(tokenSource).readAsStringSync()),
}) as Json;

// ---------------------------------------------------------------------------
// The completeness check. Dart has no reflection, so the lists above are
// written by hand; this reads the token source and names what they miss.
// ---------------------------------------------------------------------------

/// The text between the braces of the declaration that starts with [header].
String _body(String source, String header) {
  final start = source.indexOf(header);
  if (start < 0) throw StateError('$header not found in the token source');
  final open = source.indexOf('{', start);
  var depth = 0;
  for (var i = open; i < source.length; i++) {
    if (source[i] == '{') depth++;
    if (source[i] == '}' && --depth == 0) return source.substring(open + 1, i);
  }
  throw StateError('$header is not closed');
}

List<String> _splitTop(String s) {
  final parts = <String>[];
  var depth = 0, last = 0;
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if ('([{<'.contains(ch)) depth++;
    if (')]}>'.contains(ch)) depth--;
    if (ch == ',' && depth == 0) {
      parts.add(s.substring(last, i));
      last = i + 1;
    }
  }
  parts.add(s.substring(last));
  return parts;
}

/// The names declared by the statements of [body] that start with [prefix]
/// (`final` fields or `static const` values), commas and types included.
Set<String> _declared(String body, RegExp statement) {
  final names = <String>{};
  for (final m in statement.allMatches(body)) {
    for (final piece in _splitTop(m.group(1)!)) {
      final p = piece.trim();
      final name =
          RegExp(r'^(\w+)\s*(=|$)').firstMatch(p)?.group(1) ??
          RegExp(r'^[\w<>?,. ]+?\s+(\w+)\s*(=|$)').firstMatch(p)?.group(1);
      if (name != null) names.add(name);
    }
  }
  return names;
}

final _finalFields = RegExp(r'^\s*final\s+([^;(]+);', multiLine: true);
final _staticValues = RegExp(
  r'^\s*static\s+(?:const|final)\s+([^;]+);',
  multiLine: true,
);

/// Members of a token class that are not tokens of their own.
const _notTokens = {
  'Space': {'steps'},
  'Motion': {'easing'},
  'AppColors': {
    'dark',
    'page',
    'palette',
    'light',
    'darkTheme',
    'pawthLight',
    'pawthDark',
  },
};

Set<String> _enumValues(String source, String header) {
  final body = _body(source, header);
  final end = body.indexOf(';');
  final list = end < 0 ? body : body.substring(0, end);
  return {
    for (final m in RegExp(r'^\s*(\w+)\(', multiLine: true).allMatches(list))
      m.group(1)!,
  };
}

/// Names the export lacks, per token class. Empty when it is complete.
Map<String, Set<String>> missingTokens() {
  final source = File(tokenSource).readAsStringSync();
  final tokens = exportTokens();
  final themes = tokens['themes']! as Json;
  final light = themes['light']! as Json;
  final scales = tokens['scales']! as Json;
  final missing = <String, Set<String>>{};

  void compare(String what, Set<String> declared, Iterable<String> exported) {
    final gap = declared.difference(exported.toSet());
    if (gap.isNotEmpty) missing[what] = gap;
  }

  final colorFields = _declared(
    _body(source, 'class AppColors {'),
    _finalFields,
  ).difference(_notTokens['AppColors']!);
  compare('AppColors', colorFields, (light['colors']! as Json).keys);

  compare(
    'TypeScale',
    _declared(_body(source, 'class TypeScale {'), _finalFields),
    (light['type']! as Json).keys,
  );
  compare(
    'Metrics',
    _declared(_body(source, 'class Metrics {'), _finalFields),
    (light['metrics']! as Json).keys,
  );
  compare(
    'Shapes',
    _declared(_body(source, 'class Shapes {'), _finalFields),
    (light['shape']! as Json).keys,
  );

  for (final name in [
    'Space',
    'Stroke',
    'Alpha',
    'Widths',
    'Heights',
    'Sizes',
    'Radii',
    'Motion',
    'Layout',
  ]) {
    final header =
        name == 'Space' ||
            name == 'Stroke' ||
            name == 'Alpha' ||
            name == 'Widths' ||
            name == 'Heights' ||
            name == 'Sizes'
        ? 'abstract final class $name {'
        : 'class $name {';
    compare(
      name,
      _declared(
        _body(source, header),
        _staticValues,
      ).difference(_notTokens[name] ?? const {}),
      (scales[name]! as Json).keys,
    );
  }
  compare(
    'SizeClass',
    _declared(_body(source, 'enum SizeClass {'), _staticValues),
    (scales['SizeClass']! as Json).keys,
  );
  for (final name in ['ControlSize', 'IconSize', 'Weight']) {
    compare(
      name,
      _enumValues(source, 'enum $name {'),
      (scales[name]! as Json).keys,
    );
  }
  return missing;
}
