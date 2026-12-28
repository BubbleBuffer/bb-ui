/// A code editor on the viewer of `code.dart`: typing with input methods, undo,
/// indents, brackets, comments, replacing, marks and an app's suggestions.
library;

export 'code.dart';
export 'code/code_editor.dart' show CodeEditor, codeSigns;
export 'code/code_editor_controller.dart' show CodeChange, CodeEditorController;
export 'code/code_suggest.dart' show CodeQuery, CodeSuggest, CodeSuggestion;
