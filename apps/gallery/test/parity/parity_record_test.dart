// Runs the shared parity scenarios (parity/scenarios) against the real bb_ui
// widgets and records what they do and look like (parity/reference). It is
// tagged `parity`, so the normal test run skips it; CI runs it in its own job
// and compares the result with the committed files.

@Tags(['parity'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'extract.dart';
import 'registry.dart';
import 'tokens_export.dart';

/// Where the recording goes: PARITY_OUT as an environment variable or a
/// dart-define, else parity/reference of the repository.
final String _out =
    Platform.environment['PARITY_OUT'] ??
    const String.fromEnvironment(
      'PARITY_OUT',
      defaultValue: '../../parity/reference',
    );
const _scenarios = '../../parity/scenarios';

const _stageSize = [400.0, 300.0];
const _defaultThemes = ['light', 'dark', 'touch', 'pawth', 'pawth-dark'];
const _shotKey = ValueKey<String>('parity-shot');

/// The pictures of the scenarios, from parity/, beside what the app ships.
class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => key.startsWith('assets/shot')
      ? Future.value(
          ByteData.sublistView(File('../../parity/$key').readAsBytesSync()),
        )
      : rootBundle.load(key);
}

void _writeJson(String relative, Object data) {
  final file = File('$_out/$relative')..parent.createSync(recursive: true);
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(data)}\n',
  );
}

void main() {
  setUpAll(() {
    EditableText.debugDeterministicCursor = true;
    final out = Directory(_out);
    if (out.existsSync()) {
      final shots = Directory('$_out/shots');
      if (shots.existsSync()) shots.deleteSync(recursive: true);
      for (final f in out.listSync().whereType<File>()) {
        if (f.path.endsWith('.json')) f.deleteSync();
      }
    }
  });
  tearDownAll(() => EditableText.debugDeterministicCursor = false);

  test('tokens.json holds every token', () {
    final missing = missingTokens();
    expect(
      missing,
      isEmpty,
      reason:
          'Add these to tokens_export.dart (one list per token class): '
          '$missing',
    );
    _writeJson('tokens.json', exportTokens());
  });

  final files =
      Directory(_scenarios)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final scenario = jsonDecode(file.readAsStringSync()) as Json;
    final component = scenario['component']! as String;
    group(component, () {
      final recorded = <String, List<Json>>{};
      for (final c in (scenario['cases']! as List<Object?>).cast<Json>()) {
        final name = c['name']! as String;
        testWidgets(name, (tester) async {
          recorded[name] = await _Recorder(tester, component, c).record();
        });
      }
      tearDownAll(
        () => _writeJson('$component.json', {
          'component': component,
          'cases': recorded,
        }),
      );
    });
  }
}

void _collectKeys(Object? v, Set<String> out) {
  if (v is Map) {
    for (final e in v.entries) {
      if (e.key == 'key' && e.value is String) {
        out.add(e.value! as String);
      } else {
        _collectKeys(e.value, out);
      }
    }
  } else if (v is List) {
    for (final e in v) {
      _collectKeys(e, out);
    }
  }
}

const _keys = {
  'Tab': LogicalKeyboardKey.tab,
  'Enter': LogicalKeyboardKey.enter,
  'Space': LogicalKeyboardKey.space,
  'Escape': LogicalKeyboardKey.escape,
  'Backspace': LogicalKeyboardKey.backspace,
  'ArrowUp': LogicalKeyboardKey.arrowUp,
  'ArrowDown': LogicalKeyboardKey.arrowDown,
  'ArrowLeft': LogicalKeyboardKey.arrowLeft,
  'ArrowRight': LogicalKeyboardKey.arrowRight,
  'Home': LogicalKeyboardKey.home,
  'End': LogicalKeyboardKey.end,
};
const _modifiers = {
  'Shift': LogicalKeyboardKey.shiftLeft,
  'Ctrl': LogicalKeyboardKey.controlLeft,
  'Alt': LogicalKeyboardKey.altLeft,
  'Meta': LogicalKeyboardKey.metaLeft,
};

/// Runs one case: the first frame in every theme, and the steps in the first.
class _Recorder {
  _Recorder(this.tester, this.component, this.scenario);
  final WidgetTester tester;
  final String component;
  final Json scenario;

  late final String _case = scenario['name']! as String;
  final List<String> _log = [];
  TestGesture? _mouse;
  Rect? _tapRect;
  BuildContext? _tapContext;
  String _theme = '';
  late RunContext _run;
  bool _started = false;

  Future<List<Json>> record() async {
    final stage = (scenario['stage'] as List<Object?>? ?? _stageSize)
        .map((e) => (e! as num).toDouble())
        .toList();
    final themes = (scenario['themes'] as List<Object?>? ?? _defaultThemes)
        .cast<String>();
    final steps = (scenario['steps'] as List<Object?>? ?? const [])
        .cast<Json>();
    tester.view
      ..physicalSize = Size(stage[0], stage[1])
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final commands = AppTooltip.commandShortcuts;
    AppTooltip.commandShortcuts = commandShortcuts;
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    // Tests draw shadows without blur by default; the shots show real ones.
    debugDisableShadows = false;
    final starts = <Json>[], stepFrames = <Json>[];
    try {
      final text = jsonEncode(scenario);
      if (text.contains('ooltip')) {
        // A tooltip that hid a moment ago shows the next one without delay,
        // by the wall clock. Let the clock pass so every run starts cold.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 400)),
        );
      }
      for (var i = 0; i < themes.length; i++) {
        await _start(themes[i], stage);
        starts.add(await _frame('start'));
        if (i == 0) {
          for (var n = 0; n < steps.length; n++) {
            final name = await _step(steps[n]);
            await _settle();
            stepFrames.add(await _frame('${n + 1}:$name'));
          }
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
      _run.disposeAll();
    } finally {
      debugDefaultTargetPlatformOverride = null;
      debugDisableShadows = true;
      AppTooltip.commandShortcuts = commands;
      semantics.dispose();
    }
    return [...starts, ...stepFrames];
  }

  Future<void> _start(String theme, List<double> stage) async {
    await tester.pumpWidget(const SizedBox.shrink());
    if (_started) _run.disposeAll();
    _started = true;
    _theme = theme;
    _log.clear();
    _tapRect = null;
    _tapContext = null;
    _run = RunContext(
      log: _log.add,
      disabled: ((scenario['disabled'] as List<Object?>?) ?? const [])
          .cast<String>()
          .toSet(),
      opens: (scenario['opens'] as Json?) ?? const {},
      opener: _opener,
    );
    final look = parityThemes.firstWhere((t) => t.name == theme);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _shotKey,
        child: DefaultAssetBundle(
          bundle: _Bundle(),
          child: WidgetsApp(
            color: kMaskOpaque,
            debugShowCheckedModeBanner: false,
            pageRouteBuilder:
                <T>(RouteSettings settings, WidgetBuilder builder) =>
                    PageRouteBuilder<T>(
                      settings: settings,
                      pageBuilder: (context, animation, secondary) =>
                          builder(context),
                    ),
            builder: (context, child) => look.wrap(
              // No scrollbars, as on the web's pages when they are compared: each
              // side draws its own.
              ScrollConfiguration(
                behavior: const ScrollBehavior().copyWith(scrollbars: false),
                child: Actions(
                  actions: <Type, Action<Intent>>{
                    ProbeIntent: ProbeAction(_run),
                  },
                  child: child!,
                ),
              ),
            ),
            home: Builder(
              builder: (context) => ColoredBox(
                key: stageBackground,
                color: context.colors.bgPrimary,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    // Taller than the stage is allowed: the shot clips it.
                    child: OverflowBox(
                      alignment: Alignment.topLeft,
                      maxHeight: double.infinity,
                      child: Builder(
                        builder: (c) => buildNode(c, scenario['child'], _run),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await _settle();
    // A test loads no picture by itself.
    for (final element in find.byType(Image).evaluate().toList()) {
      await tester.runAsync(
        () => precacheImage((element.widget as Image).image, element),
      );
    }
    await _settle();
    if (_mouse == null) {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(-10, -10));
      addTearDown(mouse.removePointer);
      _mouse = mouse;
    }
  }

  Future<void> _settle() async {
    await tester.pump();
    for (var i = 0; i < 300 && tester.binding.hasScheduledFrame; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// The context and rectangle a route is anchored to: the control tapped
  /// last, else the one that has the keyboard focus.
  (BuildContext, Rect) _opener() {
    var context = _tapContext;
    var rect = _tapRect;
    if (context == null || !context.mounted) {
      context = FocusManager.instance.primaryFocus?.context;
      rect = null;
    }
    context ??= tester.element(find.byType(Overlay).first);
    rect ??= globalRectOf(context);
    return (context, rect);
  }

  /// The middle of control [target] (a key, or `label:Text`).
  (Rect, BuildContext?) _find(String target) {
    if (target.startsWith('label:')) {
      final label = target.substring(6);
      final root = _semanticsRoot();
      Rect? found;
      void walk(SemanticsNode node, Matrix4 parent) {
        final m = node.transform == null
            ? parent
            : parent.multiplied(node.transform!);
        if (found == null &&
            !node.isMergedIntoParent &&
            !node.flagsCollection.isHidden &&
            node.label == label) {
          found = MatrixUtils.transformRect(m, node.rect);
        }
        for (final c in node.debugListChildrenInOrder(
          DebugSemanticsDumpOrder.traversalOrder,
        )) {
          walk(c, m);
        }
      }

      walk(root, Matrix4.identity());
      if (found == null) throw StateError('No node labelled "$label"');
      return (found!, null);
    }
    final finder = find.byKey(ValueKey<String>(target));
    if (finder.evaluate().isEmpty) {
      throw StateError('No control keyed "$target"');
    }
    return (tester.getRect(finder.first), tester.element(finder.first));
  }

  SemanticsNode _semanticsRoot() {
    var node = tester.getSemantics(find.byType(WidgetsApp).first);
    while (node.parent != null) {
      node = node.parent!;
    }
    return node;
  }

  Future<void> _point(String? target) async {
    final mouse = _mouse!;
    if (target == null) {
      await mouse.moveTo(const Offset(-10, -10));
      await tester.pump();
      return;
    }
    final (rect, context) = _find(target);
    _tapRect = rect;
    _tapContext = context;
    await mouse.moveTo(rect.center);
    await tester.pump();
  }

  /// Runs one step and returns its name for the frame.
  Future<String> _step(Json step) async {
    final verb = step.keys.single;
    final arg = step[verb];
    final mouse = _mouse!;
    switch (verb) {
      case 'tap':
        await _point(arg! as String);
        await mouse.down(_tapRect!.center);
        await mouse.up();
        return 'tap $arg';
      case 'tapAt':
        final at = (arg! as List<Object?>).cast<num>();
        final p = Offset(at[0].toDouble(), at[1].toDouble());
        _tapRect = null;
        _tapContext = null;
        await mouse.moveTo(p);
        await tester.pump();
        await mouse.down(p);
        await mouse.up();
        return 'tapAt ${at[0]},${at[1]}';
      case 'hover':
        await _point(arg as String?);
        return 'hover ${arg ?? 'off'}';
      case 'press':
        await _point(arg! as String);
        await mouse.down(_tapRect!.center);
        await tester.pump(const Duration(milliseconds: 150));
        return 'press $arg';
      case 'release':
        await mouse.up();
        return 'release';
      case 'type':
        final pair = arg! as List<Object?>;
        final key = pair[0]! as String, text = pair[1]! as String;
        final field = find
            .descendant(
              of: find.byKey(ValueKey<String>(key)),
              matching: find.byType(EditableText),
            )
            .first;
        await tester.enterText(field, text);
        return 'type $key';
      case 'key':
        await _key(arg! as String);
        return 'key $arg';
      case 'pressAt':
        final at = (arg! as List<Object?>).cast<num>();
        final p = Offset(at[0].toDouble(), at[1].toDouble());
        await mouse.moveTo(p);
        await tester.pump();
        await mouse.down(p);
        await tester.pump(const Duration(milliseconds: 150));
        return 'pressAt ${at[0]},${at[1]}';
      case 'moveAt':
        final at = (arg! as List<Object?>).cast<num>();
        await mouse.moveTo(Offset(at[0].toDouble(), at[1].toDouble()));
        await tester.pump();
        return 'moveAt ${at[0]},${at[1]}';
      case 'wait':
        final ms = (arg! as num).toInt();
        for (var t = 0; t < ms; t += 50) {
          await tester.pump(Duration(milliseconds: ms - t < 50 ? ms - t : 50));
        }
        return 'wait $ms';
    }
    throw ArgumentError('Unknown step: $verb');
  }

  Future<void> _key(String chord) async {
    _tapRect = null;
    _tapContext = null;
    final parts = chord.split('+');
    final mods = [for (final m in parts.take(parts.length - 1)) _modifiers[m]!];
    final key = _keys[parts.last]!;
    for (final m in mods) {
      await tester.sendKeyDownEvent(m);
    }
    await tester.sendKeyEvent(key);
    for (final m in mods.reversed) {
      await tester.sendKeyUpEvent(m);
    }
    if (key == LogicalKeyboardKey.enter) {
      // A field takes Enter from the text input system, not as a key event.
      final editable = FocusManager.instance.primaryFocus?.context
          ?.findAncestorStateOfType<EditableTextState>();
      if (editable != null) {
        await tester.testTextInput.receiveAction(
          editable.widget.textInputAction ?? TextInputAction.done,
        );
      }
    }
  }

  Future<Json> _frame(String frame) async {
    final keys = <String>{};
    _collectKeys(scenario['child'], keys);
    _collectKeys(scenario['opens'], keys);
    final ids = <int, String>{};
    for (final k in keys) {
      final field = find.descendant(
        of: find.byKey(ValueKey<String>(k)),
        matching: find.byType(EditableText),
      );
      if (field.evaluate().length == 1) {
        ids[tester.getSemantics(field).id] = k;
      }
    }
    final paint = PaintExtractor().extract(
      tester.renderObject(find.byKey(_shotKey)),
    );
    final semantics = extractSemantics(_semanticsRoot(), ids);
    final safe = frame.replaceAll(RegExp('[^A-Za-z0-9._-]+'), '-');
    final shot = 'shots/$component/$_case.$_theme.$safe.png';
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_shotKey),
    );
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    File('$_out/$shot')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(bytes!);
    final entry = <String, Object?>{
      'frame': frame,
      'theme': _theme,
      'log': List<String>.of(_log),
      'semantics': semantics,
      'paint': paint,
      'shot': shot,
    };
    _log.clear();
    return entry;
  }
}
