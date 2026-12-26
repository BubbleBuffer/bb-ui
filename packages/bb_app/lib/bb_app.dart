/// Parts every app needs besides its UI. Pure Dart: no Flutter, no
/// `dart:io`, no plugins. The Flutter error hooks are in `error_hooks.dart`.
library;

export 'src/log_buffer.dart' show LogBuffer, LogLine, LoggedError;
export 'src/redact.dart'
    show
        isSensitiveName,
        minSecretLength,
        redactField,
        redactText,
        redacted,
        redactedBlob,
        redactionMark;
export 'src/shake.dart' show ShakeDetector;
