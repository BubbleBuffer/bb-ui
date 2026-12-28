// The rows of cards of any height, for CardRows and for the grid of a Surface.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../tokens.dart';
import 'width_rows.dart';

/// How a child of a [CardPlan] takes its place.
enum CardPlace {
  /// Shares its row with others.
  card,

  /// Has a row to itself.
  wide,

  /// A small number: next to numbers only, it needs less room than a card.
  number,
}

/// Rows of cards with no hole: a card shares its row where another one of
/// [least] fits beside it, and a wide one has a row to itself.
@immutable
class CardPlan extends RowPlan {
  const CardPlan(this.places, {required this.least, required this.gap});
  final List<CardPlace> places;
  final double least, gap;

  static const _pair = 2, _most = 3, _mostNumbers = 4;

  int _fitting(double room, double least, int most) =>
      ((room + gap) / (least + gap)).floor().clamp(1, most);

  @override
  List<List<int>> rows(double room) {
    final rows = <List<int>>[];
    var run = <int>[];
    // What stands between two wide ones.
    void fill() {
      final sizes = run.every((i) => places[i] == CardPlace.number)
          ? _even(run.length, _fitting(room, Widths.stat, _mostNumbers))
          : _pairs(run.length, _fitting(room, least, _most));
      var at = 0;
      for (final size in sizes) {
        rows.add(run.sublist(at, at += size));
      }
      run = [];
    }

    for (final (i, place) in places.indexed) {
      if (place != CardPlace.wide) {
        run.add(i);
        continue;
      }
      fill();
      rows.add([i]);
    }
    fill();
    return rows;
  }

  // Rows of two; an odd card makes the last a row of three, or stands alone
  // where three don't fit.
  static Iterable<int> _pairs(int count, int columns) sync* {
    for (var left = count; left > 0;) {
      final take = left <= columns ? left : math.min(columns, _pair);
      yield take;
      left -= take;
    }
  }

  // As few rows as it takes, their sizes at most one apart, the longer first.
  static Iterable<int> _even(int count, int columns) sync* {
    var left = count;
    for (var rows = (count / columns).ceil(); rows > 0; rows--) {
      final take = (left / rows).ceil();
      yield take;
      left -= take;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is CardPlan &&
      listEquals(other.places, places) &&
      other.least == least &&
      other.gap == gap;

  @override
  int get hashCode => Object.hash(Object.hashAll(places), least, gap);
}
