import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../fields/field.dart';
import 'panel.dart';

/// Asks for a name, for something new or in place of [initial], which is then
/// selected. Completes with the name without the spaces around it, or null when
/// it was closed.
///
/// Enter confirms. The button is disabled while there is no name, or while
/// [problem] says what is wrong with it, such as a name that is taken; that
/// shows below the field once something is typed.
///
/// [title] says what gets the name, and [confirmLabel] is the verb alone, in one
/// word, or two when one is unclear.
///
/// - Good: 'New model' with 'Create'.
/// - Bad: 'Enter a name' with 'Create new model'.
Future<String?> askName(
  BuildContext context, {
  required String title,
  String initial = '',
  String label = 'Name',
  String confirmLabel = 'Save',
  String? Function(String name)? problem,
}) {
  // What the button does with the name there is now; null while it is no good.
  final done = ValueNotifier<VoidCallback?>(null);
  return showPanel<String>(
    context,
    title: title,
    place: PanelPlace.middle,
    builder: (context) =>
        _AskName(initial: initial, label: label, problem: problem, done: done),
    footer: (context) => ValueListenableBuilder(
      valueListenable: done,
      builder: (context, done, _) => Button.primary(
        key: const ValueKey('ask-name-ok'),
        label: confirmLabel,
        expand: true,
        intent: Run(done),
      ),
    ),
  );
}

class _AskName extends StatefulWidget {
  const _AskName({
    required this.initial,
    required this.label,
    required this.problem,
    required this.done,
  });
  final String initial, label;
  final String? Function(String name)? problem;
  final ValueNotifier<VoidCallback?> done;

  @override
  State<_AskName> createState() => _AskNameState();
}

class _AskNameState extends State<_AskName> {
  late final _text = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.initial,
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: widget.initial.length,
      ),
    ),
  );
  bool _typed = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String get _name => _text.text.trim();
  String? get _problem => _name.isEmpty ? null : widget.problem?.call(_name);

  void _check() =>
      widget.done.value = _name.isEmpty || _problem != null ? null : _done;

  void _done() => Navigator.of(context).pop(_name);

  @override
  Widget build(BuildContext context) => Field(
    fieldKey: const ValueKey('ask-name'),
    controller: _text,
    label: widget.label,
    error: _typed ? _problem : null,
    autofocus: true,
    textInputAction: TextInputAction.done,
    textCapitalization: TextCapitalization.sentences,
    onChanged: (_) => setState(() {
      _typed = true;
      _check();
    }),
    onSubmitted: (_) => widget.done.value?.call(),
  );
}
