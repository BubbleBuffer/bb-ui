// One case of the parity scenarios, on a stage like the Flutter recorder's.
// What the kit reports goes to the console, where the runner reads it.
import 'dart:convert';

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import 'cases.g.dart';
// The node widgets the Flutter recorder builds too.
import 'nodes.dart';

/// `Component.case.profile`; set before the page is built.
String shown = '';

const title = 'parity';

Json _scenarioCase() {
  final [component, name, ...] = shown.split('.');
  final scenario = (jsonDecode(scenarios) as List<Object?>)
      .cast<Json>()
      .firstWhere((s) => s['component'] == component);
  return (scenario['cases']! as List<Object?>).cast<Json>().firstWhere(
    (c) => c['name'] == name,
  );
}

Widget page() => _Stage(_scenarioCase());

class _Stage extends StatelessWidget implements NodeHost {
  const _Stage(this.scenario);
  final Json scenario;

  @override
  void Function(String line) get log => _log;

  static void _log(String line) => print(line);

  @override
  Widget child(BuildContext context, Object? node) {
    final MapEntry(:key, :value) = (node! as Json).entries.single;
    final build = sharedNodes[key];
    if (build == null)
      throw UnsupportedError('No parity node $key in parity/nodes.dart');
    return build(context, (value ?? <String, Object?>{}) as Json, this);
  }

  // A navigator in the stage, for a part that opens a route, as the recorder
  // has one. The stage's colour stands around it: the runner takes the page's
  // first box for the stage, which is no part of what is compared.
  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFF000000),
    pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
        PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
    builder: (context, navigator) => AppTheme.profile(
      profile: shown.endsWith('.pawth')
          ? ThemeProfile.pawth
          : ThemeProfile.standard,
      dark: MediaQuery.platformBrightnessOf(context) == Brightness.dark,
      density: Density.forPlatform(defaultTargetPlatform),
      child: Actions(
        actions: <Type, Action<Intent>>{
          ProbeIntent: _ProbeAction(
            (scenario['disabled'] as List<Object?>? ?? const []).cast<String>(),
          ),
        },
        child: Builder(
          builder: (context) =>
              ColoredBox(color: context.colors.bgPrimary, child: navigator),
        ),
      ),
    ),
    home: Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.all(_inset),
        child: Builder(builder: (context) => child(context, scenario['child'])),
      ),
    ),
  );

  static const _inset = 24.0;
}

/// As the recorder's: logs the intent by name, which `disabled` may turn off.
class _ProbeAction extends Action<ProbeIntent> {
  _ProbeAction(this.disabled);
  final List<String> disabled;

  @override
  bool isEnabled(ProbeIntent intent) {
    final value = intent.value;
    final colon = value.indexOf(':');
    return !disabled.contains(value) &&
        !(colon > 0 && disabled.contains(value.substring(0, colon)));
  }

  @override
  Object? invoke(ProbeIntent intent) {
    print(intent.value);
    return null;
  }
}
