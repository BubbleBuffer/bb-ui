// The sheet a SelectButton opens in a compact window, for the button and its
// web part. Not part of the kit's library.
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../dialogs/sheet.dart';

/// The option picked, or null where the sheet was left without one.
Future<T?> showSelectSheet<T>(
  BuildContext context, {
  required String? header,
  required List<T> options,
  required String Function(T) labelOf,
  required String? Function(T) detailOf,
  required T? value,
}) => showSheet<T>(
  context,
  (ctx) => SheetSurface(
    children: [
      if (header != null) SheetHeader(header),
      for (final o in options)
        SheetItem(
          key: ValueKey('option-${labelOf(o)}'),
          label: labelOf(o),
          detail: detailOf(o),
          selected: o == value,
          intent: Run(() => Navigator.of(ctx).pop(o)),
        ),
    ],
  ),
);
