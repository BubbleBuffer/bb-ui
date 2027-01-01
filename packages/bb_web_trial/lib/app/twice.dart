// The same card twice on one page, the second far below: each island attaches
// when it comes near and keeps to itself. For the checks, not a page of the
// site.
import 'package:bb_ui/pages.dart';
import 'package:flutter/widgets.dart';

import 'cards/bb-ui/card.dart';
import 'site.dart';

const title = 'Twice';

Widget page() => const SiteRoot(_page);

Widget _page(BuildContext context) => const PageTheme(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Builder(builder: card),
      SizedBox(height: 2000),
      Builder(builder: card),
    ],
  ),
);
