/// What draws a painter and measures words: SVG in the VM, where the page is
/// written, and a canvas in the browser.
library;

export 'draw_vm.dart' if (dart.library.js_interop) 'draw_web.dart';
