/// Takes over the islands of the page the server wrote, or a whole page, and
/// keeps them up to date: only what changed is built again, and no element the
/// page has is replaced.
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'core.dart';
import 'src/animation.dart' show atOnce, drawNow;
import 'src/events_web.dart' show setScroll;
import 'src/gestures.dart' show domOf;
import 'src/layout_builder.dart' show referenceWidth, writtenFor;
import 'src/live.dart';
import 'src/node.dart';
import 'src/passes.dart';
import 'src/pointer_web.dart'
    show dragsPressNothing, forgetFocus, keysToScope, readAgain;
import 'src/route_dom_web.dart' show moveFocus;

extension type _Node(JSObject _) implements JSObject {
  external _Node? get firstElementChild;
  external _Node? get nextElementSibling;
  external _Node? get parentElement;
  external void insertBefore(JSAny node, JSAny? before);
  external bool matches(String selectors);
  external bool contains(JSAny? node);
  external bool hasAttribute(String name);
  external void dispatchEvent(JSObject event);
  external double get scrollTop;
  external set scrollTop(double top);
  external double get scrollLeft;
  external set scrollLeft(double left);
  external void before(JSAny node);
  external _Nodes querySelectorAll(String selectors);
  external double get offsetTop;
  external double get offsetHeight;
  external double get offsetWidth;
  external int get scrollHeight;
  external int get clientHeight;
  external int get clientWidth;
  external bool get isConnected;
  external String get localName;
  external String? textContent;
  external String? value;
  external String? getAttribute(String name);
  external void setAttribute(String name, String value);
  external void removeAttribute(String name);
  external void appendChild(JSAny child);
  external void replaceWith(JSAny node);
  external void remove();
  external void addEventListener(
    String type,
    JSFunction listener, [
    JSAny options,
  ]);
  external void removeEventListener(
    String type,
    JSFunction listener, [
    JSAny options,
  ]);
  external _Node? querySelector(String selectors);
  external _Node? closest(String selectors);
  external void click();
  external void focus();
  external void blur();
  external _Declarations get style;
}

/// An element's own declarations.
extension type _Declarations(JSObject _) implements JSObject {
  external void setProperty(String name, String value);
  external void removeProperty(String name);
}

extension type _Event(JSObject _) implements JSObject {
  external String get type;
  external _Node? get target;
}

extension type _Key(JSObject _) implements JSObject {
  external _Node? get target;
  external String get key;
  external bool get altKey;
  external bool get ctrlKey;
  external bool get metaKey;
  external void preventDefault();
}

extension type _Control(JSObject _) implements JSObject {
  external _Node? closest(String selectors);
  external _Nodes querySelectorAll(String selectors);
  external void focus();
  external void click();
}

/// The radio buttons of [group] that can be chosen.
List<_Node> _radios(_Node group) {
  final found = (group as _Control).querySelectorAll(
    'button[role=radio]:not([disabled])',
  );
  return [for (var i = 0; i < found.length; i++) found.item(i)];
}

/// Leaves a group of radio buttons one stop for the Tab key, at the chosen one.
void _rove(_Node group) {
  final radios = _radios(group);
  if (radios.isEmpty) return;
  final stop =
      radios
          .where((r) => r.getAttribute('aria-checked') == 'true')
          .firstOrNull ??
      radios.first;
  for (final radio in radios) {
    final at = radio == stop ? '0' : '-1';
    if (radio.getAttribute('tabindex') != at)
      radio.setAttribute('tabindex', at);
  }
}

/// Says in `data-fits` whether the items of [row] stand in one line: each at
/// the widest's width where it is marked `data-inline="each"`, else each at its
/// own. CSS cannot ask that of a row's own words, so the row is laid out once
/// as a grid that takes what they need.
void _fit(_Node row) {
  if (!row.isConnected) return;
  final own = row.getAttribute('style');
  final columns = row.getAttribute('data-inline') == 'each'
      ? '1fr'
      : 'max-content';
  row.removeAttribute('data-fits');
  row.setAttribute(
    'style',
    '${own ?? ''};display:grid;grid-auto-flow:column;'
        'grid-auto-columns:$columns;width:max-content;max-width:none',
  );
  final need = row.offsetWidth;
  own == null ? row.removeAttribute('style') : row.setAttribute('style', own);
  row.setAttribute('data-fits', '${need <= row.offsetWidth}');
}

/// Arrow keys choose among radio buttons, round the ends, as on the browser's own.
void _arrows(_Key event) {
  final step = switch (event.key) {
    'ArrowRight' || 'ArrowDown' => 1,
    'ArrowLeft' || 'ArrowUp' => -1,
    _ => 0,
  };
  final at = event.target;
  if (step == 0 ||
      at == null ||
      event.altKey ||
      event.ctrlKey ||
      event.metaKey ||
      at.getAttribute('role') != 'radio')
    return;
  final group = (at as _Control).closest('[role=radiogroup]');
  if (group == null) return;
  final radios = _radios(group);
  final here = radios.indexOf(at);
  if (here < 0) return;
  event.preventDefault();
  final next = radios[(here + step) % radios.length] as _Control;
  next
    ..focus()
    ..click();
}

@JS('ResizeObserver')
extension type _Resizes._(JSObject _) implements JSObject {
  external _Resizes(JSFunction changed);
  external void observe(JSObject element);
}

extension type _Resized(JSObject _) implements JSObject {
  external _Node get target;
  external _Box get contentRect;
}

extension type _Box(JSObject _) implements JSObject {
  external double get width;
}

@JS('IntersectionObserver')
extension type _Sight._(JSObject _) implements JSObject {
  external _Sight(JSFunction changed, JSObject options);
  external void observe(JSObject element);
  external void unobserve(JSObject element);
}

extension type _Seen(JSObject _) implements JSObject {
  external bool get isIntersecting;
  external _Node get target;
}

extension type _Nodes(JSObject _) implements JSObject {
  external int get length;
  external _Node item(int index);
}

@JS('Event')
extension type _ScrollEvent._(JSObject _) implements JSObject {
  external _ScrollEvent(String type);
}

extension type _Document(JSObject _) implements JSObject {
  external _Node getElementById(String id);
  external _Nodes querySelectorAll(String selectors);
  external _Node createElement(String tag);
  external _Node createComment(String text);
  external _Node createElementNS(String space, String tag);
  external void addEventListener(
    String type,
    JSFunction listener, [
    JSAny options,
  ]);
  external void removeEventListener(
    String type,
    JSFunction listener, [
    JSAny options,
  ]);
  external _Node? get activeElement;
}

extension type _Style(JSObject _) implements JSObject {
  external String get textContent;
  external _Rules get sheet;
}

/// A sheet, or a block in one.
extension type _Rules(JSObject _) implements JSObject {
  external _RuleList get cssRules;
  external int insertRule(String rule, int index);
}

extension type _RuleList(JSObject _) implements JSObject {
  external int get length;
  external _Rule item(int index);
}

extension type _Rule(JSObject _) implements JSObject {
  external String? get name;
  external _Media? get media;
}

extension type _Media(JSObject _) implements JSObject {
  external String get mediaText;
}

extension type _Computed(JSObject _) implements JSObject {
  external String get display;
  external String get paddingLeft;
  external String get paddingRight;
}

@JS('document')
external _Document get _document;

extension type _Query(JSObject _) implements JSObject {
  external bool get matches;
  external void addEventListener(String type, JSFunction listener);
}

@JS('matchMedia')
external _Query _matchMedia(String query);

@JS('getComputedStyle')
external _Computed _computed(JSObject element);

@JS('parseFloat')
external double _number(String value);

@JS('innerWidth')
external double get _windowWidth;

@JS('innerHeight')
external double get _windowHeight;

@JS('addEventListener')
external void _onWindow(String type, JSFunction listener);

@JS('queueMicrotask')
external void _soon(JSFunction run);

@JS('requestAnimationFrame')
external void _onFrame(JSFunction run);

@JS('performance.getEntriesByType')
external JSArray _entries(String type);

@JS('document.hidden')
external bool get _hidden;

@JS('window.event')
external _Event? get _event;

/// Whether an event of the page is being handled, such as a press or a key. A
/// socket's message is none.
bool get _inInput =>
    (_event?.target as JSAny?)?.instanceOfString('Node') ?? false;

/// Completes once the browser has drawn the page. A script from the cache is
/// there before the first picture, which would otherwise wait for [attach].
Future<void> drawn() {
  final done = Completer<void>();
  if (_hidden) {
    done.complete();
  } else if (_entries('paint').length > 0) {
    // In a task of its own: the script's own start is long enough.
    _later((() => done.complete()).toJS, 0);
  } else {
    // The frame is drawn after its callbacks, so before the next task.
    _onFrame(((JSAny _) => _later((() => done.complete()).toJS, 0)).toJS);
  }
  return done.future;
}

@JS('setTimeout')
external void _later(JSFunction run, int milliseconds);

@JS('globalThis.requestIdleCallback')
external JSFunction? get _idles;

@JS('requestIdleCallback')
external void _requestIdle(JSFunction run, JSObject options);

/// The pause between two islands nobody waits for, in milliseconds.
const _pause = 100;

/// Runs [run] when the browser has nothing else to do, within two seconds; a
/// browser without that, after a moment.
void _whenIdle(void Function() run) {
  if (_idles == null) return _later(run.toJS, _pause);
  _requestIdle(
    (([JSAny? _]) => run()).toJS,
    JSObject()..setProperty('timeout'.toJS, 2000.toJS),
  );
}

@JS('performance.now')
external double _now();

/// Hands over what was pressed or set below [root] before its script was there.
@JS('bbGive')
external void _give(JSObject root);

/// The islands something was pressed or set in before the script was there.
@JS('bbGive.touched')
external JSArray<JSObject> _touchedEarly();

/// What one slice of taking rows over may take, in milliseconds.
const _slice = 12;

/// Until when the slice being built in lasts.
var _until = 0.0;

/// An element of the page and what it last was.
class _Live {
  _Live(this.element, this.node, this.parent) {
    _shows(node);
  }

  /// Says that [node], and what it is a decorated copy of, is shown here.
  void _shows(VNode node) {
    for (VNode? n = node; n != null; n = n.origin) {
      n.shown = this;
    }
  }

  final _Node element;
  VNode node;
  _Live? parent;
  var children = <_Live>[];
  final heard = <String>{};

  /// What the node's parents add to its style, and the class of the controls
  /// around it that its states are chosen by.
  int flags = 0;
  String? scope;

  /// Taken over as it stands, with what is below it still unread.
  bool unread = false;

  /// The declarations that changed while it stood: they go on the element, so
  /// that another value of one asks for no rule.
  Set<String>? moving;

  /// What its class says at rest, once the script named one for [moving], what
  /// its states say otherwise, and what is written on the element.
  Css? classed;
  var stated = const <String>{};
  var inline = const <String, String>{};

  void moves(VNode last) {
    final css = node.css;
    for (final MapEntry(:key, :value) in css.entries) {
      // A pseudo element has no declarations of its own to write on.
      if (last.css[key] != value && !key.contains('|'))
        (moving ??= {}).add(key);
    }
    for (final key in last.css.keys) {
      if (!css.containsKey(key) && !key.contains('|')) (moving ??= {}).add(key);
    }
  }

  /// Writes [next] on the element; whether that changed anything.
  bool write(Map<String, String> next) {
    var wrote = false;
    for (final name in inline.keys) {
      if (next.containsKey(name)) continue;
      element.style.removeProperty(name);
      wrote = true;
    }
    for (final MapEntry(:key, :value) in next.entries) {
      if (inline[key] == value) continue;
      element.style.setProperty(key, value);
      wrote = true;
    }
    inline = next;
    return wrote;
  }

  // Lists only: how far from the end, and the jumps it was told to make.
  double gap = 0;
  String? jump;

  void listen() {
    for (final type in node.on?.keys ?? const <String>[]) {
      if (heard.add(type)) {
        element.addEventListener(
          type,
          ((JSObject event) => node.on?[type]?.call(event)).toJS,
        );
      }
    }
  }
}

bool _sameStates(Map<String, Css>? a, Map<String, Css>? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null || a.length != b.length) return false;
  for (final MapEntry(:key, :value) in a.entries) {
    if (!sameCss(value, b[key])) return false;
  }
  return true;
}

/// The page's rules, shared by all that is taken over.
final Sheet _rules = () {
  final style = _Style(_document.getElementById('bb') as JSObject);
  final sheet = style.sheet;
  final blocks = <String, _Rules>{};
  // Where the page's rules of a layer and an at-rule are. A rule put into a
  // block the page has costs a few milliseconds; a new `@layer` or `@media`
  // block makes the browser style everything again.
  _Rules block(String layer, String at) {
    final all = sheet.cssRules;
    _Rules? outer;
    for (var i = all.length - 1; i >= 0; i--) {
      final rule = all.item(i);
      if (rule.name != layer || !(rule as JSObject).has('cssRules')) continue;
      final here = _Rules(rule);
      outer ??= here;
      if (at.isEmpty) return here;
      final within = here.cssRules;
      for (var j = 0; j < within.length; j++) {
        final media = within.item(j);
        if (media.media?.mediaText.replaceAll(' ', '') ==
            at.substring('@media '.length).replaceAll(' ', '')) {
          return _Rules(media);
        }
      }
    }
    outer ??= _Rules(all.item(sheet.insertRule('@layer $layer{}', all.length)));
    if (at.isEmpty) return outer;
    return _Rules(
      outer.cssRules.item(outer.insertRule('$at{}', outer.cssRules.length)),
    );
  }

  // Only a rule the page has not got yet is added, and one by one, so that
  // the browser does not read the whole sheet again.
  return Sheet((layer, at, rule) {
    final into = layer.isEmpty
        ? sheet
        : blocks['$layer $at'] ??= block(layer, at);
    try {
      into.insertRule(rule, into.cssRules.length);
    } catch (_) {
      // A browser that does not know a selector leaves the rule out, as it
      // does when it reads a sheet.
    }
  })..rules.addAll(style.textContent.split('\n'));
}();

/// Who is told of an observed element's size. Kept on the element itself, so
/// that they go when it does.
class _Watchers {
  final all = <_Watcher>[];
}

class _Watcher {
  _Watcher(this.tell, this.of);
  final void Function(double width) tell;

  /// Whose it is, where that can leave while the element stays.
  final Element? of;
}

final _resizes = _Resizes(_resized.toJS);

void _resized(JSArray<_Resized> entries, JSObject _) {
  for (final entry in entries.toDart) {
    final watchers =
        (entry.target as JSObject)
                .getProperty<JSBoxedDartObject>('bbTold'.toJS)
                .toDart
            as _Watchers;
    atOnce(() {
      for (final one in watchers.all) {
        one.tell(entry.contentRect.width);
      }
    });
  }
}

/// What is taken over: the page, or each of its islands.
final _taken = <_Page>[];

/// What an island's element has that its own code does not give it: the marks,
/// and what the boxes around it added.
class _Dress {
  _Dress(_Node element)
    : tag = element.localName,
      attrs = {
        for (final name in [
          'data-island',
          'data-island-at',
          'data-island-css',
          'data-island-keep',
          'data-island-window',
          for (final scope in scopes.values)
            'data-scope-${scope.name.toLowerCase()}',
          ...?element.getAttribute('data-island-keep')?.split(' '),
        ])
          if (element.getAttribute(name) case final value?) name: value,
        'data-taken': '',
      },
      css = {
        for (final one in (element.getAttribute('data-island-css') ?? '').split(
          ';',
        ))
          if (one.indexOf(':', one.indexOf('|') + 1) case final at when at > 0)
            one.substring(0, at): one.substring(at + 1),
      };

  final String tag;
  final Map<String, String> attrs;
  final Css css;

  void call(VNode node) {
    if (node.tag == 'div') node.tag = tag;
    node.attrs.addAll(attrs);
    node.css.addAll(css);
  }
}

/// One part of the page under #app, and the frames that keep it up to date.
class _Page {
  _Page(this.tree, {this.dress, required this.windowed});

  final Retained tree;
  final _Dress? dress;

  /// Whether it fills the window, as the written page says.
  final bool windowed;
  late _Live root;

  /// Called once all of it is taken over.
  void Function(_Node root) ready = (_) {};
  static var _made = 0;
  final _id = _made++;

  /// The nodes that fill the window, by the same rule as in the written page.
  var window = <VNode>[];

  final lists = <_Live>[];

  /// Controls whose states are not built since they last changed, and those
  /// of them that look different at rest now.
  final stateless = <Element, _Live>{};
  final _restyled = <Element>{};

  /// The one being patched. Inside it, that states are missing says nothing.
  Element? _within;
  bool _checking = false;

  /// Rows and boxes put off, and the lists this frame changed.
  final rows = <_Live>[], boxes = <_Live>[];
  final changed = <_Live>{};

  /// What a radio button came to, changed in or went from in this frame.
  final _chosen = <_Node>[];

  int flags(_Live? parent, VNode node) =>
      (node.filled != null &&
              parent?.node.css['flex-direction'] != 'column' &&
              node.fills
          ? 1
          : 0) |
      (parent != null &&
              parent.node.loose &&
              node.fills &&
              !node.css.containsKey('width')
          // One of a share of the width is placed by this parent. Above the
          // flags stands the bound taken with that width, so that a new one is
          // a change too.
          ? 2 |
                (node.attrs.containsKey('data-share') &&
                        parent.node.css['flex-direction'] != 'row'
                    ? 16
                    : 0) |
                ((node.widest ?? 0) * 4).round() << 5
          : 0) |
      (node.talls &&
              !node.css.containsKey('flex-grow') &&
              parent?.node.css['flex-direction'] != 'row'
          ? 4
          : 0) |
      (window.contains(node) ? 8 : 0);

  static Css _with(Css css, VNode node, int flags) {
    if (flags == 0) return css;
    final all = {...css, if (flags & 1 != 0) ...node.filled!};
    if (flags & 2 != 0) {
      all.putIfAbsent('width', () => '100%');
      // Or only as much as a bound inside lets it take: it can be aligned.
      if (node.widest case final most?)
        all.putIfAbsent('max-width', () => px(most));
    }
    if (flags & 4 != 0) all.putIfAbsent('flex-grow', () => '1');
    if (flags & 8 != 0) all['flex-grow'] = '1';
    if (flags & 16 != 0) all['align-items'] = 'inherit';
    return all;
  }

  void findWindow() {
    window = [];
    for (VNode? box = windowed ? tree.tree : null; box != null;) {
      final only = box.children.length == 1 ? box.children.first : null;
      if (box.css['display'] != 'contents') {
        window.add(box);
        if (box.css.containsKey('background-color') ||
            box.css.containsKey('justify-content'))
          break;
      }
      box = only;
    }
  }

  /// Gives [live] the class of what it is now, where that differs from [last];
  /// with no [last] it is new. Otherwise the page's class stays, with its rules
  /// for every device.
  void style(_Live live, VNode? last) {
    final node = live.node;
    node.pageRules?.forEach(_rules.page);
    final now = flags(live.parent, node);
    final same = identical(last, node);
    final scope = node.control
        ? (same || node.stateless != null ? live.scope : _rules.scopeOf(node))
        : live.parent?.scope;
    if (last != null &&
        now == live.flags &&
        (scope == live.scope || node.states == null && !node.control) &&
        (same ||
            sameCss(last.css, node.css) &&
                (_within != null || _sameStates(last.states, node.states)) &&
                (now & 1 == 0 || sameCss(last.filled, node.filled)))) {
      live.scope = scope;
      return;
    }
    // A control taken over at rest does not know its states' class; the page's
    // stays until it is built again.
    if (same && node.control && live.scope == null) {
      live.flags = now;
      return;
    }
    // A state or a width that says otherwise must still win over what is on the
    // element: such a declaration reads its value from a property there.
    if (last != null && !same) live.moves(last);
    live
      ..flags = now
      ..scope = scope;
    var css = _with(node.css, node, now);
    var states = node.states;
    if (states != null && now != 0)
      states = {
        for (final e in states.entries) e.key: _with(e.value, node, now),
      };
    var keep = false;
    var inline = const <String, String>{};
    if (live.moving case final moving?) {
      // Built at rest alone, inside a control, it says nothing of the states.
      final alone = node.states == null && _within != null;
      final stated = alone ? live.stated : _stated(css, states);
      final (rest, written) = _moved(css, moving, stated);
      inline = written;
      // The class it has holds, states and all. Where what they say otherwise
      // has changed, they may say something else too and are built again.
      keep = alone && sameCss(rest, live.classed);
      if (keep) {
        if (stated.any((key) => css[key] != last?.css[key]))
          _restyled.add(_within!);
      } else {
        if (states != null) {
          states = {
            for (final e in states.entries)
              e.key: {
                for (final MapEntry(:key, :value) in e.value.entries)
                  if (!moving.contains(key) || value != css[key])
                    key: value
                  else if (stated.contains(key))
                    key: 'var(--_$key)',
              },
          };
        }
        live
          ..classed = rest
          ..stated = stated;
        css = rest;
      }
    }
    final element = live.element;
    var wrote = live.write(inline);
    if (!keep) {
      final name = _rules.name(
        css,
        states,
        control: node.control,
        scope: scope,
      );
      // And the class it was given by name, such as that of words only said.
      final classes = [
        if (node.control) ?scope,
        ?name,
        ?node.attrs['class'],
      ].join(' ');
      if ((element.getAttribute('class') ?? '') != classes) {
        classes.isEmpty
            ? element.removeAttribute('class')
            : element.setAttribute('class', classes);
        if (_within case final control?) _restyled.add(control);
        wrote = true;
      }
    }
    if (wrote) _touched(live);
  }

  /// The declarations the states say otherwise.
  static Set<String> _stated(Css css, Map<String, Css>? states) => {
    for (final state in states?.values ?? const <Css>[]) ...[
      for (final MapEntry(:key, :value) in state.entries)
        if (css[key] != value) key,
      for (final key in css.keys)
        if (!state.containsKey(key)) key,
    ],
  };

  /// [css] with each of [moving] out of the class: what the class then says,
  /// and what goes on the element.
  static (Css, Map<String, String>) _moved(
    Css css,
    Set<String> moving,
    Set<String> stated,
  ) {
    final rest = {...css};
    final written = <String, String>{};
    for (final key in moving) {
      final value = css[key];
      if (value == null) continue;
      if (stated.contains(key)) {
        rest[key] = 'var(--_$key)';
        written['--_$key'] = value;
      } else {
        rest.remove(key);
        written[key] = value;
      }
    }
    return (rest, written);
  }

  /// Whether it is a list, which is told of each frame that changes it.
  static bool _scrolls(VNode node) =>
      node.attrs.containsKey('data-list') ||
      node.attrs.containsKey('data-window');

  /// Notes the list [live] is in, whose scroll position may have to move.
  void _touched(_Live? live) {
    for (; live != null; live = live.parent) {
      if (_scrolls(live.node)) {
        changed.add(live);
        return;
      }
    }
  }

  void _attributes(_Live live, VNode next, VNode? last) {
    final element = live.element;
    var wrote = false;
    // What turns inert lets go of the focus at once. The browser would only at
    // its next frame, and complains meanwhile of focus in what is hidden.
    if (next.attrs.containsKey('inert') && !element.hasAttribute('inert')) {
      if (_document.activeElement case final focused?
          when element.contains(focused))
        focused.blur();
    }
    if (last != null) {
      for (final name in last.attrs.keys) {
        if (!next.attrs.containsKey(name)) {
          element.removeAttribute(name);
          if (name == 'disabled') _chosen.add(element);
          wrote = true;
        }
      }
    }
    next.attrs.forEach((name, value) {
      // On taking over, the page already says it.
      if (last == null
          ? element.getAttribute(name) == value
          : last.attrs[name] == value)
        return;
      element.setAttribute(name, value);
      if (name == 'value') element.value = value;
      if (name == 'role' && value.startsWith('radio') ||
          name == 'aria-checked' ||
          name == 'disabled')
        _chosen.add(element);
      wrote = true;
    });
    if (wrote) _touched(live);
    if (next.attrs.containsKey('data-inline') &&
        !(last?.attrs.containsKey('data-inline') ?? false))
      _fitted(element);
  }

  /// Keeps [row], marked `data-inline`, told whether its items stand in one line.
  /// It and they are watched: a new width, or new words, is another answer.
  void _fitted(_Node row) {
    void again(double _) => _onFrame(((JSAny _) => _fit(row)).toJS);
    watch(row, again);
    // The items of a row made here are not in it yet.
    _onFrame(
      ((JSAny _) {
        var item = row.firstElementChild;
        for (; item != null; item = item.nextElementSibling) {
          watch(item, again);
        }
      }).toJS,
    );
  }

  void watch(_Node element, void Function(double width) tell, [Element? of]) {
    var watchers =
        (element as JSObject)
                .getProperty<JSBoxedDartObject?>('bbTold'.toJS)
                ?.toDart
            as _Watchers?;
    if (watchers == null) {
      watchers = _Watchers();
      (element as JSObject).setProperty('bbTold'.toJS, watchers.toJSBox);
      _resizes.observe(element);
    }
    watchers.all
      ..removeWhere((one) => one.of?.unmounted ?? false)
      ..add(_Watcher(tell, of));
  }

  void _list(_Live live) {
    final element = live.element;
    live.jump = live.node.attrs['data-jump'];
    element.addEventListener(
      'scroll',
      ((JSObject _) {
        live.gap =
            (element.scrollHeight - element.clientHeight - element.scrollTop)
                .toDouble();
      }).toJS,
      // Not through jsify, which brings more code than all of this.
      JSObject()..setProperty('passive'.toJS, true.toJS),
    );
    lists.add(live);
    // A list that follows its end keeps it in view when its box changes, as
    // when the field under it takes another line.
    watch(element, (_) {
      if (element.hasAttribute('data-follow')) {
        setScroll(
          element,
          element.scrollHeight - element.clientHeight - live.gap,
        );
      }
    });
  }

  /// Takes over an element the server wrote.
  _Live adopt(_Node element, VNode node, _Live? parent) {
    final live = _Live(element, node, parent);
    final later = node.later;
    if (later != null) {
      // What is below is read when it is built; a box is measured first.
      live.unread = true;
      (later.widget is Later ? rows : boxes).add(live);
      return live;
    }
    if (element.localName != node.tag) {
      throw StateError(
        'the page has <${element.localName}> where the script has <${node.tag}>',
      );
    }
    live
      ..flags = flags(parent, node)
      ..scope = parent?.scope;
    _attributes(live, node, null);
    if (node.own case final own?) {
      own.show(element);
      return live..listen();
    }
    var at = element.firstElementChild;
    for (final child in node.children) {
      if (at == null) throw StateError('the page is missing a <${child.tag}>');
      // Written for several widths: the one shown stays, the others go.
      final several = at.getAttribute('data-alt') != null;
      if (several) at = _only(at);
      final made = adopt(at, child, live);
      // Its class also hides it at other widths, so it gets its own next time.
      if (several) made.flags = -1;
      live.children.add(made);
      at = at.nextElementSibling;
    }
    if (_scrolls(node)) _list(live);
    return live..listen();
  }

  _Live make(VNode node, _Live? parent) =>
      _inside(node, () => _make(node, parent));

  _Live patch(_Live live, VNode next) =>
      _inside(next, () => _patch(live, next));

  /// Runs [change] for [node], noting it if it is a control without states.
  _Live _inside(VNode node, _Live Function() change) {
    final control = node.stateless;
    if (control == null) return change();
    final around = _within;
    _within = control;
    final live = stateless[control] = change();
    _within = around;
    return live;
  }

  /// Has the states of [control] built.
  void _states(Element control) {
    stateless.remove(control);
    _restyled.remove(control);
    if (control.unmounted) return;
    // A control in another is compared as part of that one.
    for (Element? e = control; e != null; e = e.parent) {
      if (e.widget is States) e.allStates = true;
    }
    control.markDirty();
  }

  /// A pointer or the focus came to [target].
  void contact(_Node target) {
    for (final MapEntry(key: control, value: live)
        in stateless.entries.toList()) {
      if (live.element.contains(target)) _states(control);
    }
  }

  /// Builds the states of controls that are in contact while they change: at
  /// once where the look at rest changed, or else a moment later.
  void _inContact() {
    stateless.removeWhere((control, _) => control.unmounted);
    bool touched(_Live live) =>
        live.element.matches(':hover,:active,:focus-within');
    for (final control in [..._restyled]) {
      final live = stateless[control];
      if (live != null && touched(live)) _states(control);
    }
    _restyled.clear();
    if (_checking || stateless.isEmpty) return;
    _checking = true;
    _later(
      (() {
        _checking = false;
        for (final MapEntry(key: control, value: live)
            in stateless.entries.toList()) {
          if (touched(live)) _states(control);
        }
      }).toJS,
      250,
    );
  }

  /// What shows an element that moved to where [node] now stands.
  _Live? _carried(VNode node) {
    if (carried.isEmpty) return null;
    for (VNode? n = node; n != null; n = n.origin) {
      final was = n.moved ?? (n.carried ? n : null);
      if (was?.shown case final _Live live) return live;
    }
    return null;
  }

  /// Takes [live] out of where it stands, leaving a placeholder that is patched
  /// or dropped like what was there.
  void _take(_Live live, _Live? parent) {
    final old = live.parent;
    if (old != null) {
      final at = old.children.indexOf(live);
      if (at >= 0) {
        final stand = _Live(
          _document.createElement('template'),
          VNode('template'),
          old,
        );
        old.children[at] = stand;
        live.element.replaceWith(stand.element);
      }
    }
    live.parent = parent;
  }

  _Live _make(VNode node, _Live? parent) {
    // The same element of the page, with what was typed into it and where it
    // was scrolled to.
    if (_carried(node) case final live?) {
      _take(live, parent);
      return patch(live, node);
    }
    final element = node.tag == 'svg' || node.tag == 'path'
        ? _document.createElementNS('http://www.w3.org/2000/svg', node.tag)
        : _document.createElement(node.tag);
    final live = _Live(element, node, parent);
    _attributes(live, node, null);
    style(live, null);
    if (node.later != null) {
      boxes.add(live);
      return live;
    }
    if (node.text != null) element.textContent = node.text;
    if (node.value != null) element.value = node.value;
    node.own?.show(element);
    for (final child in node.children) {
      final made = make(child, live);
      live.children.add(made);
      element.appendChild(made.element);
    }
    if (_scrolls(node)) _list(live);
    return live..listen();
  }

  /// A radio button among [children] that goes may have held the group's stop.
  void _gone(_Live parent, _Live child) {
    if (child.element.localName == 'button' ||
        child.element.querySelector('[role=radio]') != null)
      _chosen.add(parent.element);
    child.element.remove();
  }

  _Live _replace(_Live live, VNode next) {
    final parent = live.parent;
    final at = parent?.children.indexOf(live) ?? -1;
    // Held apart from [live], which what is made may take for its own.
    final place = _document.createComment('');
    live.element.before(place);
    final made = make(next, parent);
    if (parent != null) _chosen.add(parent.element);
    final stays = at < 0 ? null : parent!.children[at];
    if (stays != null && !identical(stays, made)) stays.element.remove();
    if (at < 0 && !identical(live, made)) live.element.remove();
    place.replaceWith(made.element);
    _touched(parent);
    return made;
  }

  _Live _patch(_Live live, VNode next) {
    final last = live.node;
    live._shows(next);
    if (identical(last, next)) {
      if (!live.unread) style(live, last);
      return live;
    }
    // What moved away is not rewritten into something else, and what moved
    // here is not built over what stood here.
    if (carried.isNotEmpty) {
      final moving = _carried(next);
      if (moving != null ? !identical(moving, live) : last.carried)
        return _replace(live, next);
    }
    if (next.later != null) {
      // A box first built here is measured once the whole change is in.
      if (next.later!.widget is! Later) boxes.add(live);
      // The element takes the box's own style now: it is measured with it, and
      // what is built there is compared with this node.
      live.node = next;
      _attributes(live, next, last);
      style(live, last);
      return live;
    }
    // A row put off that changed before it was read is written anew.
    if (live.unread && last.later?.widget is Later) return _replace(live, next);
    if (last.tag != next.tag) return _replace(live, next);
    live
      ..unread = false
      ..node = next;
    _attributes(live, next, last);
    style(live, last);
    final element = live.element;
    if (next.own case final own?) {
      own.show(element);
      return live..listen();
    }
    if (next.text != last.text) {
      // The text node stays, so nothing is added or removed.
      final text = (element as JSObject).getProperty<JSObject?>(
        'firstChild'.toJS,
      );
      if (text != null && next.text != null) {
        text.setProperty('data'.toJS, next.text!.toJS);
      } else {
        element.textContent = next.text ?? '';
      }
      _touched(live);
    }
    // What the reader typed is what the Dart code was told, so this writes only
    // what the code changed by itself, and the caret and undo stay.
    if (next.value != null && element.value != next.value)
      element.value = next.value;
    if (next.children.any((c) => c.key != null)) {
      _keyed(live, next);
    } else {
      final children = live.children;
      for (var i = 0; i < next.children.length; i++) {
        if (i < children.length) {
          children[i] = patch(children[i], next.children[i]);
        } else {
          final made = make(next.children[i], live);
          children.add(made);
          element.appendChild(made.element);
          _touched(live);
        }
      }
      while (children.length > next.children.length) {
        _gone(live, children.removeLast());
        _touched(live);
      }
    }
    return live..listen();
  }

  /// Matches children by key, so one that stays is not touched when another
  /// comes or goes before it.
  void _keyed(_Live live, VNode next) {
    final keyed = {
      for (final c in live.children)
        if (c.node.key != null) c.node.key!: c,
    };
    final plain = [
      for (final c in live.children)
        if (c.node.key == null) c,
    ];
    var at = 0, moved = false;
    final children = <_Live>[];
    for (final node in next.children) {
      final old = node.key != null
          ? keyed.remove(node.key)
          : (at < plain.length ? plain[at++] : null);
      final child = old == null ? make(node, live) : patch(old, node);
      if (old == null) moved = true;
      children.add(child);
    }
    for (final gone in [...keyed.values, ...plain.skip(at)]) {
      _gone(live, gone);
      moved = true;
    }
    live.children = children;
    var there = live.element.firstElementChild;
    for (final child in children) {
      if (there == child.element) {
        there = there!.nextElementSibling;
      } else {
        live.element.insertBefore(child.element, there);
        moved = true;
      }
    }
    if (moved) {
      _touched(live);
      _chosen.add(live.element);
    }
  }

  /// Puts [next] where [live] is among its parent's children.
  void _place(_Live live, _Live next, _Live? parent, int at) {
    if (identical(live, next)) return;
    if (parent == null) {
      root = next;
    } else {
      parent.children[at] = next;
    }
  }

  /// What a change below means for the styles of the boxes around it.
  void _above(_Live? live, {bool write = true}) {
    for (; live != null; live = live.parent) {
      if (write) {
        style(live, live.node);
      } else {
        live.flags = flags(live.parent, live.node);
      }
    }
  }

  void apply(Change change) {
    final (old, next) = change;
    final live = old.shown as _Live?;
    // Already done with something above it.
    if (live == null || !identical(live.node, old)) return;
    final parent = live.parent;
    final at = parent?.children.indexOf(live) ?? -1;
    _place(live, patch(live, next), parent, at);
    _above(parent);
  }

  /// Builds what was put off at [live] and takes over, or fills, its element.
  void take(_Live live) {
    final element = live.node.later;
    if (element == null || element.unmounted || !live.element.isConnected)
      return;
    live.node.later = null;
    final stands = live.unread;
    double? width;
    // Only a box that waits for its width is measured.
    if (element.widget is! Later && element.waiting != null)
      width = _measure(live, element, stands);
    final change = tree.take(element, stands: stands, width: width);
    if (change == null) return;
    // An island built anew from its outermost element keeps its marks.
    dress?.call(tree.tree);
    final (old, next) = change;
    final at = old.shown as _Live?;
    if (at == null || !identical(at.node, old)) return;
    final parent = at.parent;
    final index = parent?.children.indexOf(at) ?? -1;
    if (stands && !_fits(at.element, next)) {
      // The one case the written page cannot stand: other elements at this
      // width, built in its place.
      _place(at, _replace(at, next), parent, index);
      // What was put off would show as holes.
      measureBoxes();
      _above(parent);
    } else if (stands) {
      _place(at, adopt(at.element, next, parent), parent, index);
      // The page was written for this, so the boxes around keep their classes.
      _above(parent, write: false);
    } else {
      _place(at, patch(at, next), parent, index);
      _above(parent);
    }
  }

  /// Whether the written [element] has the elements [node] would have there.
  bool _fits(_Node element, VNode node) {
    if (node.later != null) return true;
    if (element.localName != node.tag) return false;
    if (node.own != null) return true;
    var at = element.firstElementChild;
    for (final child in node.children) {
      if (at == null) return false;
      var after = at.nextElementSibling;
      if (at.getAttribute('data-alt') != null) {
        final (shown, next) = _several(at);
        at = shown;
        after = next;
      }
      if (!_fits(at, child)) return false;
      at = after;
    }
    return at == null;
  }

  /// Of the elements written from [first] for one place, the one shown at this
  /// width, and what comes after them all.
  (_Node, _Node?) _several(_Node first) {
    var shown = first;
    var found = _computed(first).display != 'none';
    var at = first.nextElementSibling;
    for (
      ;
      at != null && (at.getAttribute('data-alt') ?? '0') != '0';
      at = at.nextElementSibling
    ) {
      if (!found && _computed(at).display != 'none') {
        shown = at;
        found = true;
      }
    }
    return (shown, at);
  }

  /// Leaves only the one shown of the elements written from [first].
  _Node _only(_Node first) {
    final (shown, after) = _several(first);
    for (var at = first; at != after;) {
      final next = at.nextElementSibling;
      if (at != shown) at.remove();
      if (next == null) break;
      at = next;
    }
    shown.removeAttribute('data-alt');
    return shown;
  }

  /// The width a box is built for, and what tells it of another.
  double _measure(_Live live, Element element, bool stands) {
    var box = live.element;
    if (stands) {
      final written = box.getAttribute('data-widths');
      if (written != null) {
        element.limits = [
          for (final from in written.split(' '))
            if (from.isNotEmpty) int.parse(from),
        ];
        return _follow(element, box, stands: true);
      }
      // The written page is the same at every width. What it shows later need
      // not be: the box is measured once something asks.
      element.measure = () {
        element.measure = null;
        return element.width = _follow(element, _around(box), stands: false);
      };
      return referenceWidth;
    }
    // One first built here: what it is offered is what the box around it has.
    return _follow(element, _around(box), stands: false);
  }

  static _Node _around(_Node box) {
    var around = box.parentElement!;
    while (_computed(around).display == 'contents') {
      around = around.parentElement!;
    }
    return around;
  }

  /// The width [element] is offered by [box], which is watched for another.
  /// With [stands], [box] is the written box itself.
  double _follow(Element element, _Node box, {required bool stands}) {
    double offered(double width) {
      if (stands) return width.floorToDouble();
      final style = _computed(box);
      return (box.clientWidth -
              _number(style.paddingLeft) -
              _number(style.paddingRight))
          .floorToDouble();
    }

    watch(box, (width) {
      if (element.unmounted || element.width == null) return;
      final now = offered(width), limits = element.limits;
      // Built again only where the outcome changes, if the page says where.
      // No ranges told: every width may make a difference.
      final same = limits == null || limits.isEmpty
          ? now == element.width
          : _range(limits, now) == _range(limits, element.width!);
      if (same) return;
      element
        ..width = now
        ..markDirty();
    }, element);
    final width = offered(box.clientWidth.toDouble());
    // Where the page was written in steps, it says what the step's start gives.
    // That is taken over, and watching then tells the exact width.
    return stands && element.limits!.isEmpty ? writtenFor(width) : width;
  }

  /// Which of a box's ranges [width] is in.
  static int _range(List<int> limits, double width) {
    var at = 0;
    while (at + 1 < limits.length && width >= limits[at + 1]) {
      at++;
    }
    return at;
  }

  /// Builds the boxes put off, and those they put off in turn.
  void measureBoxes() {
    while (boxes.isNotEmpty) {
      take(boxes.removeLast());
    }
  }

  /// Keeps each changed list where it belongs, and tells the code what is in
  /// view. The one read of its height is the frame's layout.
  void scroll(Iterable<_Live> lists) {
    for (final live in lists) {
      final element = live.element;
      final jump = live.node.attrs['data-jump'];
      final jumped = jump != live.jump;
      live.jump = jump;
      if (jumped) live.gap = 0;
      if (jumped || element.hasAttribute('data-follow')) {
        setScroll(
          element,
          element.scrollHeight - element.clientHeight - live.gap,
        );
      }
      // So the code learns what is in view also when nothing scrolled.
      element.dispatchEvent(_ScrollEvent('scroll'));
    }
  }

  void draw() {
    // Nothing is built again over what is still unread: that waits for it,
    // unless someone pressed something and is waiting for the answer.
    if (_slicing && _order.skip(_next).any(_underDirty)) {
      if (!_pressed) {
        _held = true;
        return;
      }
      flush();
    }
    final changes = tree.frame();
    if (changes.isEmpty) return;
    dress?.call(tree.tree);
    final before = window;
    findWindow();
    final restore = _hold();
    for (final change in changes) {
      apply(change);
    }
    restore();
    // What fills the window can be another node, deep under one that stayed.
    for (final node in [...before, ...window]) {
      final live = node.shown as _Live?;
      if (live != null && identical(live.node, node) && !live.unread)
        style(live, node);
    }
    readAgain();
    measureBoxes();
    final groups = <_Node>[];
    for (final element in _chosen) {
      final group = element.closest('[role=radiogroup]');
      if (group != null && !groups.contains(group)) groups.add(group);
    }
    _chosen.clear();
    groups.forEach(_rove);
    readAgain();
    _inContact();
    final moved = [...changed];
    changed.clear();
    scroll(moved);
    // Nothing reads these again, and they would keep what has left the page.
    lists.clear();
  }

  /// The page forgets where an element was scrolled to, and the focus in it,
  /// when it moves: read before, and set again by what is returned.
  void Function() _hold() {
    if (carried.isEmpty) return () {};
    final scrolled = <(_Node, double, double)>[];
    final focused = _document.activeElement;
    var held = false;
    for (final node in carried) {
      final live = node.shown as _Live?;
      if (live == null) continue;
      final below = live.element.querySelectorAll('*');
      for (var i = -1; i < below.length; i++) {
        final e = i < 0 ? live.element : below.item(i);
        if (e.scrollTop != 0 || e.scrollLeft != 0)
          scrolled.add((e, e.scrollTop, e.scrollLeft));
      }
      held |= focused != null && live.element.contains(focused);
    }
    return () {
      for (final (e, top, left) in scrolled) {
        e
          ..scrollTop = top
          ..scrollLeft = left;
      }
      if (held) focused!.focus();
    };
  }

  // What was put off, taken over in slices between frames: the boxes first, in
  // the page's order, then the rows, those in view first.

  static const _wanted = [
    'pointerdown',
    'mousedown',
    'click',
    'keydown',
    'input',
    'change',
    'focusin',
  ];
  late final _early = ((_Event event) {
    if (const ['click', 'keydown', 'input', 'change'].contains(event.type))
      _pressed = true;
    // What holds the target is taken now, and what that put off in turn.
    final taken = <int>{};
    for (var again = true; again;) {
      again = false;
      for (var at = event.target; at != null; at = at.parentElement) {
        final index = (at as JSObject)
            .getProperty<JSNumber?>('bbWait$_id'.toJS)
            ?.toDartInt;
        if (index != null &&
            _order[index].node.later != null &&
            taken.add(index)) {
          _until = _now() + _slice;
          take(_order[index]);
          _collect();
          again = true;
          break;
        }
      }
    }
  }).toJS;
  final _order = <_Live>[];
  var _next = 0;
  var _slicing = false, _held = false, _pressed = false;

  /// Draws the frame that waited for the pieces.
  void Function() redraw = () {};

  static bool _underDirty(_Live live) {
    for (Element? e = live.node.later; e != null; e = e.parent) {
      if (e.dirty) return true;
    }
    return false;
  }

  /// Moves what was put off since the last call to the end of the queue.
  void _collect() {
    if (boxes.isEmpty && rows.isEmpty) return;
    final away = <_Live, double>{};
    for (final row in rows) {
      var list = row.parent;
      while (list != null && !list.node.attrs.containsKey('data-list')) {
        list = list.parent;
      }
      if (list == null) {
        away[row] = 0;
        continue;
      }
      final top = list.element.scrollTop,
          bottom = top + list.element.clientHeight;
      final from = row.element.offsetTop, to = from + row.element.offsetHeight;
      away[row] = to < top
          ? top - to
          : from > bottom
          ? from - bottom
          : 0;
    }
    // The order they were met in settles a tie.
    final sorted = [for (final (i, row) in rows.indexed) (away[row]!, i, row)]
      ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2 - b.$2);
    for (final live in [...boxes, for (final (_, _, row) in sorted) row]) {
      (live.element as JSObject).setProperty(
        'bbWait$_id'.toJS,
        _order.length.toJS,
      );
      _order.add(live);
    }
    boxes.clear();
    rows.clear();
  }

  /// Takes over what was put off, now as far as the slice lasts.
  void takePieces() {
    _collect();
    if (_order.isEmpty) return ready(root.element);
    _slicing = true;
    for (final type in _wanted) {
      _document.addEventListener(type, _early, true.toJS);
    }
    // A change of what an inherited widget gives reaches what is still unread.
    tree.before = flush;
    if (_now() < _until) {
      _takeSome(within: true);
    } else {
      _later((() => _takeSome()).toJS, 0);
    }
  }

  void _takeSome({bool within = false}) {
    if (!_slicing) return;
    if (!within) _until = _now() + _slice;
    final lists = this.lists.length;
    while (_next < _order.length) {
      take(_order[_next++]);
      _collect();
      if (_now() >= _until) break;
    }
    changed.clear();
    _settle(this.lists.skip(lists));
    if (_next < _order.length) {
      _later((() => _takeSome()).toJS, 0);
    } else {
      _done();
    }
  }

  /// Keeps lists just taken over where they are.
  void _settle(Iterable<_Live> fresh) {
    if (fresh.isEmpty) return;
    for (final live in fresh) {
      final element = live.element;
      live.gap =
          (element.scrollHeight - element.clientHeight - element.scrollTop)
              .toDouble();
    }
    scroll(fresh.toList());
  }

  void flush() {
    final until = _until;
    // Nothing is put off again.
    _until = double.infinity;
    while (_next < _order.length) {
      take(_order[_next++]);
      _collect();
    }
    _until = until;
    if (_slicing) _done();
  }

  void _done() {
    _slicing = false;
    for (final type in _wanted) {
      _document.removeEventListener(type, _early, true.toJS);
    }
    tree.before = () {};
    ready(root.element);
    if (_held) {
      _held = false;
      _later(redraw.toJS, 0);
    }
  }
}

Env _env() => Env(
  dark: _matchMedia('(prefers-color-scheme:dark)').matches,
  touch: _matchMedia('(pointer:coarse)').matches,
  still: _matchMedia('(prefers-reduced-motion:reduce)').matches,
  window: Size(_windowWidth, _windowHeight),
);

/// What all that is taken over shares: the device's changes, the pointer and
/// the focus coming to a control, and the calls of focus nodes.
void _listen() {
  final app = _document.getElementById('app');
  // A press puts the browser's ring on a text field, as Tab does: only Tab is
  // to show it, so a field pressed or focused for the reader shows none.
  _document.addEventListener(
    'pointerdown',
    ((JSObject _) => app.removeAttribute('data-tab')).toJS,
    true.toJS,
  );
  _document.addEventListener(
    'keydown',
    ((_Key event) {
      if (event.key == 'Tab') app.setAttribute('data-tab', '');
    }).toJS,
    true.toJS,
  );
  domOf = (element) => ((element as Element).node?.shown as _Live?)?.element;
  HardwareKeyboard.instance.watch();
  dragsPressNothing();
  keysToScope();
  FocusNode.focuser = (mark) {
    final under = app.querySelector('[data-focus~="$mark"]');
    if (under == null) return;
    const takes = 'input,textarea,button,a,[tabindex]';
    (under.matches(takes) ? under : under.querySelector(takes))?.focus();
  };
  FocusNode.unfocuser = (mark) {
    final under = app.querySelector('[data-focus~="$mark"]');
    final active = _document.activeElement;
    if (under != null && active != null && under.contains(active)) {
      forgetFocus(active);
      active.blur();
    }
  };
  FocusNode.mover = (mark, forward) {
    final under = app.querySelector('[data-focus~="$mark"]');
    if (under != null) moveFocus(under, app, forward: forward);
  };
  FocusNode.presser = (mark) {
    final under = app.querySelector('[data-focus~="$mark"]');
    final pressed = under == null || under.matches('button')
        ? under
        : under.querySelector('button');
    pressed != null
        ? pressed.click()
        : under?.querySelector('a,input')?.focus();
  };
  final changed = ((JSObject _) {
    for (final page in _taken) {
      page.tree.device(_env());
    }
  }).toJS;
  _matchMedia('(prefers-color-scheme:dark)')
      .addEventListener('change', changed);
  _matchMedia('(pointer:coarse)').addEventListener('change', changed);
  _matchMedia('(prefers-reduced-motion:reduce)')
      .addEventListener('change', changed);
  _onWindow('resize', changed);
  final contact = ((_Event event) {
    final target = event.target;
    if (target == null) return;
    for (final page in _taken) {
      if (page.stateless.isNotEmpty) page.contact(target);
    }
  }).toJS;
  for (final type in const ['pointerover', 'pointerdown', 'focusin']) {
    _document.addEventListener(type, contact, true.toJS);
  }
  _document.addEventListener('keydown', ((_Key event) => _arrows(event)).toJS);
}

/// Takes over [element], which the server wrote from what [build] yields.
/// What was kept for [holder] before this is then handed over.
void _take(
  _Node element,
  _Node holder,
  Widget Function() build,
  void Function(_Node root) ready, {
  String mark = '',
  _Dress? dress,
  bool windowed = true,
}) {
  final tree = Retained(build, _env(), mark: mark);
  final page = _Page(tree, dress: dress, windowed: windowed)..ready = ready;
  var waiting = false;
  void draw() {
    waiting = false;
    page.draw();
    frameDrawn();
  }

  // As in Flutter, what comes by itself, such as text streaming in, waits for
  // the next frame, so all that came by then is one draw. What a press, an
  // animation's tick or a watched size changed is drawn before this frame, and
  // so is a hidden page, which has no frames.
  var queued = false;
  tree.wake = () {
    if (queued) return;
    if (drawNow > 0 || _inInput || _hidden) {
      queued = true;
      _soon(
        (() {
          queued = false;
          draw();
        }).toJS,
      );
    } else if (!waiting) {
      waiting = true;
      _onFrame(((JSAny _) => draw()).toJS);
    }
  };
  page.redraw = draw;

  // What takes longer than a slice is taken over in several.
  _until = _now() + _slice;
  final first = tree.first();
  dress?.call(first);
  page.findWindow();
  page.root = page.adopt(element, first, null);
  // How far each list is from its end, before anything is changed.
  page._settle(page.lists);
  _taken.add(page);
  // The pieces listen for presses before what was kept is handed over.
  page.takePieces();
  _give(holder);
}

/// Takes over the whole page [build] yields.
void attach(Widget Function() build) {
  overTime = () => _now() >= _until;
  _listen();
  final app = _document.getElementById('app');
  _take(
    app.firstElementChild!,
    app,
    build,
    (_) => app.setAttribute('data-ready', ''),
  );
}

/// Whether the device asks for dark colours.
bool prefersDark() => _env().dark;

/// Takes over the islands of the page, one in a task: one that is touched,
/// focused or pointed at at once, one that moves by itself when it is in view,
/// and the others while the browser has nothing else to do, those near what is
/// visible first. [islands] are those the script knows, and [later] those whose
/// code is fetched when the page has one; they move by themselves, so where
/// motion is reduced they stay as written until they are pressed.
Future<void> attachIslands(
  List<Island> islands, {
  Map<String, Future<Island> Function()> later = const {},
}) async {
  final named = {for (final island in islands) island.name: island};
  await drawn();
  overTime = () => _now() >= _until;
  _listen();
  final app = _document.getElementById('app');
  final found = _document.querySelectorAll('[data-island]');
  final waiting = [for (var i = 0; i < found.length; i++) found.item(i)];
  final queue = <_Node>[];
  var busy = false;
  late final void Function() next;
  final still = _env().still;
  final asleep = [
    for (final island in waiting)
      if (still && later.containsKey(island.getAttribute('data-island')))
        island,
  ];
  asleep.forEach(waiting.remove);
  var left = waiting.length;
  final fetched = <String, Future<Island>>{};

  // One island in each stretch of idle time, with a pause between two.
  var resting = false;
  void rest() {
    if (resting || waiting.isEmpty) return;
    resting = true;
    _later(
      (() {
        _whenIdle(() {
          resting = false;
          if (busy) return rest();
          if (waiting.isEmpty) return;
          queue.add(waiting.removeAt(0));
          busy = true;
          next();
        });
      }).toJS,
      _pause,
    );
  }

  void want(_Node element, {bool first = false}) {
    if (waiting.remove(element)) {
      first ? queue.insert(0, element) : queue.add(element);
    } else if (first && queue.remove(element)) {
      queue.insert(0, element);
    }
    if (busy || queue.isEmpty) return;
    busy = true;
    _later(next.toJS, 0);
  }

  next = () {
    final element = queue.removeAt(0);
    try {
      final name = element.getAttribute('data-island')!;
      final island = named[name];
      if (island == null) {
        // Its turn comes again when its code is here.
        (fetched[name] ??= later[name]!()).then((island) {
          named[name] = island;
          queue.insert(0, element);
          if (busy) return;
          busy = true;
          _later(next.toJS, 0);
        });
        return;
      }
      final read = [
        for (final scope in scopes.values)
          if (element.getAttribute('data-scope-${scope.name.toLowerCase()}')
              case final words?)
            (Widget child) => scope.decode(words, child),
      ];
      final dress = _Dress(element);
      _take(
        element,
        element,
        () => island.alone(read),
        (root) {
          root.setAttribute('data-ready', '');
          dress.attrs['data-ready'] = '';
          if (--left == 0) app.setAttribute('data-ready', '');
          rest();
        },
        mark: 'i${element.getAttribute('data-island-at')}',
        dress: dress,
        windowed: element.hasAttribute('data-island-window'),
      );
    } finally {
      busy = queue.isNotEmpty;
      if (busy) _later(next.toJS, 0);
    }
  };

  final touched = ((_Event event) {
    final island = event.target?.closest('[data-island]');
    if (island == null) return;
    // A press, not a pointer or the focus passing over it.
    final pressed =
        event.type == 'click' ||
        event.type == 'keydown' &&
            const ['Enter', ' '].contains(_Key(event).key);
    if (pressed && asleep.remove(island)) waiting.add(island);
    want(island, first: true);
  }).toJS;
  for (final type in const [
    'pointerover',
    'pointerdown',
    'focusin',
    'keydown',
    'click',
  ]) {
    _document.addEventListener(type, touched, true.toJS);
  }
  for (final island in _touchedEarly().toDart) {
    if (asleep.remove(island)) waiting.add(island as _Node);
    want(island as _Node, first: true);
  }

  // What has no box of its own is seen by the first below it that has one.
  bool moves(_Node island) =>
      island.hasAttribute('data-island-moves') ||
      later.containsKey(island.getAttribute('data-island'));
  final sight = _Sight(
    ((JSArray<_Seen> entries, _Sight sight) {
      for (final entry in entries.toDart) {
        if (!entry.isIntersecting) continue;
        sight.unobserve(entry.target);
        final island = (entry.target as JSObject).getProperty<JSObject>(
          'bbIsland'.toJS,
        ) as _Node;
        if (moves(island)) {
          want(island);
        } else if (waiting.remove(island)) {
          waiting.insert(0, island);
        }
      }
    }).toJS,
    JSObject(),
  );
  // Backwards, so that the first in view ends up first.
  for (final island in [...waiting.reversed, ...queue]) {
    var box = island;
    while (_computed(box).display == 'contents' &&
        box.firstElementChild != null) {
      box = box.firstElementChild!;
    }
    (box as JSObject).setProperty('bbIsland'.toJS, island as JSObject);
    sight.observe(box);
  }
  if (left == 0) app.setAttribute('data-ready', '');
  rest();
}
