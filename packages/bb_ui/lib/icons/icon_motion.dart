// Icons that move from one drawing to another: the kit's motion player with an
// icon's colours, triggers and reduced motion. Internal; Icon20 is the way in.

import 'package:flutter/widgets.dart';

import '../motion/motion_data.dart';
import '../motion/motion_paint.dart';
import '../motion/motion_player.dart';
import '../tokens.dart';
import 'bubble_icons.dart';
import 'icons.dart';
import 'stroke_path.dart';

part 'motions.g.dart';

/// Tells the icons inside a control that it was pressed.
class PressCue extends InheritedWidget {
  const PressCue({super.key, required this.presses, required super.child});
  final Listenable presses;

  @override
  bool updateShouldNotify(PressCue old) => presses != old.presses;
}

/// Draws [icon] and moves to the next one when it changes. An icon with an
/// action plays it when the control around it is pressed or [playOn] changes.
/// At rest it paints
/// exactly what [IcoPainter] does.
class MovingIcon extends StatefulWidget {
  const MovingIcon(
    this.icon, {
    super.key,
    required this.art,
    required this.size,
    required this.color,
    this.bean,
    this.playOn,
  });
  final Ico icon;
  final Object? playOn;
  final MotionData art;
  final double size;
  final Color color;
  final Color? bean;

  @override
  State<MovingIcon> createState() => _MovingIconState();
}

class _MovingIconState extends State<MovingIcon>
    with SingleTickerProviderStateMixin {
  late final MotionPlayer _player;
  Listenable? _presses;

  @override
  void initState() {
    super.initState();
    _player = MotionPlayer(this, widget.art, widget.icon.state);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _listen(context.dependOnInheritedWidgetOfExactType<PressCue>()?.presses);
  }

  void _listen(Listenable? presses) {
    if (presses == _presses) return;
    _presses?.removeListener(_play);
    _presses = presses?..addListener(_play);
  }

  void _play() {
    final action = widget.icon.action;
    if (action == null || Motion.of(context).reduced) return;
    _player.play(action);
  }

  @override
  void didUpdateWidget(MovingIcon old) {
    super.didUpdateWidget(old);
    if (old.playOn != widget.playOn) _play();
    if (old.icon == widget.icon) return;
    _player.enter(widget.icon.state, atOnce: Motion.of(context).reduced);
  }

  @override
  void dispose() {
    _listen(null);
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(widget.size),
    painter: MovingIcoPainter(
      widget.icon,
      widget.color,
      bean: widget.bean,
      player: _player,
    ),
  );
}

class MovingIcoPainter extends IcoPainter {
  const MovingIcoPainter(
    super.icon,
    super.color, {
    super.bean,
    required this.player,
  }) : super(repaint: player);

  final MotionPlayer player;

  @override
  void paint(Canvas canvas, Size size) {
    if (!player.moving) return super.paint(canvas, size);
    paintInk(
      canvas,
      Offset.zero & size,
      color,
      (ink) => paintMotion(
        canvas,
        player,
        ink: ink,
        accent: bean ?? ink,
        small: isSmallIcon(size.height),
      ),
    );
  }
}
