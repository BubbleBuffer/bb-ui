// ShaderMask for the one shader and blend mode CSS has: a linear gradient kept
// where it is opaque, which is `mask-image`.
import 'dart:math' as math;

import 'animation.dart';
import 'events_vm.dart' if (dart.library.js_interop) 'events_web.dart';
import 'framework.dart';
import 'gestures.dart';
import 'node.dart';
import 'painting.dart';
import 'pointer.dart';
import 'ui.dart';
import 'widgets.dart';
import 'window_vm.dart' if (dart.library.js_interop) 'window_web.dart';

typedef ShaderCallback = Shader Function(Rect bounds);

class ShaderMask extends StatefulWidget {
  const ShaderMask({
    super.key,
    required this.shaderCallback,
    this.blendMode = BlendMode.modulate,
    this.child,
  });
  final ShaderCallback shaderCallback;
  final BlendMode blendMode;
  final Widget? child;
  @override
  State<ShaderMask> createState() => _ShaderMaskState();
}

class _ShaderMaskState extends State<ShaderMask> {
  /// The size of the box, once the page shows it.
  Size _size = Size.zero;
  SizeWatch? _sizes;

  void _measure() {
    if (!mounted) return;
    final element = domOf?.call(context);
    if (element == null) return;
    (_sizes ??= SizeWatch()).watch(sizedIn(element), _measure);
    final size = (context.findRenderObject()! as RenderBox).size;
    if (size != _size) setState(() => _size = size);
  }

  @override
  void dispose() {
    _sizes?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.blendMode != BlendMode.dstIn) {
      throw UnsupportedError(
        'ShaderMask on the web: only BlendMode.dstIn, not ${widget.blendMode}',
      );
    }
    SchedulerBinding.instance.addPostFrameCallback((_) => _measure());
    final mask = _size.isEmpty
        ? null
        : _mask(widget.shaderCallback(Offset.zero & _size), _size);
    return Dom(
      attrs: const {'data-tight': ''},
      css: {
        if (mask != null) ...{'-webkit-mask-image': mask, 'mask-image': mask},
      },
      children: [?widget.child],
    );
  }
}

/// [shader] as a CSS gradient over a box of [size].
String _mask(Shader shader, Size size) {
  final way = shader.to - shader.from;
  final length = way.distance;
  if (length == 0) return 'none';
  final x = way.dx / length, y = way.dy / length;
  // CSS runs its line through the middle, as long as reaches the corners.
  final line = (size.width * x).abs() + (size.height * y).abs();
  final from = shader.from;
  final first =
      (from.dx - size.width / 2) * x +
      (from.dy - size.height / 2) * y +
      line / 2;
  final stops = shader.stops;
  final colors = shader.colors;
  return 'linear-gradient(${cssNum(math.atan2(x, -y) * 180 / math.pi)}deg,${[for (var i = 0; i < colors.length; i++) '${colors[i].css} ${px(first + length * (stops?[i] ?? i / (colors.length - 1)))}'].join(',')})';
}
