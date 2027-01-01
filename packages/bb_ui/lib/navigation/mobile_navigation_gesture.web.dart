// A browser goes back with its own swipe and its Back button, which the
// stand-in's Navigator follows: the page does not take the finger itself.
//
// No drag starts on the web, so none is asked about or told.
// Not on the web, MobileNavigationGesture: enabled, canStart, onStart, onUpdate, onEnd, onCancel
import 'package:flutter/widgets.dart';

import 'mobile_navigation_gesture.dart';

Widget webMobileNavigationGesture(
  BuildContext context,
  MobileNavigationGesture gesture,
) => gesture.child;
