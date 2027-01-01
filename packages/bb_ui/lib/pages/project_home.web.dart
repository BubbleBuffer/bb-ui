// The home page on the web. Its companion is built apart from the page, so it
// asks the page itself where the words are.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import 'companion_room.dart';

/// How far [place] is free to the left, up to the page's words beside it.
double companionRoom(Rect place) =>
    roomBesideWords(place, rectsNamed(pageWordsId));
