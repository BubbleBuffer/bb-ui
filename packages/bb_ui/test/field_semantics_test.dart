// Each text field is one text-field node with its label and the tap and focus
// actions, also while unfocused.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(600, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 320,
            child: Overlay(
              initialEntries: [OverlayEntry(builder: (_) => child)],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The text-field nodes of the tree.
List<SemanticsNode> _textFields(WidgetTester tester) {
  final found = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    if (node.getSemanticsData().flagsCollection.isTextField) found.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  var root = tester.getSemantics(find.byType(EditableText));
  while (root.parent != null) {
    root = root.parent!;
  }
  visit(root);
  return found;
}

void _expectOneField(
  WidgetTester tester,
  String label, {
  required FocusNode focus,
}) {
  final fields = _textFields(tester);
  expect(fields, hasLength(1));
  final data = fields.single.getSemanticsData();
  expect(data.label, label);
  expect(data.hasAction(SemanticsAction.tap), isTrue);
  expect(data.hasAction(SemanticsAction.focus), isTrue);
  expect(focus.hasFocus, isFalse);
  fields.single.owner!.performAction(fields.single.id, SemanticsAction.focus);
}

void main() {
  testWidgets('SearchField is one text field with tap and focus', (t) async {
    final handle = t.ensureSemantics();
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await _pump(
      t,
      SearchField(
        controller: controller,
        focusNode: focus,
        onChanged: (_) {},
        placeholder: 'Filter chats',
      ),
    );
    _expectOneField(t, 'Filter chats', focus: focus);
    await t.pump();
    expect(focus.hasFocus, isTrue);
    handle.dispose();
  });

  testWidgets('PlainField in a FieldFrame is one text field', (t) async {
    final handle = t.ensureSemantics();
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await _pump(
      t,
      FieldFrame(
        child: PlainField(
          controller: controller,
          focusNode: focus,
          style: const TextStyle(fontSize: 14),
          placeholder: 'Path',
          semanticLabel: 'Folder path',
        ),
      ),
    );
    _expectOneField(t, 'Folder path', focus: focus);
    handle.dispose();
  });

  testWidgets('Tab reaches each FieldFrame in one step, and back', (t) async {
    final handle = t.ensureSemantics();
    final controllers = [TextEditingController(), TextEditingController()];
    final nodes = [FocusNode(), FocusNode()];
    for (var i = 0; i < 2; i++) {
      addTearDown(controllers[i].dispose);
      addTearDown(nodes[i].dispose);
    }
    await _pump(
      t,
      FocusScope(
        autofocus: true,
        child: Column(
          children: [
            for (var i = 0; i < 2; i++)
              FieldFrame(
                child: PlainField(
                  controller: controllers[i],
                  focusNode: nodes[i],
                  style: const TextStyle(fontSize: 14),
                  placeholder: 'Field $i',
                ),
              ),
          ],
        ),
      ),
    );
    await t.pump();
    Future<void> expectFocus(int i) async {
      await t.pump();
      expect(nodes[i].hasPrimaryFocus, isTrue);
      expect(
        t.getSemantics(find.byType(EditableText).at(i)),
        isSemantics(isFocused: true),
      );
    }

    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await expectFocus(0);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await expectFocus(1);
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await expectFocus(0);
    handle.dispose();
  });

  testWidgets('PlainField with a leading icon keeps one text field', (t) async {
    final handle = t.ensureSemantics();
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await _pump(
      t,
      FieldFrame(
        child: PlainField(
          controller: controller,
          focusNode: focus,
          style: const TextStyle(fontSize: 14),
          placeholder: 'Search',
          leading: Ico.search,
        ),
      ),
    );
    _expectOneField(t, 'Search', focus: focus);
    expect(
      t.getTopRight(find.byType(Icon20)).dx,
      lessThan(t.getTopLeft(find.byType(EditableText)).dx),
    );
    handle.dispose();
  });

  testWidgets('an obscured Field is one text field with tap and focus', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await _pump(
      t,
      Field(
        controller: controller,
        focusNode: focus,
        obscured: true,
        placeholder: 'Passphrase',
      ),
    );
    _expectOneField(t, 'Passphrase', focus: focus);
    handle.dispose();
  });
}
