import 'package:test/test.dart';

import '../tool/missing.dart';

void main() {
  test('a failed compile names what is missing, once, and nothing else', () {
    expect(
      missing('''
../../work/probe-project_x/app/cards/x/card.dart:9:3: Error: Type 'KeyEvent' not found.
../../work/probe-project_x/app/cards/x/card.dart:12:3: Error: 'KeyEvent' isn't a type.
../../work/probe-project_x/app/cards/x/card.dart:20:9: Error: The method 'save' isn't defined for the type 'Canvas'.
../../work/probe-project_x/app/cards/x/card.dart:21:9: Error: The method 'createTicker' isn't defined for the type '_XState'.
../../work/probe-project_x/bb_ui/motion/on.dart:4:2: Error: No named parameter with the name 'onPanUpdate'.
      canvas.save();
             ^^^^
'''),
      [
        'Unsupported: KeyEvent (app/cards/x/card.dart)',
        'Unsupported: Canvas.save (app/cards/x/card.dart)',
        'Unsupported: createTicker (app/cards/x/card.dart)',
        "Unsupported: named parameter 'onPanUpdate' (bb_ui/motion/on.dart)",
      ],
    );
    expect(
      missing(
        'Unhandled exception:\nUnsupported operation: Pressable.choose (Menu)\n#0 main',
      ),
      ['Unsupported: Pressable.choose (Menu)'],
    );
    expect(missing("a.dart:1:1: Error: Expected ';' after this."), isEmpty);
  });
}
