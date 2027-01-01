// Keys and what they ask for, as Flutter has it. A handler stands on the
// element of its widget, so a key is heard from the focused element upwards.
import 'framework.dart';
import 'gestures.dart';
import 'node.dart';
import 'pointer.dart';
import 'ui.dart';
import 'route_dom_vm.dart'
    if (dart.library.js_interop) 'route_dom_web.dart'
    as dom;
import 'widgets.dart';

/// Which keys a shortcut is.
abstract class ShortcutActivator {
  const ShortcutActivator();
  bool accepts(KeyEvent event, HardwareKeyboard state);
}

bool _down(KeyEvent event, bool repeats) =>
    event is KeyDownEvent || repeats && event is KeyRepeatEvent;

/// A key with exactly the modifiers named.
class SingleActivator extends ShortcutActivator {
  const SingleActivator(
    this.trigger, {
    this.control = false,
    this.shift = false,
    this.alt = false,
    this.meta = false,
    this.includeRepeats = true,
  });
  final LogicalKeyboardKey trigger;
  final bool control, shift, alt, meta, includeRepeats;

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      _down(event, includeRepeats) &&
      event.logicalKey == trigger &&
      control == state.isControlPressed &&
      shift == state.isShiftPressed &&
      alt == state.isAltPressed &&
      meta == state.isMetaPressed;
}

/// A key that types [character], whether Shift is needed for it or not.
class CharacterActivator extends ShortcutActivator {
  const CharacterActivator(
    this.character, {
    this.control = false,
    this.alt = false,
    this.meta = false,
    this.includeRepeats = true,
  });
  final String character;
  final bool control, alt, meta, includeRepeats;

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      _down(event, includeRepeats) &&
      event.character == character &&
      control == state.isControlPressed &&
      alt == state.isAltPressed &&
      meta == state.isMetaPressed;
}

/// Keys held together, and no others.
class LogicalKeySet extends ShortcutActivator {
  LogicalKeySet(
    LogicalKeyboardKey key1, [
    LogicalKeyboardKey? key2,
    LogicalKeyboardKey? key3,
    LogicalKeyboardKey? key4,
  ]) : keys = {key1, ?key2, ?key3, ?key4};
  LogicalKeySet.fromSet(this.keys);
  final Set<LogicalKeyboardKey> keys;

  /// A modifier by either of its keys, or by neither of the two.
  static String? _modifier(LogicalKeyboardKey key) {
    final name = key.keyLabel.replaceFirst(RegExp(r'(Left|Right)$'), '');
    return const {'Control', 'Shift', 'Alt', 'Meta'}.contains(name)
        ? name
        : null;
  }

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) {
    if (!_down(event, true)) return false;
    final named = {for (final key in keys) ?_modifier(key)};
    final plain = {
      for (final key in keys)
        if (_modifier(key) == null) key,
    };
    final held = {
      for (final key in state.logicalKeysPressed)
        if (_modifier(key) == null) key,
      if (_modifier(event.logicalKey) == null) event.logicalKey,
    };
    return (_modifier(event.logicalKey) != null ||
            plain.contains(event.logicalKey)) &&
        named.contains('Control') == state.isControlPressed &&
        named.contains('Shift') == state.isShiftPressed &&
        named.contains('Alt') == state.isAltPressed &&
        named.contains('Meta') == state.isMetaPressed &&
        held.length == plain.length &&
        held.containsAll(plain);
  }
}

/// Every key pressed on the page, wherever the focus is. The modifiers are
/// those of the last key heard.
class HardwareKeyboard {
  HardwareKeyboard._();
  static final instance = HardwareKeyboard._();
  final _handlers = <bool Function(KeyEvent event), void Function()>{};
  final _pressed = <LogicalKeyboardKey>{};
  var _watching = false;

  bool get isShiftPressed => shiftHeld;
  bool get isControlPressed => controlHeld;
  bool get isAltPressed => altHeld;
  bool get isMetaPressed => metaHeld;
  Set<LogicalKeyboardKey> get logicalKeysPressed => {..._pressed};
  bool isLogicalKeyPressed(LogicalKeyboardKey key) => _pressed.contains(key);

  /// Keeps count of what is held, from before any handler is asked.
  void watch() {
    if (_watching) return;
    _watching = true;
    everyKey((event) {
      final key = keyOf(event)!;
      if (key is! KeyUpEvent) {
        _pressed.add(key.logicalKey);
        // macOS says nothing of a key let go while Command is held.
      } else if (key.logicalKey.keyLabel.startsWith('Meta')) {
        _pressed.clear();
      } else {
        _pressed.remove(key.logicalKey);
      }
    });
    onHidden((_) => _pressed.clear());
    onLeft(_pressed.clear);
  }

  void addHandler(bool Function(KeyEvent event) handler) {
    watch();
    _handlers[handler] ??= everyKey((event) {
      if (handler(keyOf(event)!)) keyHeld(event);
    });
  }

  void removeHandler(bool Function(KeyEvent event) handler) =>
      _handlers.remove(handler)?.call();
}

/// Whether a field the key is typed into has it for its own: what types, moves
/// the caret, deletes, copies or undoes is not a shortcut there.
bool _fields(KeyEvent key, HardwareKeyboard keys) {
  final name = key.logicalKey.keyLabel;
  final moves =
      name.startsWith('Arrow') ||
      const {'Backspace', 'Delete', 'Home', 'End'}.contains(name);
  if (keys.isControlPressed || keys.isMetaPressed)
    return moves || const {'a', 'c', 'v', 'x', 'y', 'z'}.contains(name);
  if (keys.isAltPressed) return moves;
  return moves ||
      key.character != null ||
      const {'Enter', 'NumpadEnter', 'PageUp', 'PageDown'}.contains(name);
}

/// The key [event] brought, unless it is not for a shortcut.
KeyEvent? _asked(Object? event) {
  if (composing(event)) return null;
  final key = keyOf(event)!;
  return typing(event) && _fields(key, HardwareKeyboard.instance) ? null : key;
}

/// Keys pressed at or below [child] ask for an intent, as seen from where the
/// focus is. A key that no enabled action answers goes on.
class Shortcuts extends StatelessWidget {
  const Shortcuts({super.key, required this.shortcuts, required this.child});
  final Map<ShortcutActivator, Intent> shortcuts;
  final Widget child;

  /// The deepest element below [from] that shows where [event] happened.
  static Element _at(Element from, Object? event) {
    Element? found;
    from.visitChildElements((child) {
      if (found != null) return;
      final element = child;
      final shown = domOf?.call(element);
      if (shown != null && dom.under(shown, event)) found = _at(element, event);
    });
    return found ?? from;
  }

  @override
  Widget build(BuildContext context) => Merge(
    on: {
      'keydown': (event) {
        final key = _asked(event);
        if (key == null) return;
        for (final MapEntry(key: activator, value: intent)
            in shortcuts.entries) {
          if (!activator.accepts(key, HardwareKeyboard.instance)) continue;
          final run = Actions.handler(_at(context as Element, event), intent);
          if (run == null) continue;
          keyTaken(event);
          run();
          return;
        }
      },
    },
    child: child,
  );
}

class CallbackShortcuts extends StatelessWidget {
  const CallbackShortcuts({
    super.key,
    required this.bindings,
    required this.child,
  });
  final Map<ShortcutActivator, VoidCallback> bindings;
  final Widget child;
  @override
  Widget build(BuildContext context) => Merge(
    on: {
      'keydown': (event) {
        final key = _asked(event);
        if (key == null) return;
        for (final MapEntry(key: activator, value: run)
            in bindings.entries.toList()) {
          if (!activator.accepts(key, HardwareKeyboard.instance)) continue;
          keyTaken(event);
          run();
        }
      },
    },
    child: child,
  );
}

/// A control of its own: it takes the focus and the keys named in [shortcuts],
/// which ask [actions] or those above.
class FocusableActionDetector extends StatelessWidget {
  const FocusableActionDetector({
    super.key,
    this.enabled = true,
    this.focusNode,
    this.shortcuts = const {},
    this.actions = const {},
    this.onShowFocusHighlight,
    this.onFocusChange,
    required this.child,
  });
  final bool enabled;
  final FocusNode? focusNode;
  final Map<ShortcutActivator, Intent> shortcuts;
  final Map<Type, Action<Intent>> actions;
  final void Function(bool shown)? onShowFocusHighlight;
  final void Function(bool focused)? onFocusChange;
  final Widget child;

  @override
  Widget build(BuildContext context) => Actions(
    actions: enabled ? actions : const {},
    child: Shortcuts(
      shortcuts: enabled ? shortcuts : const {},
      child: Focus(
        focusNode: focusNode,
        canRequestFocus: enabled,
        // Takes the focus itself where nothing inside does.
        onFocusChange: onFocusChange ?? (_) {},
        child: Dom(
          on: {
            'focusin': (event) =>
                onShowFocusHighlight?.call(enabled && focusVisible(event)),
            'focusout': (event) => onShowFocusHighlight?.call(false),
          },
          children: [child],
        ),
      ),
    ),
  );
}
