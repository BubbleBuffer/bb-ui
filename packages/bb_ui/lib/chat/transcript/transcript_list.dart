// The transcript list: a lazy, scrolling column of items that
//
//  * follows the tail: while the view is at the bottom it stays there as
//    content arrives (new items, streaming text, an expanding row); scrolling
//    up lets go, and a "Jump to latest" button brings it back;
//  * restores an anchor: an item id and how far into it the view was, so a
//    chat reopens where it was left;
//  * otherwise keeps the reader's row where it is, also while older rows load
//    above it. An [AnchoredList] does the scrolling.
//
// The content column is centred at [TranscriptList.contentWidth] (the
// mockup's `--content-width`) with a 16 px minimum gutter.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:flutter/widgets.dart';

import '../../chat_model.dart';
import '../shared/row_parts.dart';
import '../theme/kit_tokens.dart';
import '../theme/theme.dart';
import 'edits_card.dart';
import 'markdown.dart' show LeanMarkdownRenderer;
import 'plan_checklist.dart';
import 'transcript_item.dart';
import 'turn_end.dart';

/// How near the bottom (px) still counts as following the tail.
const _followThreshold = 24.0;

/// How many frames a restore waits for its row to arrive.
const _maxRestoreTries = 16;

/// How far the scroll may be off the end before it is corrected.
const _scrollEpsilon = .5;

/// The jump-to-latest pill's clearance above the bottom edge by touch and
/// with a pointer.
const _pillTouchClearance = 38.0, _pillPointerClearance = 30.0;

/// The key of [TranscriptList.trailing]; no item's id starts like it.
const _trailingId = '\u0000trailing';

/// Turn order ranks in the grouped layout.
const _activityRank = 2, _noticeRank = 3;

/// Where a transcript view was: the first visible item and how many px of it
/// were scrolled above the top edge.
@immutable
class TranscriptAnchor {
  const TranscriptAnchor(this.itemId, [this.offset = 0]);

  final String itemId;
  final double offset;

  @override
  bool operator ==(Object other) =>
      other is TranscriptAnchor &&
      other.itemId == itemId &&
      other.offset == offset;

  @override
  int get hashCode => Object.hash(itemId, offset);

  @override
  String toString() => 'TranscriptAnchor($itemId, $offset)';
}

/// How the items of one turn (the run between two user messages) are ordered.
enum TurnLayout {
  /// As they happened: prose, edits and activity interleaved.
  chronological,

  /// The assistant's text first, then its file edits, then the activity
  /// groups, then notices; the order within each kind is kept.
  grouped,
}

/// Something other than a transcript item shown in the list, right after the
/// item [afterItemId] (the end of the transcript when that is null or no longer
/// there): a resolved question's answers, for one.
@immutable
class TranscriptInsert {
  const TranscriptInsert({
    required this.id,
    required this.child,
    this.afterItemId,
  });

  /// A stable id, unique among the items and inserts.
  final String id;

  final String? afterItemId;

  final Widget child;
}

/// Reads and drives a [TranscriptList].
class TranscriptController extends ChangeNotifier {
  _TranscriptListState? _state;

  /// Whether the list is following the tail.
  bool get following => _state?._following ?? true;

  /// Where the list is now, to save when the chat is left; null until it has
  /// content on screen.
  TranscriptAnchor? get anchor => _state?._computeAnchor();

  /// Scrolls to the newest content and follows it again.
  void jumpToLatest({bool animate = true}) =>
      _state?._jumpToLatest(animate: animate);

  /// Scrolls so [anchor]'s item is where it was.
  void restore(TranscriptAnchor anchor) => _state?._restore(anchor);

  void _changed() => notifyListeners();
}

/// An entry a host draws itself in a [TranscriptList] (see
/// [TranscriptList.entries]): a stable [id] and the widget.
@immutable
class TimelineEntry {
  const TimelineEntry({required this.id, required this.builder});

  /// Unique among the entries, stable while the entry lives (it keys the row
  /// and anchors the scroll position).
  final String id;

  final WidgetBuilder builder;
}

class TranscriptList extends StatefulWidget {
  const TranscriptList({
    super.key,
    this.items = const [],
    this.entries,
    this.actions = const TranscriptActions(),
    this.controller,
    this.initialAnchor,
    this.plan = const [],
    this.inserts = const [],
    this.leading,
    this.trailing,
    this.contentWidth = Widths.content,
    this.followThreshold = _followThreshold,
    this.layout = TurnLayout.chronological,
    this.running = false,
    this.rowGap = KitSizes.transcriptRowGap,
    this.gapBefore,
    this.gutter = Space.lg,
    this.padding,
    this.scroll,
    this.viewportKey,
  });

  /// The transcript, in order (`ChatSnapshot.items`).
  final List<TranscriptItem> items;

  /// Rows the host draws itself, in order, instead of [items] (Scratch's
  /// reference cards and turns, a block of summary cards above a boundary).
  /// The host's own pieces ride on the list's follow, anchor and gaps; when
  /// set, [items], [actions] and [layout] are not used.
  final List<TimelineEntry>? entries;

  final TranscriptActions actions;

  final TranscriptController? controller;

  /// Where to open instead of the tail.
  final TranscriptAnchor? initialAnchor;

  /// The plan checklist (`ChatSnapshot.plan`), shown before the first item
  /// when it has items.
  final List<PlanItem> plan;

  /// Extra entries between the items (see [TranscriptInsert]).
  final List<TranscriptInsert> inserts;

  /// Shown before the first item, after the plan (a notice).
  final Widget? leading;

  /// Shown after the last item (the interrupted notice, a typing mark).
  final Widget? trailing;

  /// The width of the content column.
  final double contentWidth;

  /// How near the bottom (px) still counts as at the bottom.
  final double followThreshold;

  /// How the items of a turn are ordered.
  final TurnLayout layout;

  /// Whether the agent is running: the last turn then has no closing line yet.
  final bool running;

  /// The space above every row after the first, and above [trailing].
  final double rowGap;

  /// A different gap above the row [id] (after the row [previousId], null for
  /// the first); null keeps [rowGap].
  final double? Function(String? previousId, String id)? gapBefore;

  /// The space left and right of the column, inside [contentWidth].
  final double gutter;

  /// The list's padding; the default is 20 / 28 above and 40 below.
  final EdgeInsets? padding;

  /// The scroll controller, when the host reads or drives the position
  /// itself; the list makes its own otherwise and never disposes the host's.
  final ScrollController? scroll;

  /// The key of the scrolling viewport, for a host that measures rows.
  final GlobalKey? viewportKey;

  @override
  State<TranscriptList> createState() => _TranscriptListState();
}

class _TranscriptListState extends State<TranscriptList> {
  late AnchoredListController _list = AnchoredListController(
    scroll: widget.scroll,
  );
  ScrollController get _scroll => _list.scroll;
  final GlobalKey _ownListKey = GlobalKey();
  bool _following = true;
  bool _programmatic = false;
  bool _stickScheduled = false;
  bool _built = false;
  TranscriptAnchor? _pending;
  int _restoreTries = 0;
  Map<String, int> _indexById = const {};

  // The rows that were there when the view left the tail (or when it opened
  // away from it). The pill counts the rows after the last of them, so rows
  // loaded above don't count as new.
  Set<String> _seen = const {};

  /// The rows as last laid out.
  _Laid? _laid;

  /// Each kit row as last built, and what from.
  final _made = <String, (List<Object?>, Widget)>{};

  /// [make]s the widget of [row], or gives the one it gave for the same, so a
  /// row that did not change is not built again while another one grows.
  Widget _kept(_Row row, double gap, Widget Function() make) {
    final a = widget.actions;
    // A host's builders can read what is not in the item.
    final from =
        a.itemBuilder == null &&
            a.activityFooter == null &&
            a.summaryOf == null &&
            a.markdown is LeanMarkdownRenderer
        ? row.from
        : null;
    if (from == null) return make();
    final of = [a, widget.contentWidth, widget.gutter, gap, ...from];
    if (_made[row.id] case (final was, final made) when listEquals(was, of)) {
      return made;
    }
    final made = make();
    _made[row.id] = (of, made);
    return made;
  }

  int get _newCount {
    final ids = _indexById.keys.toList();
    final last = ids.lastIndexWhere(_seen.contains);
    return last < 0 ? 0 : ids.length - 1 - last;
  }

  // The user messages and their list index, and the one scrolled off above
  // the view (the sticky prompt).
  List<(int, UserMessage)> _prompts = const [];
  UserMessage? _sticky;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    final anchor = widget.initialAnchor;
    if (anchor != null) {
      _following = false;
      _restore(anchor);
    } else {
      _scheduleStick();
    }
  }

  @override
  void didUpdateWidget(TranscriptList old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      if (old.controller?._state == this) old.controller!._state = null;
      widget.controller?._state = this;
    }
    if (old.scroll != widget.scroll) {
      _list.dispose();
      _list = AnchoredListController(scroll: widget.scroll);
    }
    if (!_grew(old)) _laid = null;
    if (_following) _scheduleStick();
    _nextFrame(_updateSticky);
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller!._state = null;
    _list.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ following

  void _setFollowing(bool value) {
    if (_following == value) return;
    // Scroll notifications can arrive while a frame is being laid out (the
    // content grew); a rebuild may not be scheduled then.
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _nextFrame(() {
        if (mounted) _setFollowing(value);
      });
      return;
    }
    setState(() {
      _following = value;
      if (!value) _seen = _indexById.keys.toSet();
    });
    widget.controller?._changed();
  }

  /// The pill's distance from the bottom edge, and the length of the fade
  /// above it.
  static const _pillBottom = Space.md;
  static const _pillFade = 28.0;

  bool get _atBottom {
    if (!_scroll.hasClients) return true;
    final p = _scroll.position;
    return p.maxScrollExtent - p.pixels <= widget.followThreshold;
  }

  void _nextFrame(VoidCallback callback) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => callback())
      ..scheduleFrame();
  }

  void _scheduleStick() {
    if (_stickScheduled) return;
    _stickScheduled = true;
    _nextFrame(() {
      _stickScheduled = false;
      if (!mounted || !_following || _programmatic || _pending != null) return;
      if (!_scroll.hasClients) return;
      final p = _scroll.position;
      // The list keeps its distance from the end; close what is left of it.
      if ((p.pixels - p.maxScrollExtent).abs() > _scrollEpsilon) {
        _scroll.jumpTo(p.maxScrollExtent);
      }
    });
  }

  /// The user message that opens the visible part of the chat when it has
  /// scrolled off the top (or is cut by it); null when it is in view.
  UserMessage? _stickyPrompt() {
    if (_prompts.isEmpty) return null;
    final first = _firstVisible;
    if (first == null) return null;
    UserMessage? found;
    var foundAt = -1;
    for (final (index, message) in _prompts) {
      if (index <= first.index) {
        found = message;
        foundAt = index;
      }
    }
    if (found == null) return null;
    if (foundAt == first.index && first.top >= -1) return null;
    return found;
  }

  void _updateSticky() {
    if (!mounted) return;
    // A scroll can notify while a frame is laid out; look at it afterwards.
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _nextFrame(_updateSticky);
      return;
    }
    final next = _stickyPrompt();
    if (next?.id != _sticky?.id) setState(() => _sticky = next);
  }

  bool _onNotification(Notification n) {
    if (n is ScrollMetricsNotification) {
      if (n.depth == 0) _updateSticky();
      if (n.depth == 0 && _following) _scheduleStick();
    } else if (n is ScrollUpdateNotification) {
      if (n.depth == 0) _updateSticky();
      if (n.depth == 0 && !_programmatic && _pending == null) {
        _setFollowing(_atBottom);
      }
    } else if (n is ScrollEndNotification) {
      if (n.depth == 0 && !_programmatic && _pending == null) {
        _setFollowing(_atBottom);
      }
    }
    return false;
  }

  Future<void> _jumpToLatest({bool animate = true}) async {
    if (!_scroll.hasClients) return;
    _pending = null;
    _setFollowing(true);
    if (!animate || Motion.of(context).reduced) {
      _list.jumpToEnd();
      return;
    }
    _programmatic = true;
    try {
      await _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: Motion.standard,
        curve: Motion.ease,
      );
    } finally {
      _programmatic = false;
    }
    if (mounted) _scheduleStick();
  }

  // --------------------------------------------------------------- anchor

  /// The first row with more than a hairline of it in view.
  AnchoredRow? get _firstVisible =>
      _list.visible.where((r) => r.top + r.height > 1).firstOrNull;

  TranscriptAnchor? _computeAnchor() {
    for (final r in _list.visible) {
      if (!_indexById.containsKey(r.key)) continue; // leading / trailing
      if (r.top + r.height > 1) return TranscriptAnchor(r.key!, -r.top);
    }
    return null;
  }

  void _restore(TranscriptAnchor anchor) {
    _pending = anchor;
    _restoreTries = 0;
    if (_built) {
      _setFollowing(false);
    } else {
      _following = false;
    }
    _nextFrame(_restoreStep);
  }

  void _restoreStep() {
    final anchor = _pending;
    if (anchor == null || !mounted) return;
    final index = _indexById[anchor.itemId];
    if (index == null || !_scroll.hasClients) {
      // The rows may still be loading; once there are some, the item is gone.
      if (_indexById.isEmpty && ++_restoreTries < _maxRestoreTries) {
        _nextFrame(_restoreStep);
      } else {
        _pending = null;
      }
      return;
    }
    _list.jumpToIndex(index, offset: anchor.offset);
    _nextFrame(() {
      if (!mounted || _pending != anchor) return;
      _pending = null;
      _setFollowing(_atBottom);
    });
  }

  // ---------------------------------------------------------------- build

  static List<TranscriptItem> _ordered(
    List<TranscriptItem> items,
    TurnLayout layout,
  ) {
    if (layout == TurnLayout.chronological) return items;
    int rank(TranscriptItem i) => switch (i) {
      AssistantMessage() => 0,
      FileEdit() => 1,
      ActivityGroup() => _activityRank,
      NoticeLine() => _noticeRank,
      _ => -1,
    };
    final out = <TranscriptItem>[];
    var run = <TranscriptItem>[];
    void flush() {
      // List.sort is not stable, so the position breaks ties.
      final idx = List<int>.generate(run.length, (i) => i)
        ..sort((a, b) {
          final c = rank(run[a]).compareTo(rank(run[b]));
          return c != 0 ? c : a.compareTo(b);
        });
      out.addAll([for (final i in idx) run[i]]);
      run = [];
    }

    for (final i in items) {
      if (rank(i) < 0) {
        flush();
        out.add(i);
      } else {
        run.add(i);
      }
    }
    flush();
    return out;
  }

  /// The rows of [ordered], with a closing line after each finished turn that
  /// did something.
  List<_Row> _rows(List<TranscriptItem> ordered) {
    final out = <_Row>[];
    final turns = turnsOf(ordered);
    final lastEditId = ordered.whereType<FileEdit>().lastOrNull?.id;
    for (var n = 0; n < turns.length; n++) {
      final turn = [for (final i in turns[n]) ordered[i]];
      for (var k = 0; k < turn.length; k++) {
        final i = turn[k];
        final newest = i.id == lastEditId;
        // Consecutive edits are one card, unless the host draws items itself.
        if (i is FileEdit && widget.actions.itemBuilder == null) {
          final run = [i];
          while (k + 1 < turn.length && turn[k + 1] is FileEdit) {
            run.add(turn[++k] as FileEdit);
          }
          if (run.length > 1) {
            final open = run.last.id == lastEditId;
            out.add(
              _Row(
                run.first.id,
                null,
                (context) =>
                    EditsCard(run, actions: widget.actions, openLast: open),
                from: [...run, open],
              ),
            );
            continue;
          }
        }
        out.add(_itemRow(i, newest));
      }
      final last = n == turns.length - 1;
      // A turn that starts with a message and holds work, and is over.
      if ((last && widget.running) || turn.first is! UserMessage) continue;
      final summary = TurnSummary.of(turn);
      if (summary.isEmpty) continue;
      out.add(
        _Row(
          'turn-end-${turn.last.id}',
          null,
          (context) =>
              TurnEnd(summary, onReview: widget.actions.onReviewChanges),
          from: turn,
        ),
      );
    }
    return out;
  }

  double _gapBefore(_Row? prev, _Row cur) {
    if (prev == null) return 0;
    return widget.gapBefore?.call(prev.id, cur.id) ?? widget.rowGap;
  }

  /// What the rows are, from the items, the inserts and the plan.
  _Laid _layOut() {
    final items = widget.entries != null
        ? [
            for (final e in widget.entries!)
              _Row(e.id, null, (context) => e.builder(context)),
          ]
        : _rows(_ordered(widget.items, widget.layout));
    final Widget? leading = widget.plan.isEmpty
        ? widget.leading
        : widget.leading == null
        ? PlanChecklist(widget.plan)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PlanChecklist(widget.plan),
              const Gap(Space.md),
              widget.leading!,
            ],
          );
    final hasLeading = leading != null;
    final hasTrailing = widget.trailing != null;
    // The entries: items, each followed by its inserts.
    final known = {for (final i in items) i.id};
    final after = <String?, List<TranscriptInsert>>{};
    for (final ins in widget.inserts) {
      final key = known.contains(ins.afterItemId) ? ins.afterItemId : null;
      (after[key] ??= []).add(ins);
    }
    final entries = <({_Row? item, TranscriptInsert? insert})>[
      for (final item in items) ...[
        (item: item, insert: null),
        for (final ins in after[item.id] ?? const <TranscriptInsert>[])
          (item: null, insert: ins),
      ],
      for (final ins in after[null] ?? const <TranscriptInsert>[])
        (item: null, insert: ins),
    ];
    _built = true;
    _prompts = [
      for (var i = 0; i < entries.length; i++)
        if (entries[i].item?.item case final UserMessage m)
          (i + (hasLeading ? 1 : 0), m),
    ];
    _indexById = {
      for (var i = 0; i < entries.length; i++)
        (entries[i].item?.id ?? entries[i].insert!.id):
            i + (hasLeading ? 1 : 0),
    };
    final rowIds = [
      if (hasLeading) null,
      for (final e in entries) e.item?.id ?? e.insert!.id,
      if (hasTrailing) _trailingId,
    ];
    return (entries: entries, leading: leading, rowIds: rowIds);
  }

  /// Whether [widget] differs from [old] in the words of one message at most,
  /// as with each piece of a streaming answer. Its row is then replaced alone,
  /// so a piece costs the same however long the chat is. A list changed in
  /// place cannot be told apart, and is laid out again.
  bool _grew(TranscriptList old) {
    final laid = _laid;
    final was = old.items, now = widget.items;
    if (laid == null ||
        old.entries != null ||
        widget.entries != null ||
        identical(was, now) ||
        was.length != now.length ||
        old.layout != widget.layout ||
        !identical(old.actions, widget.actions) ||
        old.running != widget.running ||
        !listEquals(old.plan, widget.plan) ||
        !identical(old.leading, widget.leading) ||
        (old.trailing == null) != (widget.trailing == null) ||
        !(identical(old.inserts, widget.inserts) ||
            old.inserts.isEmpty && widget.inserts.isEmpty)) {
      return false;
    }
    int? changed;
    for (var i = 0; i < now.length; i++) {
      if (identical(was[i], now[i])) continue;
      if (changed != null) return false;
      changed = i;
    }
    if (changed == null) return true;
    final before = was[changed], after = now[changed];
    if (before is! AssistantMessage ||
        after is! AssistantMessage ||
        before.id != after.id) {
      return false;
    }
    final index = _indexById[after.id];
    if (index == null) return false;
    laid.entries[index - (laid.leading == null ? 0 : 1)] = (
      item: _itemRow(after, false),
      insert: null,
    );
    return true;
  }

  _Row _itemRow(TranscriptItem i, bool newest) => _Row(
    i.id,
    i,
    (context) =>
        TranscriptItemView(i, actions: widget.actions, openEdit: newest),
    from: [i, newest],
  );

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final (:entries, :leading, :rowIds) = _laid ??= _layOut();
    final count = rowIds.length;
    final hasLeading = leading != null;
    final hasTrailing = widget.trailing != null;
    final opensAt = switch (_pending) {
      final p? => _indexById[p.itemId],
      null => null,
    };
    // Opened at an anchor: what is there first is not new.
    if (!_following && _seen.isEmpty) _seen = _indexById.keys.toSet();
    return AdaptiveLayout(
      builder: (context, sizeClass) {
        final compact = sizeClass.isCompact;
        Widget column(double gap, Widget child) => Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: widget.contentWidth + 2 * widget.gutter,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                widget.gutter,
                gap,
                widget.gutter,
                0,
              ),
              child: child,
            ),
          ),
        );
        final pillZone =
            _pillBottom +
            (isTouch(context) ? _pillTouchClearance : _pillPointerClearance);
        Widget list = NotificationListener<Notification>(
          onNotification: _onNotification,
          child: AnchoredList(
            key: widget.viewportKey ?? _ownListKey,
            controller: _list,
            following: _following,
            initialIndex: opensAt,
            initialY: -(_pending?.offset ?? 0),
            padding:
                widget.padding ??
                EdgeInsets.only(
                  top: compact ? Space.xl : Space.xxl,
                  bottom: Space.xxxl,
                ),
            itemCount: count,
            keyOf: (index) => rowIds[index],
            indexOf: (id) => id == _trailingId
                ? (hasTrailing ? count - 1 : null)
                : _indexById[id],
            itemBuilder: (context, index) {
              if (hasLeading && index == 0) {
                return column(0, leading);
              }
              if (hasTrailing && index == count - 1) {
                return column(widget.rowGap, widget.trailing!);
              }
              final i = index - (hasLeading ? 1 : 0);
              final entry = entries[i];
              final insert = entry.insert;
              if (insert != null) {
                return column(widget.rowGap, insert.child);
              }
              final item = entry.item!;
              final before = i > 0 ? entries[i - 1] : null;
              final prev = before?.item;
              final gap = before != null && prev == null
                  ? widget.rowGap
                  : _gapBefore(prev, item);
              return _kept(
                item,
                gap,
                () => column(gap, Builder(builder: item.build)),
              );
            },
          ),
        );
        list = _centred(list);
        return Stack(
          fit: StackFit.expand,
          children: [
            // While the "Jump to latest" pill shows, the lines under it fade
            // out above it, so it never sits on text meant to be read. The
            // layout does not change.
            if (_following)
              list
            else
              ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) {
                  final h = bounds.height;
                  final end = ((h - pillZone) / h).clamp(0.0, 1.0);
                  final start = (end - _pillFade / h).clamp(0.0, end);
                  return LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      t.ink,
                      t.ink,
                      t.ink.withValues(alpha: 0),
                      t.ink.withValues(alpha: 0),
                    ],
                    stops: [0, start, end, 1],
                  ).createShader(bounds);
                },
                child: list,
              ),
            if (_sticky != null)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: widget.contentWidth + 2 * widget.gutter,
                    ),
                    child: _StickyPrompt(
                      _sticky!,
                      onTap: () => _restore(TranscriptAnchor(_sticky!.id)),
                    ),
                  ),
                ),
              ),
            if (!_following)
              Positioned(
                left: 0,
                right: 0,
                bottom: _pillBottom,
                child: Center(
                  child: JumpToLatestButton(
                    onTap: () => _jumpToLatest(),
                    color: t.surface,
                    newCount: _newCount,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Made here, apart, so that the web can keep the list's column in the middle
/// beside a scrollbar that takes room.
Widget _centred(Widget list) => list;

/// The prompt scrolled off above the view, one line under the top edge; a
/// tap scrolls to it.
class _StickyPrompt extends StatelessWidget {
  const _StickyPrompt(this.message, {required this.onTap});

  final UserMessage message;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final line = message.text.trim().split('\n').first;
    return Pressable(
      intent: Run(onTap),
      control: _StickyPrompt,
      touchTarget: false,
      lift: 0,
      background: t.surface,
      border: Border(bottom: BorderSide(color: t.colors.borderSubtle)),
      padding: const EdgeInsets.symmetric(horizontal: Space.lg),
      semanticLabel: 'Prompt: $line',
      builder: (context, state) => ConstrainedBox(
        constraints: BoxConstraints(
          minHeight:
              (isTouch(context) ? ControlSize.xl : ControlSize.md).height,
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            line,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ts(t.typeScale.uiSmall, t.muted),
          ),
        ),
      ),
    );
  }
}

/// The "Jump to latest" pill that shows while the list is scrolled away from
/// the tail.
class JumpToLatestButton extends StatelessWidget {
  const JumpToLatestButton({
    super.key,
    required this.onTap,
    this.label = 'Jump to latest',
    this.color,
    this.newCount = 0,
  });

  final VoidCallback onTap;
  final String label;
  final Color? color;

  /// Items that arrived while the view was away from the tail; the pill adds
  /// "N new" when above zero.
  final int newCount;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final shown = newCount > 0 ? '$label · $newCount new' : label;
    return TouchArea(
      minHeight: isTouch(context) ? ControlSize.xl.height : 0,
      child: Pressable(
        intent: Run(onTap),
        control: JumpToLatestButton,
        touchTarget: false,
        lift: 0,
        borderRadius: Radii.pill,
        background: color ?? t.surface,
        border: Border.all(color: t.thread),
        shadow: t.colors.shadow,
        padding: EdgeInsets.symmetric(
          horizontal: Space.md,
          vertical: isTouch(context) ? Space.sm : Space.xs,
        ),
        semanticLabel: shown,
        builder: (context, state) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon20(glyphArrowDown, size: IconSize.xs, color: t.ink),
            const Gap(Space.xs),
            Text(
              shown,
              maxLines: 1,
              style: ts(t.typeScale.uiSmall, t.ink, weight: Weight.strong),
            ),
          ],
        ),
      ),
    );
  }
}

/// The rows, what stands before them, and each row's id.
typedef _Laid = ({
  List<({_Row? item, TranscriptInsert? insert})> entries,
  Widget? leading,
  List<String?> rowIds,
});

/// One row of the list: a kit item or a host entry.
class _Row {
  const _Row(this.id, this.item, this.build, {this.from});

  final String id;
  final TranscriptItem? item;
  final WidgetBuilder build;

  /// All a kit row is built from besides the list's actions and widths; null
  /// for a host's entry.
  final List<Object?>? from;
}
