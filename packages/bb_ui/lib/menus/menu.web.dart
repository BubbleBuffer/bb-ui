// A menu row on the web is the list row, without following the pointer.
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../lists/list_row.dart';
import 'menu.dart';

Widget webMenuItem(BuildContext context, MenuItem item) {
  if (item.onHover != null) throw UnsupportedError('MenuItem.onHover');
  VoidCallback Function(VoidCallback handler)? wrap;
  if (item.closesMenu &&
      item.intent is! PickIntent<Object?> &&
      ModalRoute.of(context) is PopoverRoute) {
    final navigator = Navigator.of(context);
    wrap = (handler) => () {
      navigator.pop();
      handler();
    };
  }
  return ListRow(
    label: item.label,
    intent: item.intent,
    icon: item.icon,
    leading: item.leading,
    detail: item.detail,
    trailing: item.trailing,
    selected: item.selected,
    danger: item.danger,
    touchTarget: false,
    markAs: MenuItem,
    controlKey: item.key,
    enabled: item.enabled,
    firstLine: item.firstLine,
    wrapHandler: wrap,
  );
}
