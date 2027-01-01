/// The browser's pointers and keys. The written page has none.
library;

export 'pointer_vm.dart' if (dart.library.js_interop) 'pointer_web.dart';
