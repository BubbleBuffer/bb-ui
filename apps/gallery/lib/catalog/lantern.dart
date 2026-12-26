// A small artwork for the motion entry: parity/motion/lantern.json. An app would
// have such a file among its assets.

import 'dart:convert';

import 'package:bb_ui/motion.dart';

final lantern = MotionArt.fromJson(jsonDecode(_json) as Map<String, Object?>);

const _json = '''
{
  "version": 1,
  "name": "lantern",
  "viewBox": [-10,-20,40,60],
  "stroke": {"cap":"round","join":"round","miterLimit":4},
  "enter": {"spring":{"stiffness":300,"damping":18,"mass":1}},
  "parts": [
    {"id":"handle","stroke":"ink","strokeWidth":2,"pivot":[10,-15],"d":"M2 -6C2 -18 18 -18 18 -6"},
    {"id":"glass","stroke":"#5b6b7a","strokeWidth":2,"fill":"#ffe9b8","pivot":[10,10],"d":"M0 -6H20l-4 32H4Z"},
    {"id":"flame","fill":"#e8743b","pivot":[10,18],"d":"M10 4q6 7 4 12a4.5 4.5 0 01-8 0Q4 11 10 4z"},
    {"id":"base","stroke":"accent","strokeWidth":4,"pivot":[10,10],"d":"M2 30L18 30"}
  ],
  "initial": "off",
  "states": {
    "off": {"set":{"flame":{"y":2,"scale":[0.4,0.2],"opacity":0},"base":{"drawn":0.5}}},
    "lit": {"set":{"handle":{"y":-1},"glass":{"scale":1.05}},"enter":{"spring":{"stiffness":200,"damping":12,"mass":1.5},"parts":{"flame":{"delay":0.06}}}}
  },
  "actions": {
    "flare": {"duration":0.7,"parts":{"flame":[{"t":0,"easing":"ease-out"},{"t":0.3,"y":-3,"scale":[0.8,1.5],"easing":"linear"},{"t":0.6,"y":-1,"scale":1.2,"opacity":0.6,"easing":"ease-in"},{"t":1}],"glass":[{"t":0,"easing":"ease-in"},{"t":0.5,"rotate":4},{"t":1}]}}
  },
  "loops": {
    "sway": {"duration":0.9,"parts":{"handle":[{"t":0,"rotate":-6},{"t":0.5,"rotate":6},{"t":1,"rotate":-6}],"flame":[{"t":0,"x":-1,"easing":"linear"},{"t":0.25,"scale":[1,1.1],"opacity":0.8,"easing":"ease-out"},{"t":0.5,"x":1,"easing":"ease-in"},{"t":1,"x":-1}]}}
  }
}
''';
