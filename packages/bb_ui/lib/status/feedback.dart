// Messages to the person: an inline notice, an empty state and a toast.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../foundation/tone_scope.dart';
import '../icons/icons.dart';
import '../tokens.dart';
import '../layout/layout.dart';

/// What a [NoticeBanner] says. The icon and the title repeat it, so colour is
/// never the only signal.
enum NoticeKind { info, success, attention, danger }

/// An inline message that stays where the thing it explains is: what
/// happened, what is still true, and the narrowest next step ([actions]).
/// [title] is optional; the message alone is a calm hint. A [compact] banner
/// is outlined with no fill and less padding, for a message inside a dense
/// pane; it keeps the icon, the message, the [actions] and the dismiss button.
/// [message] is optional too; without it (or with an empty one) the [title]
/// and [actions] share one row, and a banner needs a title or a message.
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    super.key,
    this.message,
    this.title,
    this.kind = NoticeKind.info,
    this.actions = const [],
    this.intent,
    this.compact = false,
  }) : assert(title != null || (message != null && message != ''));
  final String? message;
  final String? title;
  final NoticeKind kind;
  final List<Widget> actions;

  /// What the close button does; null draws no close button. `DismissIntent`
  /// inside a `DismissScope` hides the banner.
  final Intent? intent;

  /// Outlined, with no fill and less padding.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = c.palette;
    final ty = context.type;
    final message = this.message;
    final hasMessage = message != null && message.isNotEmpty;
    final (Ico icon, Color fill, Color ink, Color line) = switch (kind) {
      NoticeKind.info => (Ico.info, c.bgSecondary, c.iconSecondary, c.border),
      NoticeKind.success => (
        Ico.circleCheck,
        c.okBg,
        p.constructiveInk,
        p.constructiveInk.withValues(alpha: Alpha.wash),
      ),
      NoticeKind.attention => (
        Ico.triangleAlert,
        c.attnBg,
        p.attentionInk,
        p.attentionInk.withValues(alpha: Alpha.wash),
      ),
      NoticeKind.danger => (
        Ico.circleAlert,
        c.dangerBg,
        p.dangerInk,
        p.dangerInk.withValues(alpha: Alpha.wash),
      ),
    };
    return Semantics(
      liveRegion: kind == NoticeKind.danger || kind == NoticeKind.attention,
      container: true,
      child: Container(
        padding: compact
            ? const EdgeInsets.fromLTRB(Space.sm, Space.xs, Space.xxs, Space.xs)
            : const EdgeInsets.fromLTRB(Space.md, Space.md, Space.sm, Space.md),
        decoration: BlockDecoration(
          color: compact ? null : fill,
          borderRadius: context.shape.field,
          border: Border.all(color: compact ? line : c.edge),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: Space.hair),
              child: Icon20(icon, color: ink),
            ),
            Gap(compact ? Space.sm : Space.md),
            Expanded(
              child: hasMessage
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (title != null) ...[
                          Text(
                            title!,
                            style: ts(
                              ty.ui,
                              c.textPrimary,
                              weight: Weight.strong,
                            ),
                          ),
                          const Gap(Space.hair),
                        ],
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: Space.hair,
                          ),
                          child: Text(
                            message!,
                            style: ts(
                              ty.ui,
                              c.textPrimary,
                              weight: Weight.regular,
                            ),
                          ),
                        ),
                        if (actions.isNotEmpty) ...[
                          const Gap(Space.sm),
                          Wrap(
                            spacing: Space.sm,
                            runSpacing: Space.sm,
                            children: actions,
                          ),
                        ],
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            title!,
                            style: ts(
                              ty.ui,
                              c.textPrimary,
                              weight: Weight.strong,
                            ),
                          ),
                        ),
                        if (actions.isNotEmpty) ...[
                          const Gap(Space.sm),
                          Wrap(
                            spacing: Space.sm,
                            runSpacing: Space.sm,
                            children: actions,
                          ),
                        ],
                      ],
                    ),
            ),
            if (intent != null)
              Padding(
                padding: const EdgeInsets.only(left: Space.xxs),
                child: Button.icon(
                  Ico.close,
                  glyph: IconSize.sm,
                  semanticLabel: 'Dismiss',
                  intent: intent!,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// What a list or screen shows when it has nothing yet: an [icon] or a
/// [picture], a [title] that names the situation, a [message] that says what
/// to do, and at most one [action].
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.icon,
    this.picture,
    required this.title,
    this.message,
    this.action,
  }) : assert(icon == null || picture == null, 'An icon or a picture.');

  /// The mark above the title; null leaves the mark out.
  final Ico? icon;

  /// In place of the [icon], such as a mascot. It gives way first where there is
  /// little height.
  final Widget? picture;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Widths.notice),
        child: Padding(
          padding: const EdgeInsets.all(Space.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Container(
                  width: Sizes.emptyMark,
                  height: Sizes.emptyMark,
                  decoration: BlockDecoration(
                    color: c.bgHover,
                    borderRadius: context.shape.panel,
                  ),
                  child: Center(
                    child: Icon20(
                      icon!,
                      size: IconSize.xxl,
                      color: c.iconSecondary,
                    ),
                  ),
                ),
                const Gap(Space.lg),
              ],
              if (picture != null) ...[
                Flexible(child: picture!),
                const Gap(Space.lg),
              ],
              Text(
                title,
                textAlign: TextAlign.center,
                style: tsDisplay(
                  ty.h3,
                  c.textPrimary,
                  weight: Weight.displayStrong,
                ),
              ),
              if (message != null) ...[
                const Gap(Space.sm),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: ts(ty.ui, c.textSecondary, weight: Weight.regular),
                ),
              ],
              if (action != null) ...[const Gap(Space.xl), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// A transient card: an optional [icon] tile, a [title], an optional
/// [message] or [content] under it (for example a `KeyChord`) and, while it
/// counts down, a line along the bottom edge that shrinks as [progress] goes
/// from 1 to 0. [showToast] places one on the overlay.
class ToastCard extends StatelessWidget {
  const ToastCard({
    super.key,
    required this.title,
    this.message,
    this.content,
    this.icon,
    this.progress,
    this.width = Widths.form,
    this.action,
  });
  final String title;
  final String? message;
  final Widget? content;
  final Ico? icon;

  /// The time left, 1 down to 0; null draws no line.
  final double? progress;
  final double width;

  /// The one thing to do about it, at the end: a `Button.secondary` such as
  /// Undo. [showActionToast] shows a card with one.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    return Semantics(
      liveRegion: true,
      container: true,
      child: BlockCard(
        width: width,
        borderRadius: context.shape.ctl,
        child: BlockClip(
          borderRadius: context.shape.ctl,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.md,
                  Space.md,
                  Space.lg,
                  Space.lg,
                ),
                child: Row(
                  children: [
                    if (icon != null) ...[
                      Container(
                        width: Sizes.tileSmall,
                        height: Sizes.tileSmall,
                        decoration: BlockDecoration(
                          color: c.pawBg,
                          borderRadius: context.shape.field,
                        ),
                        child: Center(child: Icon20(icon!, color: c.accentInk)),
                      ),
                      const Gap(Space.md),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: ts(
                              ty.ui,
                              c.textPrimary,
                              weight: Weight.strong,
                            ),
                          ),
                          if (message != null) ...[
                            const Gap(Space.hair),
                            Text(
                              message!,
                              style: ts(ty.uiSmall, c.textSecondary),
                            ),
                          ],
                          if (content != null) ...[
                            const Gap(Space.xs),
                            content!,
                          ],
                        ],
                      ),
                    ),
                    if (action != null) ...[const Gap(Space.md), action!],
                  ],
                ),
              ),
              if (progress != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: Stroke.bold,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: progress!.clamp(0.0, 1.0),
                      child: ColoredBox(
                        color: c.accent,
                        child: const SizedBox(height: Stroke.bold),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hands back a shown toast so the caller can close it early.
class ToastHandle {
  ToastHandle._(this._dismiss);
  final VoidCallback _dismiss;

  /// Removes the toast now. Safe to call after it has gone.
  void dismiss() => _dismiss();
}

/// Shows [builder]'s card on the root overlay for [duration], at the top
/// centre unless [alignment] says otherwise, with a [ToastCard.progress] line
/// when [showProgress] is true and animations are on. One toast at a time per
/// call; the caller decides whether a new one replaces the old.
ToastHandle showToast(
  BuildContext context, {
  required Widget Function(BuildContext context, double? progress) builder,
  Duration duration = Motion.toast,
  Alignment alignment = Alignment.topCenter,
  EdgeInsets margin = const EdgeInsets.only(top: Space.xxxl),
  bool showProgress = true,
}) => _insertToast(
  context,
  builder: (context, progress, _) => builder(context, progress),
  duration: duration,
  alignment: alignment,
  margin: margin,
  showProgress: showProgress,
);

/// Shows a [ToastCard] with one button, such as "Undo", at the top centre. The
/// button runs [action] and takes the toast away.
///
/// The time it stays stops while the pointer is on it or it has the focus, and
/// does not run at all with a screen reader. F6 puts the focus on the button,
/// from wherever it is, and Escape gives it back.
ToastHandle showActionToast(
  BuildContext context, {
  required String title,
  String? message,
  Ico? icon,
  required String actionLabel,
  required Intent action,
  Duration duration = Motion.toastAction,
  Alignment alignment = Alignment.topCenter,
  EdgeInsets margin = const EdgeInsets.fromLTRB(
    Space.lg,
    Space.xxxl,
    Space.lg,
    Space.xxxl,
  ),
}) {
  // The page that shows it may be gone by the time the button is pressed.
  final run = lastingHandler(context, action);
  late final ToastHandle handle;
  return handle = _insertToast(
    context,
    builder: (context, progress, button) => ToastCard(
      title: title,
      message: message,
      icon: icon,
      progress: progress,
      action: KeyedSubtree(
        key: button,
        child: Button.secondary(
          key: const ValueKey('toast-action'),
          label: actionLabel,
          intent: Run.open(
            run == null
                ? null
                : () {
                    handle.dismiss();
                    run();
                  },
          ),
        ),
      ),
    ),
    duration: duration,
    alignment: alignment,
    margin: margin,
    showProgress: true,
    waits: true,
  );
}

ToastHandle _insertToast(
  BuildContext context, {
  required _ToastBuilder builder,
  required Duration duration,
  required Alignment alignment,
  required EdgeInsets margin,
  required bool showProgress,
  bool waits = false,
}) {
  // Overlay.of looks above the context, and a navigator's overlay is below it.
  final own = context is StatefulElement ? context.state : null;
  final overlay =
      Overlay.maybeOf(context, rootOverlay: true) ??
      (own is NavigatorState ? own.overlay : null) ??
      Overlay.of(context);
  final theme = AppTheme.of(context);
  final animate = !MediaQuery.disableAnimationsOf(context);
  late final OverlayEntry entry;
  var gone = false;
  void remove() {
    if (gone) return;
    gone = true;
    entry.remove();
    entry.dispose();
  }

  entry = OverlayEntry(
    builder: (context) => themeLike(
      theme,
      child: _ToastHost(
        duration: duration,
        alignment: alignment,
        margin: margin,
        showProgress: showProgress && animate,
        waits: waits,
        onDone: remove,
        builder: builder,
      ),
    ),
  );
  overlay.insert(entry);
  return ToastHandle._(remove);
}

/// Builds a toast from the time left; [button] goes on its button.
typedef _ToastBuilder = Widget Function(
  BuildContext context,
  double? progress,
  Key button,
);

class _ToastHost extends StatefulWidget {
  const _ToastHost({
    required this.duration,
    required this.alignment,
    required this.margin,
    required this.showProgress,
    required this.waits,
    required this.onDone,
    required this.builder,
  });
  final Duration duration;
  final Alignment alignment;
  final EdgeInsets margin;
  final bool showProgress;

  /// Whether it stays while someone is at it: it has a button.
  final bool waits;
  final VoidCallback onDone;
  final _ToastBuilder builder;

  @override
  State<_ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<_ToastHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl;
  final _button = GlobalKey();
  final _scope = FocusScopeNode(debugLabel: 'Toast');
  bool _hovered = false, _focused = false;

  /// What had the focus before the toast took it.
  FocusNode? _before;

  @override
  void initState() {
    super.initState();
    _ctl = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onDone();
      });
    if (widget.waits) HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void dispose() {
    if (widget.waits) HardwareKeyboard.instance.removeHandler(_onKey);
    if (_focused) _giveBack();
    _scope.dispose();
    _ctl.dispose();
    super.dispose();
  }

  void _run() {
    final waits =
        widget.waits &&
        (_hovered || _focused || MediaQuery.accessibleNavigationOf(context));
    if (waits) {
      _ctl.stop();
    } else if (!_ctl.isAnimating) {
      _ctl.forward();
    }
  }

  void _giveBack() {
    final before = _before;
    _before = null;
    if (before != null && before.context != null) before.requestFocus();
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (event.logicalKey == LogicalKeyboardKey.f6 && !_focused) {
      _before = FocusManager.instance.primaryFocus;
      _scope.requestFocus(_scope.traversalDescendants.firstOrNull);
      return true;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape && _focused) {
      _giveBack();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    Widget card = AnimatedBuilder(
      animation: _ctl,
      builder: (context, _) => widget.builder(
        context,
        widget.showProgress ? 1 - _ctl.value : null,
        _button,
      ),
    );
    if (widget.waits) {
      card = FocusScope(
        node: _scope,
        onFocusChange: (focused) {
          _focused = focused;
          if (mounted) _run();
        },
        child: MouseRegion(
          onEnter: (_) {
            _hovered = true;
            _run();
          },
          onExit: (_) {
            _hovered = false;
            _run();
          },
          child: card,
        ),
      );
    }
    return Align(
      alignment: widget.alignment,
      child: Padding(padding: widget.margin, child: card),
    );
  }
}
