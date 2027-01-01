// What an app asks of the device: the clipboard and a tick of the vibrator.
import 'events_vm.dart' if (dart.library.js_interop) 'events_web.dart';

class ClipboardData {
  const ClipboardData({this.text});
  final String? text;
}

abstract final class Clipboard {
  static const kTextPlain = 'text/plain';

  static Future<void> setData(ClipboardData data) =>
      writeClipboard(data.text ?? '');

  /// Null where the browser does not let the page read it.
  static Future<ClipboardData?> getData(String format) async {
    final text = await readClipboard();
    return text == null ? null : ClipboardData(text: text);
  }
}

/// A phone that can vibrates; the others, iPhones among them, have no way to.
abstract final class HapticFeedback {
  static Future<void> _tick(int milliseconds) {
    vibrate(milliseconds);
    return Future.value();
  }

  static Future<void> lightImpact() => _tick(10);
  static Future<void> mediumImpact() => _tick(20);
  static Future<void> heavyImpact() => _tick(30);
  static Future<void> selectionClick() => _tick(8);
}
