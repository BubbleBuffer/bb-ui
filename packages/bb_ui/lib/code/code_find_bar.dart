// The bar above the code: a search with its places, or a line to go to.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../fields/field.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'code_view_controller.dart';

class CodeFindBar extends StatefulWidget {
  const CodeFindBar({
    super.key,
    required this.controller,
    required this.line,
    required this.initial,
    required this.onClose,
  });

  final CodeViewController controller;

  /// Whether it asks for a line number instead of a text.
  final bool line;

  /// What the search starts with.
  final String initial;
  final VoidCallback onClose;

  @override
  State<CodeFindBar> createState() => _CodeFindBarState();
}

class _CodeFindBarState extends State<CodeFindBar> {
  late final _text = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.initial,
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: widget.initial.length,
      ),
    ),
  );
  final _focus = FocusNode();

  CodeViewController get _view => widget.controller;

  @override
  void initState() {
    super.initState();
    // `autofocus` leaves the focus with the code when it is there.
    _focus.requestFocus();
    if (!widget.line && widget.initial.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _view.find(widget.initial);
      });
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    if (!widget.line) {
      HardwareKeyboard.instance.isShiftPressed
          ? _view.findPrevious()
          : _view.findNext();
      // Enter goes on through the places, so the field keeps the focus.
      _focus.requestFocus();
      return;
    }
    final number = int.tryParse(_text.text);
    if (number == null) return;
    widget.onClose();
    _view.goToLine(number);
  }

  Widget _places(BuildContext context) => ListenableBuilder(
    listenable: _view,
    builder: (context, _) {
      final all = _view.found.length;
      if (_view.query.isEmpty) return const SizedBox.shrink();
      final most = all >= CodeViewController.mostFound ? '+' : '';
      return Semantics(
        liveRegion: true,
        label: all == 0 ? 'Not found' : '${_view.current + 1} of $all$most',
        excludeSemantics: true,
        child: Text(
          '${_view.current + 1}/$all$most',
          style: ts(context.type.caption, context.colors.textSecondary),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final size = context.touch ? null : ControlSize.sm;
    Button icon(Ico icon, String label, VoidCallback run) => Button.icon(
      icon,
      size: size,
      glyph: IconSize.sm,
      semanticLabel: label,
      intent: Run(run),
    );
    return Padding(
      padding: const EdgeInsets.all(Space.xs),
      child: Row(
        children: [
          Expanded(
            child: Field(
              controller: _text,
              focusNode: _focus,
              autocorrect: false,
              mono: !widget.line,
              size: size,
              placeholder: widget.line
                  ? 'Line, 1 to ${_view.lines.length}'
                  : 'Find',
              keyboardType: widget.line ? TextInputType.number : null,
              textInputAction: widget.line
                  ? TextInputAction.go
                  : TextInputAction.search,
              inputFormatters: [
                if (widget.line) FilteringTextInputFormatter.digitsOnly,
              ],
              onChanged: widget.line ? null : _view.find,
              onSubmitted: (_) => _submit(),
              trailing: widget.line
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _places(context),
                        const Gap(Space.xs),
                        ListenableBuilder(
                          listenable: _view,
                          builder: (context, _) => Button.quiet(
                            label: 'Aa',
                            size: ControlSize.xs,
                            touchTarget: false,
                            selected: _view.matchCase,
                            semanticLabel: 'Match case',
                            tooltip: 'Match case',
                            intent: Run(
                              () => _view.find(
                                _text.text,
                                matchCase: !_view.matchCase,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const Gap(Space.xs),
          if (widget.line)
            icon(Ico.arrowRight, 'Go', _submit)
          else ...[
            icon(Ico.arrowUp, 'Previous', _view.findPrevious),
            icon(Ico.arrowDown, 'Next', _view.findNext),
          ],
          icon(Ico.close, 'Close', widget.onClose),
        ],
      ),
    );
  }
}
