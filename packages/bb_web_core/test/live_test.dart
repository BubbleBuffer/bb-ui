// What the browser builds again, run in the VM: it retains the elements.
import 'dart:async';

import 'package:bb_web_core/core.dart';
import 'package:bb_web_core/src/live.dart';
import 'package:bb_web_core/src/node.dart';
import 'package:test/test.dart';

class Shared extends InheritedWidget {
  const Shared(this.value, {super.key, required super.child});
  final int value;
  @override
  bool updateShouldNotify(Shared old) => old.value != value;
}

late void Function(void Function()) outer, inner;
var turn = 0;

class Parent extends StatefulWidget {
  const Parent({super.key});
  @override
  State<Parent> createState() => _ParentState();
}

class _ParentState extends State<Parent> {
  @override
  Widget build(BuildContext context) {
    outer = setState;
    // Another Counter each build, and the same Reader.
    return Dom(
      children: [
        Dom(text: 'turn $turn'),
        Counter(key: ValueKey(0)),
        Shared(turn, child: const Reader()),
      ],
    );
  }
}

class Counter extends StatefulWidget {
  const Counter({super.key});
  @override
  State<Counter> createState() => _CounterState();
}

class _CounterState extends State<Counter> {
  var count = 0;
  @override
  Widget build(BuildContext context) {
    inner = (change) => setState(() {
      count++;
      change();
    });
    return Dom(text: 'count $count');
  }
}

class Reader extends StatelessWidget {
  const Reader({super.key});
  @override
  Widget build(BuildContext context) => Dom(
    text: 'read ${context.dependOnInheritedWidgetOfExactType<Shared>()!.value}',
  );
}

class Say extends Intent {
  const Say();
}

/// Enabled only where it is told where it is asked from.
class Tell extends ContextAction<Say> {
  final told = <BuildContext?>[];
  @override
  bool isEnabled(Say intent, [BuildContext? context]) => context != null;
  @override
  Object? invoke(Say intent, [BuildContext? context]) {
    told.add(context);
    return null;
  }
}

/// Says the name it was first built with, which only its state keeps.
class Born extends StatefulWidget {
  const Born(this.name, {super.key});
  final String name;
  @override
  State<Born> createState() => _BornState();
}

class _BornState extends State<Born> {
  late final born = widget.name;
  @override
  Widget build(BuildContext context) => Dom(text: born);
}

class Held extends StatefulWidget {
  const Held(this.build, {super.key});
  final Widget Function() build;
  @override
  State<Held> createState() => _HeldState();
}

class _HeldState extends State<Held> {
  @override
  Widget build(BuildContext context) {
    outer = setState;
    return widget.build();
  }
}

List<String?> texts(VNode node) => [
  ?node.text,
  for (final child in node.children) ...texts(child),
];

void main() {
  late Retained page;

  test(
    'state follows a key of any kind, and a GlobalKey lets go on unmount',
    () {
      final one = UniqueKey(), two = GlobalKey();
      var names = [('one', one as Key), ('two', two as Key)];
      final page = Retained(
        () => Held(
          () => Dom(
            children: [for (final (name, key) in names) Born(name, key: key)],
          ),
        ),
        const Env(),
      )..first();
      outer(() => names = names.reversed.toList());
      page.frame();
      expect(texts(page.tree), ['two', 'one']);
      outer(() => names = []);
      page.frame();
      expect(two.currentState, isNull);
    },
  );

  test('a heading around a stateful child stays one as the child changes', () {
    final page = Retained(
      () => const Semantics(headingLevel: 2, child: Counter()),
      const Env(),
    )..first();
    inner(() {});
    page.frame();
    expect(page.tree.tag, 'h2');
    expect(texts(page.tree), ['count 1']);
  });

  test('a landmark with a name stays that landmark', () {
    final page = Retained(
      () => const Semantics(
        container: true,
        explicitChildNodes: true,
        role: SemanticsRole.main,
        label: 'Lantern',
        child: Dom(),
      ),
      const Env(),
    )..first();
    expect(page.tree.tag, 'main');
    expect(page.tree.attrs['aria-label'], 'Lantern');
    expect(page.tree.attrs['role'], isNull);
  });

  test('a TweenAnimationBuilder says when its change is over', () async {
    var ended = 0;
    Retained(
      () => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1),
        onEnd: () => ended++,
        builder: (context, value, child) => const Dom(),
      ),
      const Env(),
    ).first();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(ended, 1);
  });

  test('a Spacer in a column has it take the height there is', () {
    final written = Retained(
      () => const Column(children: [Dom(), Spacer(), Dom()]),
      const Env(),
    ).first();
    expect(written.tall, isTrue);
  });

  test('a colour with another red is not the colour that was named', () {
    const named = Color.css(0xff112233, 'var(--x)');
    expect(named.withValues(red: 1).css, '#ff2233');
    expect(named.withValues(alpha: .5).css, contains('var(--x)'));
  });

  test(
    'a Focus tells its node where the focus is, and unfocus takes it away',
    () {
      final node = FocusNode();
      var heard = 0;
      node.addListener(() => heard++);
      final blurred = <String>[];
      FocusNode.unfocuser = blurred.add;
      FocusNode? found;
      final written = Retained(
        () => Focus(
          focusNode: node,
          child: Builder(
            builder: (context) {
              found = Focus.maybeOf(context);
              return const Dom(tag: 'input');
            },
          ),
        ),
        const Env(),
      ).first();
      written.on!['focusin']!(null);
      expect((found, node.hasFocus, heard), (node, true, 1));
      node.unfocus();
      expect(blurred, [written.attrs['data-focus']]);
      // The handler is called without an event, which only the VM takes; a
      // browser's own focus is told in browser_test.
    },
    testOn: 'vm',
  );

  test('an action is found behind other Actions, and a ContextAction is told from where', () {
    final tell = Tell();
    late BuildContext from;
    Retained(
      () => Actions(
        actions: {Say: tell},
        child: Actions(
          actions: const {},
          child: Builder(
            builder: (context) {
              from = context;
              return const Dom();
            },
          ),
        ),
      ),
      const Env(),
    ).first();
    Actions.handler(from, const Say())!();
    Actions.maybeInvoke(from, const Say());
    expect(tell.told, [from, from]);
  });
  setUp(() {
    turn = 0;
    page = Retained(() => const Parent(), const Env())..first();
    inner(() {});
    page.frame();
    outer(() => turn++);
    page.frame();
  });

  test('state below a rebuilt parent is kept', () {
    expect(texts(page.tree), containsAll(['turn 1', 'count 1']));
  });

  test('a change of an inherited widget reaches who asked, under an identical widget', () {
    expect(texts(page.tree), contains('read 1'));
  });

  redraw();
  moves();
}

/// A model that changes while the object stays.
final counts = <int>[];

class Count extends StatelessWidget {
  const Count(this.model, {super.key});
  final List<int> model;
  @override
  Widget build(BuildContext context) => Text('held ${model.length}');
}

class Redrawn extends StatefulWidget {
  const Redrawn({super.key});
  @override
  State<Redrawn> createState() => _RedrawnState();
}

class _RedrawnState extends State<Redrawn> {
  @override
  Widget build(BuildContext context) {
    outer = setState;
    final now = turn;
    return Dom(
      children: [
        Count(counts),
        const Text('same'),
        Text('turn $now'),
        Dom(tag: 'button', on: {'click': (_) => heard.add(now)}),
      ],
    );
  }
}

final heard = <int>[];

void redraw() {
  test('what looks the same stays, what can change behind it is built again, and a handler is the latest', () {
    turn = 0;
    counts.clear();
    final page = Retained(() => const Redrawn(), const Env())..first();
    final before = [...page.tree.children];
    counts.add(1);
    outer(() => turn = 1);
    page.frame();
    final after = page.tree.children;
    expect(texts(page.tree), ['held 1', 'same', 'turn 1']);
    expect(identical(after[1], before[1]), isTrue);
    expect(identical(after[3], before[3]), isTrue);
    after[3].on!['click']!(null);
    expect(heard, [1]);
  });
}

var wrapped = false, broken = false, born = 0, ended = 0;
final travels = GlobalKey();

class Traveller extends StatefulWidget {
  const Traveller({super.key});
  @override
  State<Traveller> createState() => _TravellerState();
}

class _TravellerState extends State<Traveller> {
  @override
  void initState() {
    super.initState();
    born++;
  }

  @override
  void dispose() {
    ended++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (broken) throw StateError('broken');
    return const Dom(tag: 'p', text: 'travels');
  }
}

class Moves extends StatefulWidget {
  const Moves({super.key});
  @override
  State<Moves> createState() => _MovesState();
}

class _MovesState extends State<Moves> {
  @override
  Widget build(BuildContext context) {
    outer = setState;
    final child = Traveller(key: travels);
    return Dom(
      children: [
        wrapped ? Dom(tag: 'section', children: [child]) : child,
        const Dom(text: 'stays'),
      ],
    );
  }
}

void moves() {
  test(
    'a widget with a GlobalKey keeps its state and node under a new parent',
    () {
      wrapped = broken = false;
      born = ended = 0;
      final page = Retained(() => const Moves(), const Env())..first();
      final node = page.tree.children.first;
      for (final to in [true, false]) {
        outer(() => wrapped = to);
        page.frame();
        final at = page.tree.children.first;
        expect(identical(to ? at.children.single : at, node), isTrue);
      }
      expect([born, ended], [1, 0]);
    },
  );

  test('a build that throws leaves the rest, says so once and can succeed', () {
    wrapped = broken = false;
    final said = <String>[];
    runZoned(
      () {
        final page = Retained(() => const Moves(), const Env())..first();
        for (final now in [true, true]) {
          outer(() => broken = now);
          page.frame();
        }
        expect(page.tree.children.first.attrs, contains('data-error'));
        expect(texts(page.tree), ['stays']);
        outer(() => broken = false);
        page.frame();
        expect(texts(page.tree), ['travels', 'stays']);
      },
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) => said.add(line),
      ),
    );
    expect(said, hasLength(1));
  });
}
