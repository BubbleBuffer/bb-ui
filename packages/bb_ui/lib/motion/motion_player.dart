// A MotionPlay that takes its frames from a ticker and tells its listeners.

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'motion_play.dart';

export 'motion_play.dart';

class MotionPlayer extends MotionPlay with ChangeNotifier {
  MotionPlayer(TickerProvider vsync, super.art, super.state) {
    _ticker = vsync.createTicker(tick);
  }

  late final Ticker _ticker;

  @override
  void woke() => _ticker.start();

  @override
  void slept() => _ticker.stop();

  @override
  void changed() => notifyListeners();

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
