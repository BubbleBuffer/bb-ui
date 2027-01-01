// What changes while something moves, in a browser:
// `dart test -p chrome test/moving_test.dart`.
@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:bb_web_core/browser.dart';
import 'package:bb_web_core/core.dart';
import 'package:bb_web_core/src/pointer_web.dart';
import 'package:test/test.dart';

@JS('bbGive')
external set _give(JSFunction give);

@JS('document.body.innerHTML')
external set _body(String html);

@JS('eval')
external JSAny? _eval(String code);

@JS('document.getElementById')
external JSObject _byId(String id);

int number(String code) => (_eval(code) as JSNumber).toDartInt;

int rules() => (_eval(
  '(() => { const n = (l) => [...l].reduce((a, r) => a + 1 + (r.cssRules ? n(r.cssRules) : 0), 0); return n(document.getElementById("bb").sheet.cssRules); })()',
) as JSNumber).toDartInt;

String computed(String id, String name) => (_eval(
  'getComputedStyle(document.getElementById("$id"))["$name"]',
) as JSString).toDart;

Future<void> frames() => Future<void>.delayed(const Duration(milliseconds: 20));

late void Function(int to) move, choose;

class Page extends StatefulWidget {
  const Page({super.key});
  @override
  State<Page> createState() => _PageState();
}

class _PageState extends State<Page> {
  var at = 0, chosen = 0;
  @override
  Widget build(BuildContext context) {
    move = (to) => setState(() => at = to);
    choose = (to) => setState(() => chosen = to);
    Widget control({bool focused = false}) => Dom(
      tag: 'button',
      attrs: const {'id': 'control'},
      css: {
        'position': 'relative',
        'left': px(at.toDouble()),
        'width': focused ? '99px' : px(10.0 + at),
      },
    );
    return Dom(
      children: [
        States(rest: control, states: {':focus': () => control(focused: true)}),
        Dom(
          attrs: const {'role': 'radiogroup'},
          children: [
            for (var i = 0; i < 2; i++)
              Dom(
                tag: 'button',
                attrs: {
                  'id': 'radio$i',
                  'role': 'radio',
                  'aria-checked': '${chosen == i}',
                },
              ),
          ],
        ),
      ],
    );
  }
}

void main() {
  setUpAll(() async {
    _give = ((JSAny? holder) {}).toJS;
    String radio(int i) =>
        '<button id="radio$i" role="radio" aria-checked="${i == 0}" tabindex="${i == 0 ? 0 : -1}"></button>';
    _body =
        '<style id="bb"></style><div id="app"><div><button id="control"></button>'
        '<div role="radiogroup">${radio(0)}${radio(1)}</div></div></div>';
    attach(() => const Page());
    await frames();
  });

  test(
    'a value that changes adds no rule, and a state still wins over it',
    () async {
      move(1);
      await frames();
      _eval('document.getElementById("control").focus()');
      await frames();
      expect(
        (computed('control', 'left'), computed('control', 'width')),
        ('1px', '99px'),
      );
      final before = rules();
      for (var i = 2; i <= 51; i++) {
        move(i);
        await frames();
      }
      // Other test files run beside this one and may have taken the focus.
      _eval('document.getElementById("control").focus()');
      expect(
        (computed('control', 'left'), computed('control', 'width'), rules()),
        ('51px', '99px', before),
      );
      _eval('document.getElementById("control").blur()');
      expect(computed('control', 'width'), '61px');
    },
  );

  test('the chosen radio button is the group\'s one Tab stop', () async {
    String stops() =>
        (_eval('[radio0.tabIndex, radio1.tabIndex].join()') as JSString).toDart;
    choose(1);
    await frames();
    expect(stops(), '-1,0');
  });

  test(
    'a box is read once a frame, and what scrolls into view is told',
    () async {
      _eval(
        'document.body.insertAdjacentHTML("beforeend", \'<div id="far" style="position:absolute;top:5000px;width:9px;height:9px"></div>\')',
      );
      _eval(
        'window.reads = 0; const read = far.getBoundingClientRect.bind(far); far.getBoundingClientRect = () => (reads++, read())',
      );
      final far = _byId('far');
      for (var i = 0; i < 5; i++) {
        boxSize(far);
      }
      expect(number('reads'), 1);
      var told = 0;
      onSight(() => told++);
      expect(boxSeen(far), false);
      await frames();
      _eval('far.scrollIntoView()');
      await frames();
      await frames();
      expect((boxSeen(far), told), (true, 1));
    },
  );
}
