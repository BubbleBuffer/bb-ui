import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../fields/field.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'panel.dart';

/// Asks for a name, for something new or in place of [initial], which is then
/// selected. Completes with the name without the spaces around it, or null when
/// it was closed.
///
/// Enter confirms. The button is disabled while there is no name, or while
/// [problem] says what is wrong with it, such as a name that is taken; that
/// shows below the field once something is typed.
Future<String?> askName(
  BuildContext context, {
  required String title,
  String initial = '',
  String label = 'Name',
  String confirmLabel = 'Save',
  String? Function(String name)? problem,
}) => showPanel<String>(
  context,
  title: title,
  place: PanelPlace.middle,
  builder: (context) => _AskName(
    initial: initial,
    label: label,
    confirmLabel: confirmLabel,
    problem: problem,
  ),
);

class _AskName extends StatefulWidget {
  const _AskName({
    required this.initial,
    required this.label,
    required this.confirmLabel,
    required this.problem,
  });
  final String initial, label, confirmLabel;
  final String? Function(String name)? problem;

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
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String get _name => _text.text.trim();
  String? get _problem => _name.isEmpty ? null : widget.problem?.call(_name);

  void _done() {
    if (_name.isEmpty || _problem != null) return;
    Navigator.of(context).pop(_name);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Field(
        fieldKey: const ValueKey('ask-name'),
        controller: _text,
        label: widget.label,
        error: _typed ? _problem : null,
        autofocus: true,
        textInputAction: TextInputAction.done,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() => _typed = true),
        onSubmitted: (_) => _done(),
      ),
      const Gap(Space.lg),
      Button.primary(
        key: const ValueKey('ask-name-ok'),
        label: widget.confirmLabel,
        expand: true,
        intent: Run(_name.isEmpty || _problem != null ? null : _done),
      ),
      const Gap(Space.sm),
    ],
  );
}
