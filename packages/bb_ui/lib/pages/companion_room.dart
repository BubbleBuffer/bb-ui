// Where a home page's companion may go. A file of its own, so that a companion
// built apart from its page, as on the web, brings none of the page with it.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// The Semantics identifier of the page's words a companion keeps clear of.
const pageWordsId = 'page-words';

/// How far [place] is free to the left, up to the [words] beside it.
double roomBesideWords(Rect place, Iterable<Rect> words) {
  var end = 0.0;
  for (final rect in words) {
    if (rect.bottom > place.top) end = math.max(end, rect.right);
  }
  return place.left - end - Space.lg;
}
