// Selection is the browser's own: a box says whether its text can be selected,
// and what is not said is handed down to it. A page's text can be; that of an
// app (a `WidgetsApp`) only where one of these says so.
import 'framework.dart';
import 'node.dart';
import 'painting.dart';
import 'text.dart';
import 'ui.dart';
import 'widgets.dart';

Widget _selectable(Widget child) =>
    Merge(attrs: const {'data-select': ''}, child: child);

/// Text below [child] can be selected and copied, controls apart.
class SelectionArea extends StatelessWidget {
  const SelectionArea({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => _selectable(child);
}

/// The browser's own menu is translated by the browser: nothing to load.
abstract final class DefaultMaterialLocalizations {
  static const delegate = Object();
}

/// Text of a web page can be selected as it is.
const emptyTextSelectionControls = Object();

/// A kit's handles and menu for selected text. The browser's own stand here.
abstract class TextSelectionControls {}

class SelectableRegion extends StatelessWidget {
  const SelectableRegion({
    super.key,
    required this.selectionControls,
    required this.child,
  });
  final Object selectionControls;
  final Widget child;
  @override
  Widget build(BuildContext context) => _selectable(child);
}

/// Of Flutter's containers only the one that keeps its text out of a selection.
class SelectionContainer extends StatelessWidget {
  const SelectionContainer.disabled({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Merge(attrs: const {'data-unselect': ''}, child: child);
}

class SelectableText extends StatelessWidget {
  const SelectableText(
    String this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
  }) : span = null;
  const SelectableText.rich(
    TextSpan this.span, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
  }) : data = null;
  final String? data;
  final TextSpan? span;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  @override
  Widget build(BuildContext context) => _selectable(
    span == null
        ? Text(data!, style: style, textAlign: textAlign, maxLines: maxLines)
        : Text.rich(
            span!,
            style: style,
            textAlign: textAlign,
            maxLines: maxLines,
          ),
  );
}
