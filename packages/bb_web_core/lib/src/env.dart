import 'ui.dart';

/// What of the reader's device the Dart code can ask about. A page is built
/// once for each, and where the outcomes differ CSS chooses between them; the
/// browser builds for the one it is on.
class Env {
  const Env({
    this.dark = false,
    this.touch = false,
    this.still = false,
    this.window = const Size(1200, 800),
  });

  /// [still] is a reader who asked for less motion.
  final bool dark, touch, still;

  /// The window the code is told about. LayoutBuilder is told its own width.
  final Size window;
}

Env _env = const Env();

/// Told when a build asks about the device, or about the window's size.
void Function()? onDeviceRead, onWindowRead;

/// The device of what is being built.
Env get currentEnv {
  onDeviceRead?.call();
  return _env;
}

set currentEnv(Env env) => _env = env;

/// The window of the device, asked for by itself.
Size get windowSize {
  onWindowRead?.call();
  return _env.window;
}
