// CodeView: a file to read. Only the rows on screen exist, and only their
// lines are coloured.

import 'package:flutter/widgets.dart';

import '../buttons/settings_buttons.dart';
import '../tokens.dart';
import 'code_mark.dart';
import 'code_pane.dart';
import 'code_scope.dart';
import 'code_view_controller.dart';

/// Shows [code] with line numbers, to read, search and copy from. It fills the
/// height it gets.
///
/// ```dart
/// CodeView(
///   source,
///   title: 'lib/main.dart',
///   marks: const [CodeMark.error(12, "Expected to find ';'.")],
/// )
/// ```
///
/// The colours come from the [CodeLanguages] above it. Copied code has no line
/// numbers. Ctrl+F searches, Ctrl+G goes to a line, F8 to the next mark; Tab
/// goes on to the next control.
class CodeView extends CodePane {
  const CodeView(
    this.code, {
    super.key,
    this.title,
    this.language,
    this.marks = const [],
    this.wrap = false,
    this.toolbar = true,
    this.controller,
    this.focusNode,
  });

  final String code;

  /// The file's name, above the code. Its ending picks the language too.
  @override
  final String? title;

  /// The language, as a fence or a file ending names it, when the [title] does
  /// not tell.
  @override
  final String? language;

  /// Marked lines, each with its message below it.
  @override
  final List<CodeMark> marks;

  /// Whether long lines start out wrapped. The person can switch it.
  @override
  final bool wrap;

  /// The bar above the code with the [title] and the buttons. An app that
  /// leaves it out gives these through the [controller].
  @override
  final bool toolbar;

  @override
  final CodeViewController? controller;
  @override
  final FocusNode? focusNode;

  @override
  State<CodeView> createState() => _CodeViewState();
}

class _CodeViewState extends CodePaneState<CodeView> {
  CodeViewController? _own;

  @override
  CodeViewController get controller =>
      widget.controller ?? (_own ??= CodeViewController());

  @override
  void initState() {
    controller.setLines(CodeViewController.split(widget.code));
    super.initState();
  }

  @override
  void didUpdateWidget(CodeView old) {
    final before = old.controller ?? _own ?? controller;
    final other = !identical(before, controller);
    if (other || old.code != widget.code) {
      controller.setLines(CodeViewController.split(widget.code));
      linesChanged();
    }
    controllerChanged(before);
    super.didUpdateWidget(old);
  }

  @override
  void dispose() {
    super.dispose();
    _own?.dispose();
  }

  @override
  List<Widget> lastButtons(BuildContext context, ControlSize? size) => [
    CopyButton(widget.code, size: size ?? context.metrics.control),
  ];
}
