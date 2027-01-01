// A row of buttons that stacks when their labels do not fit: the browser says
// how wide they are once they are in the page.
import 'dart:math' as math;

import 'package:bb_web_core/web.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'dialog_buttons.dart';

Widget webDialogButtons(BuildContext context, DialogButtons buttons) =>
    _Buttons(buttons);

class _Buttons extends StatefulWidget {
  const _Buttons(this.buttons);
  final DialogButtons buttons;
  @override
  State<_Buttons> createState() => _ButtonsState();
}

class _ButtonsState extends State<_Buttons> {
  var _keys = <GlobalKey>[];

  /// The least width of the row, once measured.
  double? _need;
  var _stacked = false;

  /// Whether the buttons are as wide as their labels, so that they can be
  /// measured as they stand.
  bool get _natural =>
      _need == null || !_stacked && widget.buttons.row == DialogRow.end;

  void _measure() {
    if (!mounted) return;
    final width = context.size?.width ?? 0;
    if (width == 0) return;
    var need = _need;
    if (_natural) {
      final wide = [
        for (final key in _keys) key.currentContext?.size?.width ?? 0,
      ];
      need = Space.sm * (wide.length - 1);
      if (widget.buttons.row == DialogRow.even) {
        final main = wide.skip(widget.buttons.hasLeading ? 1 : 0);
        need += main.reduce(math.max) * main.length;
        if (widget.buttons.hasLeading) need += wide.first;
      } else {
        need += wide.fold<double>(0, (sum, w) => sum + w);
      }
    }
    final stacked = need! > width + 1;
    if (need == _need && stacked == _stacked) return;
    setState(() {
      _need = need;
      _stacked = stacked;
    });
  }

  @override
  Widget build(BuildContext context) {
    // A window of another width asks again.
    MediaQuery.sizeOf(context);
    final w = widget.buttons;
    final row = w.row;
    if (_keys.length != w.children.length) {
      _keys = [for (final _ in w.children) GlobalKey()];
      _need = null;
      _stacked = false;
    }
    final stacked = row == DialogRow.none || _stacked;
    if (row != DialogRow.none) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _measure());
    }
    final all = [
      for (final (i, child) in w.children.indexed)
        Dom(
          key: _keys[i],
          css: {
            if (!stacked && row == DialogRow.even && _need != null)
              if (i > 0 || !w.hasLeading) ...const {
                'flex': '1 1 0',
                'min-width': '0',
              } else
                'flex': '0 0 auto'
            else ...{
              'flex': '0 0 auto',
              // The leading one stays at the start of a row.
              if (!stacked && i == 0 && w.hasLeading)
                'margin-inline-end': 'auto',
            },
          },
          children: [child],
        ),
    ];
    return Dom(
      fill: true,
      css: {
        'display': 'flex',
        'flex-direction': stacked ? 'column' : 'row',
        'align-items': stacked ? 'stretch' : 'center',
        'justify-content': stacked ? 'flex-start' : 'flex-end',
        'gap': px(Space.sm),
        'width': '100%',
      },
      // Stacked, the main one is on top and the leading one last, and the Tab
      // key goes the way they read.
      children: stacked
          ? [
              ...all.skip(w.hasLeading ? 1 : 0).toList().reversed,
              if (w.hasLeading) all.first,
            ]
          : all,
    );
  }
}
