// The shared list keyboard and search: late answers, which row stays active,
// the keys at the ends, and scrolling to rows a lazy list has not built.

import 'dart:async';

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an answer for an older query is dropped', () async {
    final answers = <String, Completer<List<String>>>{};
    final search = ListSearch<String>(
      find: (query) => (answers[query] = Completer()).future,
    );
    addTearDown(search.dispose);
    search
      ..search('a')
      ..search('ab');
    answers['ab']!.complete(['new']);
    await pumpEventQueue();
    answers['a']!.complete(['old']);
    await pumpEventQueue();
    expect(search.items, ['new']);
    expect(search.busy, isFalse);

    search.search('c');
    expect(search.busy, isTrue);
    answers['c']!.completeError('offline');
    await pumpEventQueue();
    expect(search.items, isEmpty);
    expect(search.error, 'offline');
  });

  test('the active row follows its item, a new query starts at the top', () {
    var data = ['b', 'c', 'd'];
    final search = ListSearch<String>(find: (_) => data)..search('');
    addTearDown(search.dispose);
    // Untouched, the first row stays the active one.
    data = ['a', ...data];
    search.refresh();
    expect(search.activeItem, 'a');
    search.move(2);
    data = ['0', ...data];
    search.refresh();
    expect((search.activeItem, search.active), ('c', 3));
    // Gone: the row that took its place.
    data = ['0', 'a', 'b', 'd'];
    search.refresh();
    expect(search.activeItem, 'd');
    search.search('x');
    expect(search.active, 0);
  });

  testWidgets('keys reach every row of a lazy list with uneven rows', (
    tester,
  ) async {
    const count = 200;
    final cursor = ListCursor<int>(items: [for (var i = 0; i < count; i++) i]);
    final reveal = ListReveal();
    final focus = FocusNode();
    addTearDown(cursor.dispose);
    addTearDown(reveal.dispose);
    addTearDown(focus.dispose);
    final picked = <int>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            height: 300,
            child: Focus(
              focusNode: focus,
              autofocus: true,
              onKeyEvent: (_, event) =>
                  cursor.onKey(event, onPick: picked.add, reveal: reveal),
              child: ListView.builder(
                controller: reveal.scroll,
                itemCount: count,
                itemBuilder: (_, i) => RevealRow(
                  reveal: reveal,
                  index: i,
                  child: SizedBox(height: 30 + i % 5 * 20, child: Text('$i')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final list = tester.getRect(find.byType(ListView));
    Future<void> press(LogicalKeyboardKey key, int row) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(cursor.active, row);
      final at = tester.getRect(find.text('$row'));
      expect(at.top, greaterThanOrEqualTo(list.top), reason: '$row');
      expect(at.top, lessThan(list.bottom), reason: '$row');
    }

    await press(LogicalKeyboardKey.pageDown, 8);
    await press(LogicalKeyboardKey.pageDown, 16);
    await press(LogicalKeyboardKey.arrowUp, 15);
    await press(LogicalKeyboardKey.pageUp, 7);
    await press(LogicalKeyboardKey.pageUp, 0);
    await press(LogicalKeyboardKey.arrowUp, count - 1);
    await press(LogicalKeyboardKey.arrowDown, 0);

    // Held, Up stops at the first row instead of going round.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    expect(cursor.active, 0);

    // Held, Enter picks once.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    expect(picked, [0]);
  });
}
