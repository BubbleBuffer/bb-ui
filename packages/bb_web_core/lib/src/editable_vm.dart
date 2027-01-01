// The written page has no field to ask.
import 'text.dart';

bool fieldFocused(Object element) => false;

bool claimField(Object element) => false;

({String text, TextSelection selection}) readField(Object element) =>
    (text: '', selection: const TextSelection.collapsed(offset: 0));

void writeField(Object element, String? text, TextSelection? selection) {}

String compositionData(Object? event) => '';
