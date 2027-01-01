// A menu row on the web is the list row; there is no route for it to close.
import 'package:flutter/widgets.dart';

import '../lists/list_row.dart';
import 'menu.dart';

Widget webMenuItem(BuildContext context, MenuItem item) {
  if (item.closesMenu) throw UnsupportedError('MenuItem.closesMenu');
  if (item.onHover != null) throw UnsupportedError('MenuItem.onHover');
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
  );
}
