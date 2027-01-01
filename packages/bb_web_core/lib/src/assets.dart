/// The files an app ships, read by their path in it.
library;

export 'assets_vm.dart' if (dart.library.js_interop) 'assets_web.dart';
