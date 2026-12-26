/// Records uncaught errors. Needs Flutter, unlike `bb_app.dart`.
library;

import 'package:flutter/foundation.dart';

/// Takes one uncaught error; `LogBuffer.addError` fits. [source] is `flutter`
/// for [FlutterError.onError] and `platform` for [PlatformDispatcher.onError].
typedef ErrorRecorder = void Function(
  Object error,
  StackTrace? stack, {
  required String source,
});

FlutterExceptionHandler? _flutterHook;
bool Function(Object, StackTrace)? _platformHook;

/// Sends uncaught Flutter and platform errors to [record], then to the handler
/// that was there before, so the usual reporting still happens. Calling it
/// again while the hooks are in place does nothing.
void installErrorHooks(ErrorRecorder record) {
  void safely(Object error, StackTrace? stack, String source) {
    try {
      record(error, stack, source: source);
    } catch (_) {
      // A failing log must not hide the error from the handler before it.
    }
  }

  if (_flutterHook == null || !identical(FlutterError.onError, _flutterHook)) {
    final previous = FlutterError.onError ?? FlutterError.presentError;
    FlutterError.onError = _flutterHook = (details) {
      safely(details.exception, details.stack, 'flutter');
      previous(details);
    };
  }

  final dispatcher = PlatformDispatcher.instance;
  if (_platformHook == null || !identical(dispatcher.onError, _platformHook)) {
    final previous = dispatcher.onError;
    dispatcher.onError = _platformHook = (error, stack) {
      safely(error, stack, 'platform');
      return previous?.call(error, stack) ?? false;
    };
  }
}
