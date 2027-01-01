// EditableText over the browser's own field. Run with
// `dart test -p chrome test/editable_test.dart`.
@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:bb_web_core/browser.dart';
import 'package:bb_web_core/core.dart';
import 'package:test/test.dart';

@JS('bbGive')
external set _give(JSFunction give);

@JS('document.body.innerHTML')
external set _body(String html);

@JS('document.querySelector')
external _Element _find(String selectors);

@JS('Event')
extension type _Event._(JSObject _) implements JSObject {
  external factory _Event(String type);
}

@JS('KeyboardEvent')
extension type _Key._(JSObject _) implements JSObject {
  external factory _Key(String type, JSObject options);
}

extension type _Element(JSObject _) implements JSObject {
  external String get value;
  external set value(String text);
  external bool hasAttribute(String name);
  external bool dispatchEvent(JSObject event);
}

final words = TextEditingController(), number = TextEditingController();
final wordsFocus = FocusNode(), numberFocus = FocusNode();
final changed = <String>[], submitted = <String>[];

const _ink = Color(0xff000000);

class Page extends StatelessWidget {
  const Page({super.key});
  @override
  Widget build(BuildContext context) => Dom(
    children: [
      EditableText(
        controller: words,
        focusNode: wordsFocus,
        style: const TextStyle(),
        cursorColor: _ink,
        backgroundCursorColor: _ink,
        maxLines: 4,
        minLines: 1,
      ),
      EditableText(
        controller: number,
        focusNode: numberFocus,
        style: const TextStyle(),
        cursorColor: _ink,
        backgroundCursorColor: _ink,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: changed.add,
        onSubmitted: submitted.add,
      ),
    ],
  );
}

void type(_Element field, String text) {
  field.value = text;
  field.dispatchEvent(_Event('input'));
}

void main() {
  late _Element area, input;

  setUpAll(() async {
    _give = ((JSAny? holder) {}).toJS;
    _body =
        '<style id="bb"></style><div id="app"><div><textarea></textarea>'
        '<input></div></div>';
    area = _find('textarea');
    // Typed into before the script ran.
    area.value = 'typed early';
    attach(() => const Page());
    for (var i = 0; i < 100 && !_find('#app').hasAttribute('data-ready'); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    input = _find('input');
  });

  test('what was typed before the script ran is kept, and told', () {
    expect(area.value, 'typed early');
    area.dispatchEvent(_Event('input'));
    expect(words.text, 'typed early');
  });

  test('what the code sets is written into the field', () {
    words.text = 'by the code';
    expect(area.value, 'by the code');
    words.clear();
    expect(area.value, '');
  });

  test('a formatter has its say over what is typed', () {
    type(input, '1a2');
    expect((input.value, number.text, changed.join()), ('12', '12', '12'));
    // Nothing of it is kept: no change to tell of.
    type(input, '12b');
    expect((input.value, changed.join()), ('12', '12'));
  });

  test('Enter submits a line, but not the one that ends a composition', () {
    for (final code in [229, 13]) {
      input.dispatchEvent(
        _Key(
          'keydown',
          {'key': 'Enter', 'keyCode': code, 'bubbles': true}.jsify()!
              as JSObject,
        ),
      );
    }
    expect(submitted, ['12']);
  });
}
