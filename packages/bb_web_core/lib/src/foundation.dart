import 'ui.dart';
import 'env.dart';

export 'dart:typed_data'
    show ByteData, Float32List, Float64List, Int32List, Uint8List;

export 'ui.dart' show VoidCallback;

class FlutterError extends Error {
  FlutterError(this.message);
  final String message;
  @override
  String toString() => message;
}

typedef ValueChanged<T> = void Function(T value);
typedef ValueGetter<T> = T Function();
typedef ValueSetter<T> = void Function(T value);

class Immutable {
  const Immutable();
}

const immutable = Immutable();
const protected = Immutable();
const mustCallSuper = Immutable();
const nonVirtual = Immutable();

const kIsWeb = true;
const kDebugMode = false;
const kReleaseMode = true;

enum TargetPlatform { android, fuchsia, iOS, linux, macOS, windows }

/// A touch screen is taken for a phone.
TargetPlatform get defaultTargetPlatform =>
    currentEnv.touch ? TargetPlatform.android : TargetPlatform.linux;

bool listEquals<T>(List<T>? a, List<T>? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null || a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

abstract class Listenable {
  const Listenable();
  factory Listenable.merge(Iterable<Listenable?> listenables) = _Merged;
  void addListener(VoidCallback listener);
  void removeListener(VoidCallback listener);
}

class _Merged extends Listenable {
  _Merged(this.all);
  final Iterable<Listenable?> all;
  @override
  void addListener(VoidCallback listener) {
    for (final one in all) {
      one?.addListener(listener);
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    for (final one in all) {
      one?.removeListener(listener);
    }
  }
}

mixin class ChangeNotifier implements Listenable {
  List<VoidCallback>? _listeners;
  @override
  void addListener(VoidCallback listener) => (_listeners ??= []).add(listener);
  @override
  void removeListener(VoidCallback listener) => _listeners?.remove(listener);
  void notifyListeners() {
    for (final listener in [...?_listeners]) {
      listener();
    }
  }

  void dispose() => _listeners = null;
}

abstract class ValueListenable<T> extends Listenable {
  const ValueListenable();
  T get value;
}

class ValueNotifier<T> extends ChangeNotifier implements ValueListenable<T> {
  ValueNotifier(this._value);
  T _value;
  @override
  T get value => _value;
  set value(T next) {
    if (next == _value) return;
    _value = next;
    notifyListeners();
  }
}

// What debugFillProperties overrides are written against.
class DiagnosticPropertiesBuilder {
  void add(Object property) {}
}

class DiagnosticsProperty<T> {
  DiagnosticsProperty(String? name, T? value, {Object? defaultValue});
}

class DoubleProperty extends DiagnosticsProperty<double?> {
  DoubleProperty(super.name, super.value, {super.defaultValue});
}

class IterableProperty<T> extends DiagnosticsProperty<Iterable<T>?> {
  IterableProperty(super.name, super.value, {super.defaultValue});
}

mixin Diagnosticable {
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {}
}
