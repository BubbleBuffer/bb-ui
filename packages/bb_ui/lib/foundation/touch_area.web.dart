// A touch area on the web: the room is a box with the child in its middle, and
// what is around the child is its controls' own hit area, so that the browser
// hovers and presses there as on the control.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import 'touch_area.dart';

/// A control reaches past its own edges by the frame's inset, on the sides its
/// row has not turned off (`--touch-l` and the like, 0), so that a press on a
/// frame around the controls lands on the nearest one.
String _by(String side) => 'var(--touch-$side,1)*var(--touch-inset,0px)';

/// The area's least size composes with a control's own hit area, which stands
/// in a later layer and replaces the rest. A press around the child lands on
/// the control next to it.
final _rules = [
  '@layer r{:where([data-touch]) :where(button,a,[role=button])'
      '{position:relative}'
      ':where([data-touch]) :where(button,a,[role=button])::before{content:\'\';'
      'position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);'
      'width:calc(100% + ${_by('l')} + ${_by('r')});'
      'height:calc(100% + ${_by('t')} + ${_by('b')});'
      'margin-left:calc((${_by('r')} - ${_by('l')})/2);'
      'margin-top:calc((${_by('b')} - ${_by('t')})/2)}}',
  ':where([data-touch]) :where(button,a,[role=button])::before{'
      'min-width:var(--touch-w);min-height:var(--touch-h)}',
];

Widget webTouchArea(BuildContext context, TouchArea area) => Dom(
  attrs: const {'data-touch': ''},
  css: {
    '--touch-w': px(area.minWidth),
    '--touch-h': px(area.minHeight),
    '--touch-inset': px(area.inset),
    if (area.reach)
      'display': 'contents'
    else ...{
      'justify-content': 'center',
      if (area.minWidth > 0) ...{
        'min-width': px(area.minWidth),
        'align-items': 'center',
      },
      'min-height': px(area.minHeight),
    },
  },
  children: [PageRules(_rules), ?area.child],
);
