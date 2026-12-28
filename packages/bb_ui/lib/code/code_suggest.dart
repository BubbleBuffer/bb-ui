// What an app suggests while someone types, and the list it stands in.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../icons/icons.dart';
import '../menus/menu.dart';
import '../tokens.dart';
import 'code_mark.dart';

/// One way to go on with the code.
class CodeSuggestion {
  const CodeSuggestion(
    this.label, {
    this.insert,
    this.caret,
    this.detail,
    this.icon,
  });

  /// What the list shows.
  final String label;

  /// What takes the place of the word before the caret; by default the label.
  /// Its lines after the first get the indent of the caret's line.
  final String? insert;

  /// Where in [insert] the caret goes; by default behind it.
  final int? caret;

  /// A few quiet words under the label: a type, a file.
  final String? detail;
  final Ico? icon;
}

/// What is known where suggestions are wanted.
class CodeQuery {
  const CodeQuery({
    required this.word,
    required this.before,
    required this.place,
    required this.asked,
  });

  /// The word that ends at the caret; empty after a dot or a space.
  final String word;

  /// The caret's line up to the caret.
  final String before;
  final CodePosition place;

  /// Whether someone asked for the list. If not, it is there for typing, and is
  /// better short or empty.
  final bool asked;
}

/// Gives the suggestions for a place, the best one first.
typedef CodeSuggest = FutureOr<List<CodeSuggestion>> Function(CodeQuery query);

/// The list by the caret. The keys that move in it are the editor's.
class CodeSuggestions extends StatefulWidget {
  const CodeSuggestions({
    super.key,
    required this.all,
    required this.chosen,
    required this.onChoose,
    required this.onTake,
  });
  final List<CodeSuggestion> all;
  final int chosen;
  final ValueChanged<int> onChoose, onTake;

  /// The size it takes at most.
  static const double width = 320, height = 220;

  @override
  State<CodeSuggestions> createState() => _CodeSuggestionsState();
}

class _CodeSuggestionsState extends State<CodeSuggestions> {
  final _chosen = GlobalKey();

  @override
  void didUpdateWidget(CodeSuggestions old) {
    super.didUpdateWidget(old);
    if (old.chosen == widget.chosen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _chosen.currentContext;
      if (row == null) return;
      for (final policy in [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        unawaited(Scrollable.ensureVisible(row, alignmentPolicy: policy));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.all, chosen = widget.chosen;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      liveRegion: true,
      label: '${all[chosen].label}, ${chosen + 1} of ${all.length}',
      // The keyboard stays with the code.
      child: ExcludeFocus(
        child: MenuSurface(
          padding: const EdgeInsets.all(Space.xs),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, suggestion) in all.indexed)
                  KeyedSubtree(
                    key: i == chosen ? _chosen : null,
                    child: MenuItem(
                      label: suggestion.label,
                      detail: suggestion.detail,
                      icon: suggestion.icon,
                      selected: i == chosen,
                      onHover: () => widget.onChoose(i),
                      intent: Run(() => widget.onTake(i)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Where the list goes: below the caret's row, or above it where there is more
/// room.
Rect suggestionsAt(Offset word, double row, Size room) {
  final width = math.min(CodeSuggestions.width, room.width - 2 * Space.sm);
  final below = room.height - word.dy - row - Space.sm;
  final above = word.dy - Space.sm;
  final up = below < CodeSuggestions.height && above > below;
  final height = math.max(
    0,
    math.min(CodeSuggestions.height, up ? above : below),
  );
  return Rect.fromLTWH(
    (word.dx - Space.md).clamp(Space.sm, room.width - Space.sm - width),
    up ? word.dy - height - Space.xs : word.dy + row + Space.xs,
    width,
    height.toDouble(),
  );
}
