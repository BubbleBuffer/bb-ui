// Field: its own text and focus, what a screen reader hears, and the states.

import 'dart:ui' show SemanticsValidationResult, Tristate;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// What the overlay shows, so a second pump updates the same field.
final _shown = ValueNotifier<Widget>(const SizedBox());

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  Density density = Density.pointer,
}) {
  _shown.value = child;
  return t.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: density,
      child: WidgetsApp(
        color: AppColors.light.accent,
        builder: (context, _) => Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (_) => Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 320,
                  child: ValueListenableBuilder(
                    valueListenable: _shown,
                    builder: (_, child, _) => child,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

EditableText _editable(WidgetTester t) =>
    t.widget(find.byType(EditableText).first);

void main() {
  testWidgets('keeps its own text and reports it when the focus leaves', (
    t,
  ) async {
    final changes = <String>[], blurs = <String>[], submits = <String>[];
    await _pump(
      t,
      Column(
        children: [
          Field(
            initialValue: 'Ada',
            placeholder: 'Name',
            onChanged: changes.add,
            onBlur: blurs.add,
            onSubmitted: submits.add,
          ),
          const Field(placeholder: 'Other'),
        ],
      ),
    );
    expect(_editable(t).controller.text, 'Ada');
    expect(find.text('Name'), findsNothing);
    await t.enterText(find.byType(EditableText).first, 'Grace');
    await t.pump();
    expect(changes, ['Grace']);
    expect(blurs, isEmpty);
    await t.tap(find.byType(EditableText).last);
    await t.pump();
    expect(blurs, ['Grace']);

    await t.showKeyboard(find.byType(EditableText).first);
    await t.testTextInput.receiveAction(TextInputAction.done);
    expect(submits, ['Grace']);
  });

  testWidgets('is as tall as a button and grows with its lines', (t) async {
    for (final density in [Density.pointer, Density.touch]) {
      await _pump(
        t,
        Row(
          children: [
            const Expanded(child: Field(obscured: true, busy: true)),
            const Button.primary(label: 'Go', intent: Run(null)),
          ],
        ),
        density: density,
      );
      await t.pump(const Duration(seconds: 1));
      expect(
        t.getSize(find.byType(FieldFrame)).height,
        t.getSize(find.widgetWithText(Hover, 'Go')).height,
        reason: '$density',
      );
    }
    double height() => t.getSize(find.byType(FieldFrame)).height;
    await _pump(t, const Field(maxLines: 3));
    final short = height();
    await t.enterText(find.byType(EditableText), 'a\nb\nc');
    await t.pumpAndSettle();
    final three = height();
    expect(three, greaterThan(short));

    // Without a limit it starts at minLines and keeps growing.
    await _pump(t, const Field(minLines: 3, maxLines: null));
    await t.enterText(find.byType(EditableText), 'a');
    await t.pumpAndSettle();
    expect(height(), three);
    await t.enterText(find.byType(EditableText), 'a\n' * 12);
    await t.pumpAndSettle();
    expect(height(), greaterThan(three * 3));
  });

  testWidgets('its label, hint and error belong to the text field', (t) async {
    final semantics = t.ensureSemantics();
    Future<void> pump({String? error}) =>
        _pump(t, Field(label: 'Host', hint: 'Without https', error: error));
    await pump();
    await t.tap(find.byType(EditableText));
    await t.pump();
    var node = t.getSemantics(find.byType(EditableText));
    expect(node.label, 'Host');
    expect(node.hint, 'Without https');
    expect(find.bySemanticsLabel('Host'), findsOneWidget);

    await pump(error: 'Not a host');
    await t.pumpAndSettle();
    node = t.getSemantics(find.byType(EditableText));
    expect(node.hint, 'Not a host');
    expect(
      node.getSemanticsData().validationResult,
      SemanticsValidationResult.invalid,
    );
    expect(_editable(t).focusNode.hasFocus, isTrue, reason: 'still typing');
    expect(find.text('Without https'), findsNothing);
    expect(
      t.getSemantics(find.text('Not a host')),
      isSemantics(label: 'Not a host', isLiveRegion: true),
    );
    semantics.dispose();
  });

  testWidgets('a secret is hidden until shown, and never learned', (t) async {
    final semantics = t.ensureSemantics();
    await _pump(t, const Field(label: 'Password', obscured: true));
    await t.enterText(find.byType(EditableText), 'hunter2');
    await t.pump();
    void expectText({required bool hidden}) {
      final text = _editable(t);
      expect(text.obscureText, hidden);
      expect(text.enableInteractiveSelection, !hidden, reason: 'copy');
      expect(text.enableSuggestions || text.autocorrect, isFalse);
      expect(
        t.getSemantics(find.byType(EditableText)).flagsCollection.isObscured,
        hidden,
      );
      expect(text.focusNode.hasFocus, isTrue);
    }

    expectText(hidden: true);
    await t.tap(find.bySemanticsLabel('Show text'));
    await t.pump();
    expectText(hidden: false);
    await t.tap(find.bySemanticsLabel('Hide text'));
    await t.pump();
    expectText(hidden: true);
    semantics.dispose();
  });

  testWidgets('busy keeps the focus, disabled takes it', (t) async {
    final semantics = t.ensureSemantics();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await _pump(t, Field(focusNode: focus, initialValue: 'Ada'));
    await t.tap(find.byType(EditableText));
    await _pump(t, Field(focusNode: focus, busy: true));
    await t.pump();
    expect(focus.hasFocus, isTrue);
    expect(_editable(t).readOnly, isTrue);
    expect(_editable(t).controller.text, 'Ada');
    expect(find.byType(Spinner), findsOneWidget);

    await _pump(t, Field(focusNode: focus, enabled: false));
    await t.pump();
    expect(focus.hasFocus, isFalse);
    await t.tap(find.byType(EditableText), warnIfMissed: false);
    await t.pump();
    expect(focus.hasFocus, isFalse);
    expect(
      t.getSemantics(find.byType(EditableText)).flagsCollection.isEnabled,
      Tristate.isFalse,
    );
    semantics.dispose();
  });

  testWidgets('an error can leave the hint in place, and the frame can be red '
      'without one', (t) async {
    final handle = t.ensureSemantics();
    SemanticsData node() =>
        t.getSemantics(find.byType(EditableText)).getSemanticsData();
    bool red() => t.widget<FieldFrame>(find.byType(FieldFrame)).danger;
    await _pump(
      t,
      const Field(hint: 'Letters only', error: 'Has a digit', keepHint: true),
    );
    expect(
      t.getTopLeft(find.text('Letters only')).dy,
      lessThan(t.getTopLeft(find.text('Has a digit')).dy),
    );
    expect(node().hint, 'Letters only\nHas a digit');

    await _pump(t, const Field(hint: 'Letters only', invalid: true));
    expect(red(), isTrue);
    expect(find.text('Letters only'), findsOneWidget);
    expect(node().validationResult, SemanticsValidationResult.invalid);
    handle.dispose();
  });

  testWidgets('Labelled sets and announces its texts as a field does', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    for (final error in [null, 'Not a host']) {
      List<Rect> texts() => [
        for (final text in ['Host', error ?? 'Without https'])
          t.getRect(find.text(text)),
      ];
      await _pump(t, Field(label: 'Host', hint: 'Without https', error: error));
      await t.pumpAndSettle();
      final field = texts();
      await _pump(
        t,
        Labelled(
          label: 'Host',
          hint: 'Without https',
          error: error,
          child: Semantics(
            container: true,
            label: 'Control',
            child: SizedBox(height: ControlSize.lg.height),
          ),
        ),
      );
      expect(texts(), field);
      final group = t.getSemantics(find.byKey(const ValueKey(Labelled)));
      expect(group.label, 'Host');
      expect(group.hint, error ?? 'Without https');
      expect(find.bySemanticsLabel('Control'), findsOneWidget);
    }
    expect(
      t.getSemantics(find.text('Not a host')).flagsCollection.isLiveRegion,
      isTrue,
    );
    handle.dispose();
  });

  testWidgets('Esc empties the field, and in an empty one goes on', (t) async {
    final changes = <String>[];
    final text = TextEditingController(), focus = FocusNode();
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    final fields = {
      'Field': Field(
        controller: text,
        focusNode: focus,
        clearOnEscape: true,
        onChanged: changes.add,
      ),
      'SearchField': SearchField(
        controller: text,
        focusNode: focus,
        onChanged: changes.add,
      ),
    };
    for (final MapEntry(key: name, value: field) in fields.entries) {
      var closed = 0;
      changes.clear();
      text.text = 'fox';
      await _pump(
        t,
        CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () => closed++,
          },
          child: field,
        ),
      );
      focus.requestFocus();
      await t.pump();
      await t.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await t.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      await t.sendKeyUpEvent(LogicalKeyboardKey.escape);
      expect(text.text, isEmpty, reason: name);
      expect(changes, [''], reason: name);
      expect(closed, 0, reason: '$name, the key was held');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      expect(closed, 1, reason: name);
    }
  });
}
