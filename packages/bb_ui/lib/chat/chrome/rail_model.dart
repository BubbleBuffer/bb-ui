// The rail's data and its hidden state.

import '../../chat_model.dart' show ChatSummary;

import 'package:flutter/widgets.dart';

import '../theme/theme.dart';

/// A labelled run of rows in the rail ("Today", "Earlier").
@immutable
class SessionGroup {
  const SessionGroup(this.label, this.chats);

  final String label;
  final List<ChatSummary> chats;
}

/// Whether the rail is shown. With room for it the rail is a column that
/// [hidden] folds away; in compact, and where the page needs the room itself,
/// it slides over the page when it is [open].
///
/// The two are kept apart, so a column that gave way comes back as the user
/// left it. [open] counts until there is room for the column again: a rail
/// opened over the page does not cover it once more at the next narrowing.
class RailController extends ChangeNotifier {
  RailController({this._hidden = false, this._open = false});

  bool _hidden;
  bool _open;
  bool _gaveWay = false;

  /// Medium and expanded: the column is folded away.
  bool get hidden => _hidden;
  set hidden(bool value) {
    if (value == _hidden) return;
    _hidden = value;
    notifyListeners();
  }

  /// Compact, or [gaveWay]: the rail is shown over the page.
  bool get open => _open;
  set open(bool value) {
    if (value == _open) return;
    _open = value;
    notifyListeners();
  }

  /// Whether the page needs the column's room above compact too. A
  /// `RailLayout` says so with [place].
  bool get gaveWay => _gaveWay;

  /// For the layout that shows the rail: where the rail is now. As a column
  /// ([over] is false) it is no longer [open].
  void place(SizeClass sizeClass, {required bool over}) {
    final gaveWay = over && !sizeClass.isCompact;
    final open = over && _open;
    if (gaveWay == _gaveWay && open == _open) return;
    _gaveWay = gaveWay;
    _open = open;
    notifyListeners();
  }

  bool _isOver(SizeClass sizeClass) => sizeClass.isCompact || _gaveWay;

  /// Whether the rail shows at [sizeClass].
  bool isVisible(SizeClass sizeClass) => _isOver(sizeClass) ? _open : !_hidden;

  void show(SizeClass sizeClass) {
    if (_isOver(sizeClass)) {
      open = true;
    } else {
      hidden = false;
    }
  }

  void hide(SizeClass sizeClass) {
    if (_isOver(sizeClass)) {
      open = false;
    } else {
      hidden = true;
    }
  }

  void toggle(SizeClass sizeClass) {
    if (isVisible(sizeClass)) {
      hide(sizeClass);
    } else {
      show(sizeClass);
    }
  }
}

/// What a `RailLayout` tells the widgets inside it: the controller, the size
/// class of the whole layout, whether the rail is shown and whether it goes
/// [over] the page instead of beside it. The rail's hide
/// button and the header's `RailShowButton` read it.
class RailScope extends InheritedWidget {
  const RailScope({
    super.key,
    required this.controller,
    required this.sizeClass,
    required this.visible,
    bool? over,
    required super.child,
  }) : over = over ?? sizeClass == SizeClass.compact;

  final RailController controller;
  final SizeClass sizeClass;
  final bool visible;
  final bool over;

  /// The scope above [context], or null.
  static RailScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RailScope>();

  @override
  bool updateShouldNotify(RailScope old) =>
      old.controller != controller ||
      old.sizeClass != sizeClass ||
      old.visible != visible ||
      old.over != over;
}
