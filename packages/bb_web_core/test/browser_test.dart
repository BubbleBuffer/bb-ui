// What only a browser shows. Run with `dart test -p chrome test/browser_test.dart`.
@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:bb_web_core/browser.dart';
import 'package:bb_web_core/core.dart';
import 'package:test/test.dart';

/// What a written page's head gives the script: the events kept until then.
@JS('bbGive')
external set _give(JSFunction give);

@JS('document.body.innerHTML')
external set _body(String html);

@JS('document.querySelector')
external _Element? _find(String selectors);

extension type _Element(JSObject _) implements JSObject {
  external String get textContent;
  external _Style get style;
}

extension type _Style(JSObject _) implements JSObject {
  external set width(String width);
}

Future<void> until(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

final node = FocusNode();
late void Function() open;

class Page extends StatefulWidget {
  const Page({super.key});
  @override
  State<Page> createState() => _PageState();
}

class _PageState extends State<Page> {
  var shown = false;
  @override
  Widget build(BuildContext context) {
    open = () => setState(() => shown = true);
    return Dom(
      children: [
        Focus(
          focusNode: node,
          child: const Dom(tag: 'input'),
        ),
        Dom(
          attrs: const {'id': 'box'},
          css: const {'width': '300px'},
          children: [
            LayoutBuilder(
              builder: (context, box) => Dom(
                attrs: const {'id': 'said'},
                text: !shown
                    ? 'Closed'
                    : box.maxWidth < 400
                    ? 'Narrow'
                    : 'Wide',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

void main() {
  // As the page is written: the box says the same at every width.
  setUpAll(() async {
    _give = ((JSAny? holder) {}).toJS;
    _body =
        '<style id="bb"></style><div id="app"><div><input data-focus="f0"><div id="box" style="width:300px">'
        '<div style="display:contents" data-through><div id="said">Closed</div></div></div></div></div>';
    attach(() => const Page());
    await until(() => _find('#app[data-ready]') != null);
  });

  test('a focus node is told of the focus, and unfocus takes it away', () {
    node.requestFocus();
    expect((node.hasFocus, _find('input:focus') != null), (true, true));
    node.unfocus();
    expect((node.hasFocus, _find('input:focus') != null), (false, false));
  });

  test('a box that was the same at every width as written is measured when asked, and followed', () async {
    open();
    await until(() => _find('#said')!.textContent != 'Closed');
    expect(_find('#said')!.textContent, 'Narrow');
    _find('#box')!.style.width = '600px';
    await until(() => _find('#said')!.textContent == 'Wide');
    expect(_find('#said')!.textContent, 'Wide');
  });
}
