import 'package:bb_lints/migrate.dart';
import 'package:test/test.dart';

void main() {
  test('old libraries point at the 0.26 ones, without repeated lines', () {
    const before = '''
import 'package:agent_kit/agent_kit.dart' as kit show MarkdownRenderer;
import 'package:agent_kit_core/agent_kit_core.dart'
    show ChatStatus, Question;
import 'package:agent_kit_core/fake.dart';
import 'package:bb_ui/buttons.dart';
import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/sheet.dart';
import 'package:bb_ui/search.dart' as bb;
export 'package:bb_ui/menu.dart' show MenuItem;

void f() {}
''';
    const after = '''
import 'package:bb_ui/chat.dart' as kit show MarkdownRenderer;
import 'package:bb_ui/chat_model.dart'
    show ChatStatus, Question;
import 'package:bb_ui/chat_fake.dart';
import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/search.dart' as bb;
export 'package:bb_ui/bb_ui.dart' show MenuItem;

void f() {}
''';
    expect(migrateImports(before), after);
    expect(migrateImports(after), after);
  });
}
