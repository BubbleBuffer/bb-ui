// A screen in a window of its own size, scaled, with its comments on it.

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/surface.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../board/board.dart';
import '../board/board_controller.dart';
import '../board/comments.dart';
import '../mockup_tokens.dart';
import 'app_parts.dart';
import 'comment_editor.dart';
import 'screen_view.dart';

/// The widget key of the back button the kit's ScreenScaffold draws.
const _scaffoldBack = 'screen-back';

class ScreenFrame extends StatefulWidget {
  const ScreenFrame({
    super.key,
    required this.controller,
    required this.version,
    required this.screenId,
    required this.scale,
    this.live = false,
  });

  final BoardController controller;
  final Version version;
  final String screenId;

  /// Against real size.
  final double scale;

  /// Whether its controls work. Otherwise a tap opens the screen.
  final bool live;

  @override
  State<ScreenFrame> createState() => _ScreenFrameState();
}

class _ScreenFrameState extends State<ScreenFrame> {
  final _content = GlobalKey();
  final _navigator = GlobalKey<NavigatorState>();
  List<(Comment, Offset)> _marks = const [];
  bool _placing = false;

  BoardController get _controller => widget.controller;
  Screen? get _screen => widget.version.screens[widget.screenId];

  // Marks sit on parts wherever the layout has put them, so they are placed
  // once a frame is laid out.
  void _placeMarks() {
    if (_placing) return;
    _placing = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _placing = false;
      if (!mounted) return;
      final box = context.findRenderObject()! as RenderBox;
      final area = Offset.zero & box.size;
      final marks = <(Comment, Offset)>[];
      final taken = <String, int>{};
      for (final comment in _controller.commentsOn(
        widget.version.id,
        widget.screenId,
      )) {
        final rect = _rectOf(comment.part, box);
        // A part that is gone: its comment stands in the frame's corner.
        final corner = rect?.topRight ?? area.topRight;
        if (!area.inflate(Space.hair).contains(corner)) continue;
        // Several on one part stand side by side.
        final place = taken.update(
          comment.part,
          (n) => n + 1,
          ifAbsent: () => 0,
        );
        final step = ControlSize.xs.height + Space.hair;
        marks.add((
          comment,
          Offset(
            (corner.dx - step * (place + 1)).clamp(0, area.width - step),
            corner.dy.clamp(0, area.height - step),
          ),
        ));
      }
      if (!_same(marks, _marks)) setState(() => _marks = marks);
    });
  }

  bool _same(List<(Comment, Offset)> a, List<(Comment, Offset)> b) {
    if (a.length != b.length) return false;
    for (final (i, mark) in a.indexed) {
      if (mark != b[i]) return false;
    }
    return true;
  }

  /// Every part a comment can be about, outer ones first.
  Iterable<(String, RenderBox)> _parts() {
    final ids = _screen?.ids ?? const <String>{};
    final found = <(String, RenderBox)>[];
    void visit(Element element) {
      final widget = element.widget;
      final part = switch (widget) {
        PartMark(:final path) => path,
        Widget(key: ValueKey<String>(:final value)) =>
          value == _scaffoldBack
              ? backId
              : ids.contains(value)
              ? value
              : null,
        _ => null,
      };
      if (part != null) {
        final box = element.findRenderObject();
        if (box is RenderBox && box.hasSize) found.add((part, box));
      }
      element.visitChildren(visit);
    }

    _content.currentContext?.visitChildElements(visit);
    return found;
  }

  Rect? _rectOf(String part, RenderBox within) {
    for (final (name, box) in _parts()) {
      if (name == part) {
        return MatrixUtils.transformRect(
          box.getTransformTo(within),
          Offset.zero & box.size,
        );
      }
    }
    return null;
  }

  Future<void> _comment(TapUpDetails tap) async {
    if (!_controller.canComment) return;
    var part = '/';
    for (final (name, box) in _parts()) {
      final at = box.globalToLocal(tap.globalPosition);
      if ((Offset.zero & box.size).contains(at)) part = name;
    }
    final text = await showCommentEditor(
      context,
      tap.globalPosition & Size.zero,
    );
    if (text == null) return;
    _controller.addComment(
      version: widget.version.id,
      screen: widget.screenId,
      part: part,
      text: text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = _controller.device.size;
    final commenting = _controller.commenting && _screen != null;
    _placeMarks();
    final screen = FittedBox(
      child: SizedBox.fromSize(
        size: size,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(size: size),
          child: AppTheme.profile(
            profile: AppParts.profileOf(context),
            dark: _controller.dark,
            density: _controller.device == Device.phone
                ? Density.touch
                : Density.pointer,
            child: SizeClassScope(
              sizeClass: SizeClass.forWidth(size.width),
              child: KeyedSubtree(
                key: _content,
                child: ExcludeFocus(excluding: !widget.live, child: _window()),
              ),
            ),
          ),
        ),
      ),
    );
    final Widget framed;
    if (commenting) {
      framed = MouseRegion(
        cursor: SystemMouseCursors.precise,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: _comment,
          child: screen,
        ),
      );
    } else if (widget.live) {
      framed = screen;
    } else {
      framed = Semantics(
        button: true,
        label: 'Open ${widget.version.name}, ${widget.screenId}',
        excludeSemantics: true,
        child: Hover(
          lift: 0,
          borderRadius: context.shape.field,
          onTap: () => _controller.open(widget.version.id, widget.screenId),
          child: screen,
        ),
      );
    }
    return SizedBox.fromSize(
      size: size * widget.scale,
      child: NotificationListener<Notification>(
        onNotification: (notification) {
          if (notification is ScrollNotification ||
              notification is LayoutChangedNotification) {
            _placeMarks();
          }
          return false;
        },
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            BlockClip(borderRadius: context.shape.field, child: framed),
            IgnorePointer(
              child: DecoratedBox(
                decoration: BlockDecoration(
                  border: Border.all(color: context.colors.border),
                  borderRadius: context.shape.field,
                ),
              ),
            ),
            if (!_controller.shot)
              for (final (comment, at) in _marks)
                Positioned(
                  left: at.dx,
                  top: at.dy,
                  child: CommentMark(_controller, comment),
                ),
          ],
        ),
      ),
    );
  }

  // Menus and dialogs of the screen stay in its window, and its back button
  // goes back in the board.
  Widget _window() => HeroControllerScope.none(
    child: Navigator(
      key: _navigator,
      onGenerateRoute: (settings) => PageRouteBuilder<void>(
        settings: settings,
        pageBuilder: (context, _, _) => ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (popped, _) {
              if (!popped) _act(const SurfaceIntent(backId));
            },
            child: _view(live: widget.live && !_controller.commenting),
          ),
        ),
      ),
    ),
  );

  void _act(SurfaceIntent intent) =>
      _controller.act(widget.version.id, widget.screenId, intent);

  Widget _view({required bool live}) {
    final screen = _screen;
    if (screen == null) {
      return ColoredBox(
        color: context.colors.bgPrimary,
        child: const Center(
          child: EmptyState(title: 'Not drawn in this version'),
        ),
      );
    }
    return Actions(
      actions: {
        SurfaceIntent: IntentAction<SurfaceIntent>((intent, _) => _act(intent)),
      },
      child: ScreenView(
        key: ValueKey((widget.version.id, widget.screenId)),
        screen: screen,
        values: _controller.valuesOf(widget.version.id, widget.screenId),
        picture: _controller.picture,
        live: live,
        scrolls: widget.live,
      ),
    );
  }
}
