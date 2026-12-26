// ignore_for_file: depend_on_referenced_packages

import 'dart:io';

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui_testing/bb_ui_testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class SaveIntent extends Intent {
  const SaveIntent();
}

class CancelIntent extends Intent {
  const CancelIntent();
}

/// A payload Intent: equal when the payload is.
class ItemIntent extends Intent {
  const ItemIntent(this.id);
  final int id;

  @override
  bool operator ==(Object other) => other is ItemIntent && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Equality by identity, as an Intent without `==` has.
class OpenIntent extends Intent {
  const OpenIntent(this.id);
  final int id;
}

/// The same payload with the equality helper.
class RowIntent extends ValueIntent {
  const RowIntent(this.id);
  final int id;

  @override
  List<Object?> get props => [id];
}

class FlagIntent extends Intent {
  const FlagIntent(this.on);
  final bool on;

  @override
  bool operator ==(Object other) => other is FlagIntent && other.on == on;

  @override
  int get hashCode => on.hashCode;
}

Future<void> _pump(WidgetTester tester, List<Widget> children) =>
    tester.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: WidgetsApp(
          color: const Color(0xFFFFFFFF),
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: Column(children: children),
        ),
      ),
    );

List<String> _rules(WidgetTester tester) => [
  for (final f in takeControlInventory(
    tester,
    view: 'fixture',
  ).check().findings)
    f.rule,
];

void main() {
  testWidgets('each rule fires on its fixture and not on a clean view', (
    tester,
  ) async {
    final cases = <String, (List<Widget>, List<String>)>{
      'same action twice': (
        [
          IconBtn(Ico.check, intent: ItemIntent(1), semanticLabel: 'Pick one'),
          TextBtn('Choose', intent: ItemIntent(1)),
        ],
        ['duplicate-action'],
      ),
      'same label, different actions': (
        [
          const TextBtn('Apply', intent: SaveIntent()),
          const PrimaryButton(label: 'Apply', intent: CancelIntent()),
        ],
        ['look-alike'],
      ),
      'same icon, different actions': (
        [
          const IconBtn(Ico.check, intent: SaveIntent(), semanticLabel: 'Save'),
          const IconBtn(
            Ico.check,
            intent: CancelIntent(),
            semanticLabel: 'Cancel',
          ),
        ],
        ['look-alike'],
      ),
      'a toggle and a button on one state': (
        [
          Toggle(value: false, intent: FlagIntent.new),
          const TextBtn('Switch off', intent: FlagIntent(false)),
        ],
        ['toggle-shadow'],
      ),
      'unequal intents of one type that hash by identity': (
        [
          const TextBtn('Open a', intent: OpenIntent(1)),
          const TextBtn('Open b', intent: OpenIntent(2)),
        ],
        ['identity-intent'],
      ),
      'unequal intents of one type with value equality': (
        [
          const TextBtn('Row a', intent: RowIntent(1)),
          const TextBtn('Row b', intent: RowIntent(2)),
        ],
        <String>[],
      ),
      'one Run id with a new function on each control': (
        [
          TextBtn('Get it', intent: Run(() {}, id: 'download')),
          PrimaryButton(
            label: 'Download',
            intent: Run(() {}, id: 'download'),
          ),
          TextBtn('Other', intent: Run(() {}, id: 'other')),
          TextBtn('No id', intent: Run(() {})),
          Toggle(value: false, intent: (on) => Run(() {})),
        ],
        ['duplicate-action'],
      ),
      'distinct controls': (
        [
          IconBtn(Ico.check, intent: ItemIntent(1), semanticLabel: 'First'),
          IconBtn(Ico.close, intent: ItemIntent(2), semanticLabel: 'Second'),
          const TextBtn('Save', intent: SaveIntent()),
          Toggle(value: false, intent: FlagIntent.new),
        ],
        <String>[],
      ),
    };
    for (final MapEntry(key: name, value: (children, expected))
        in cases.entries) {
      await _pump(tester, children);
      expect(_rules(tester), expected, reason: name);
    }
  });

  testWidgets('a menu or palette row may repeat a primary control', (
    tester,
  ) async {
    const save = IconBtn(
      Ico.check,
      intent: SaveIntent(),
      semanticLabel: 'Save',
    );
    const row = MenuItem(label: 'Save', intent: SaveIntent());
    await _pump(tester, [save, const MenuSurface(child: row)]);
    final inventory = takeControlInventory(tester, view: 'menu');
    expect(inventory.controls.map((c) => c.region), ['body', 'menu']);
    expect(inventory.check().findings, isEmpty);

    await _pump(tester, [save, row]);
    expect(_rules(tester), contains('duplicate-action'));
  });

  testWidgets('an allowlist covers a finding and a stale entry fails', (
    tester,
  ) async {
    await _pump(tester, [
      const TextBtn('Apply', intent: SaveIntent()),
      const TextBtn('Apply', intent: CancelIntent()),
    ]);
    final inventory = takeControlInventory(tester, view: 'apply');
    final dir = Directory.systemTemp.createTempSync('control-allowlist');
    addTearDown(() => dir.deleteSync(recursive: true));
    String write(String text) {
      final file = File('${dir.path}/allow.txt')..writeAsStringSync(text);
      return file.path;
    }

    final covered = inventory.check(
      allowlist: write('# why: two buttons, one name\nlook-alike Apply\n'),
    );
    expect(covered.passed, isTrue);
    expect(covered.allowed, hasLength(1));

    final stale = inventory.check(
      allowlist: write('look-alike Apply\nduplicate-action SaveIntent\n'),
    );
    expect(stale.passed, isFalse);
    expect(stale.stale, ['duplicate-action SaveIntent']);

    final scoped = inventory.check(
      allowlist: write('[other-view] look-alike Apply\n'),
    );
    expect(scoped.findings, hasLength(1));
    expect(scoped.stale, isEmpty);

    expect(
      () => expectDistinctControls(inventory, reportDirectory: dir.path),
      throwsA(isA<TestFailure>()),
    );
    expect(File('${dir.path}/apply.md').existsSync(), isTrue);
    expect(File('${dir.path}/apply.json').existsSync(), isTrue);
  });
}
