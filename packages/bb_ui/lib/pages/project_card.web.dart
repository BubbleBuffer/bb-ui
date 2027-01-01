// A demo of a card runs by itself in the browser, so what it reads from the card
// is written into the page as words.
import 'package:flutter/widgets.dart';

import 'project_card.dart';

String webEncodeCardHeadingLevel(CardHeadingLevel scope) => '${scope.level}';

Widget webDecodeCardHeadingLevel(String words, Widget child) =>
    CardHeadingLevel(level: int.parse(words), child: child);
