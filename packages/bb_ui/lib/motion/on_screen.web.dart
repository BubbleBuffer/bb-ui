// The stand-in has no render tree to walk: the browser says what is in the
// window.
import 'package:flutter/rendering.dart';

bool web$$isOnScreen(RenderObject? box) => box is RenderBox && box.onScreen;
