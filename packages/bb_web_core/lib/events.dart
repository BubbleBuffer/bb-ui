/// What a handler reads from an event, and from the element it came from.
library;

export 'src/events_vm.dart' if (dart.library.js_interop) 'src/events_web.dart';
