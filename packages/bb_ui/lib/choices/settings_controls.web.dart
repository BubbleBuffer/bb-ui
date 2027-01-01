// Toggle on the web: the same pill and thumb, moved by a CSS transition with
// an overshoot in place of the spring. SelectButton: the same button, and its
// menu as a popover of the browser's top layer, or in a compact window the
// kit's sheet.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/pressable.dart';
import '../foundation/pressable.web.dart';
import '../icons/icons.dart';
import '../menus/menu.dart';
import '../layout/layout.dart';
import '../status/spinner.dart';
import '../tokens.dart';
import 'select_sheet.dart';
import 'settings_controls.dart';

/// About the path of the kit's spring.
const _spring = Cubic(.34, 1.4, .64, 1);

Widget webToggle(BuildContext context, Toggle toggle) {
  final c = context.colors;
  final clear = c.bgHover.withValues(alpha: 0);
  final value = toggle.value;
  final label = toggle.label;
  Widget switchBox({required bool busy}) => AnimatedContainer(
    duration: Motion.of(context).fast,
    width: Sizes.switchWidth,
    height: Sizes.switchHeight,
    padding: const EdgeInsets.all(Space.hair - Stroke.regular),
    decoration: BlockDecoration(
      color: value ? c.accent : c.palette.switchOff,
      borderRadius: Radii.pill,
      border: Border.all(color: c.edge, width: Stroke.regular),
    ),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Eased(
        duration: const Duration(milliseconds: 250),
        curve: _spring,
        child: Transform.translate(
          offset: Offset(
            value ? Sizes.switchWidth - 2 * Space.hair - Sizes.switchThumb : 0,
            0,
          ),
          child: Container(
            width: Sizes.switchThumb,
            height: Sizes.switchThumb,
            decoration: BlockDecoration(
              color: c.palette.knob,
              shape: BoxShape.circle,
              border: Border.all(color: c.edge, width: Stroke.regular),
            ),
            child: busy
                ? Spinner(size: IconSize.xs, color: c.iconTertiary)
                : null,
          ),
        ),
      ),
    ),
  );

  return Pressable(
    intent: toggle.intent(!value),
    control: toggle.runtimeType,
    controlKey: toggle.key,
    isValue: true,
    toggled: value,
    busy: toggle.pending,
    semanticLabel: toggle.semanticLabel ?? label,
    wideTarget: false,
    borderRadius: Radii.pill,
    hoverColor: clear,
    pressedBackground: clear,
    lift: 0,
    builder: (context, state) => Opacity(
      opacity: state.enabled || state.busy ? 1 : Alpha.muted,
      child: label == null
          ? switchBox(busy: state.busy)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                switchBox(busy: state.busy),
                const Gap(Space.sm),
                Text(
                  label,
                  style: ts(
                    context.type.uiSmall,
                    c.textSecondary,
                    weight: Weight.strong,
                  ),
                ),
              ],
            ),
    ),
  );
}

Widget webSelectButton(BuildContext context, SelectButton<dynamic> select) =>
    _WebSelect(select);

class _WebSelect extends StatefulWidget {
  const _WebSelect(this.select);
  final SelectButton<dynamic> select;
  @override
  State<_WebSelect> createState() => _WebSelectState();
}

class _WebSelectState extends State<_WebSelect> {
  /// Numbered as first built: the same in the VM and in the browser.
  late final String _id = nameIn(context, 'menu');

  @override
  Widget build(BuildContext context) {
    // Its functions take the option's own type, which is not known here.
    final dynamic select = widget.select;
    final c = context.colors;
    final Object? current = select.value;
    final options = select.options as List<Object?>;
    final probe = current ?? options.firstOrNull;
    final can =
        probe != null &&
        intentHandler(context, select.intent(probe) as Intent) != null;
    final text = current == null
        ? select.placeholder as String
        : select.labelOf(current) as String;
    final height = ((select.size as ControlSize?) ?? ControlSize.sm).height;
    final header = select.menuHeader as String?;
    // In a compact window the options are the kit's sheet, as in Flutter.
    final compact = context.windowSizeClass.isCompact;
    Future<Intent?> inSheet(BuildContext surface) async {
      final Object? picked = await showSelectSheet<Object?>(
        surface,
        header: header ?? select.title as String?,
        options: options,
        labelOf: (option) => select.labelOf(option) as String,
        detailOf: (option) {
          final detail = select.detailOf == null
              ? null
              : select.detailOf(option) as String?;
          return detail == null || detail.isEmpty ? null : detail;
        },
        value: current,
      );
      return picked == null || picked == current
          ? null
          : select.intent(picked) as Intent;
    }

    final trigger = Pressable(
      intent: can ? Run(() {}) : const Run(null),
      choose: compact ? inSheet : null,
      control: SelectButton,
      controlKey: select.key as Key?,
      isValue: true,
      label: text,
      wideTarget: false,
      radius: Radii.md,
      background: c.bgElevated,
      border: Border.all(
        color: can ? c.edge : c.borderStrong,
        width: Stroke.regular,
      ),
      depth: Space.hair,
      held: !can,
      padding: height < ControlSize.lg.height
          ? const EdgeInsets.fromLTRB(Space.sm, 0, Space.xs, 0)
          : const EdgeInsets.symmetric(horizontal: Space.md),
      builder: (context, state) => ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: height - Space.hair - Stroke.regular * 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ts(
                  context.type.ui,
                  !can
                      ? c.textDisabled
                      : current == null
                      ? c.textTertiary
                      : c.textSecondary,
                  weight: Weight.regular,
                ),
              ),
            ),
            const Gap(Space.xs),
            Icon20(
              Ico.chevronDown,
              size: IconSize.xs,
              color: can ? c.iconTertiary : c.textDisabled,
            ),
          ],
        ),
      ),
    );
    Widget item(Object? option) {
      final label = select.labelOf(option) as String;
      final detail = select.detailOf == null
          ? null
          : select.detailOf(option) as String?;
      return PopoverInvoker(
        id: _id,
        action: 'hide',
        child: MenuItem(
          key: ValueKey('option-$label'),
          label: label,
          detail: detail == null || detail.isEmpty ? null : detail,
          intent: option == current
              ? Run(() {})
              : select.intent(option) as Intent,
          trailing: option == current
              ? Icon20(Ico.check, size: IconSize.sm, color: c.iconPrimary)
              : null,
        ),
      );
    }

    return Dom(
      css: {'anchor-name': '--$_id'},
      children: [
        // No target is an empty one: the page as written may name the menu.
        PopoverInvoker(id: compact ? '' : _id, child: trigger),
        Dom(
          attrs: {
            'popover': 'auto',
            'id': _id,
            'role': 'menu',
            'aria-label': select.title as String? ?? header ?? text,
          },
          css: {
            'position': 'fixed',
            'inset': 'auto',
            'margin': '${px(Space.xxs)} 0',
            'border': '0',
            'padding': '0',
            'background': 'transparent',
            'overflow': 'visible',
            'position-anchor': '--$_id',
            'position-area': 'bottom span-right',
            'position-try-fallbacks':
                'flip-inline, flip-block, flip-block flip-inline',
          },
          children: [
            MenuList(
              width: Widths.popover,
              header: header,
              children: [for (final o in options) item(o)],
            ),
          ],
        ),
      ],
    );
  }
}

/// The first and last segment of each row, by its layout's key.
final _ends = Expando<(GlobalKey, GlobalKey)>();

/// One row while every label fits whole, else each segment on a line of its
/// own.
Widget web$$_segmentLayout(
  GlobalKey layout,
  bool expand,
  List<Widget> children,
) {
  final (first, last) = _ends[layout] ??= (GlobalKey(), GlobalKey());
  return Dom(
    attrs: {'data-inline': expand ? 'each' : 'all'},
    css: {
      'flex-direction': 'row',
      'flex-wrap': 'wrap',
      'align-items': 'center',
      if (!expand) ...{'width': 'fit-content', 'max-width': '100%'},
      '>*|flex': expand ? '1 1 0' : '0 0 auto',
      '>*|min-width': 'max-content',
      '[data-fits=false]>*|flex-basis': '100%',
      // The track's inset belongs to the segments at its edge.
      '>:not(:first-child)|--touch-l': '0',
      '>:not(:last-child)|--touch-r': '0',
      '[data-fits=false]>*|--touch-l': '1',
      '[data-fits=false]>*|--touch-r': '1',
      '[data-fits=false]>:not(:first-child)|--touch-t': '0',
      '[data-fits=false]>:not(:last-child)|--touch-b': '0',
    },
    children: [
      for (final (i, child) in children.indexed)
        Dom(
          children: [
            i == 0
                ? KeyedSubtree(key: first, child: child)
                : i == children.length - 1
                ? KeyedSubtree(key: last, child: child)
                : child,
          ],
        ),
    ],
  );
}

bool web$$_segmentsStacked(GlobalKey layout) {
  final (first, last) = _ends[layout] ?? (null, null);
  final from = first?.currentContext?.findRenderObject();
  final to = last?.currentContext?.findRenderObject();
  return from is RenderBox &&
      to is RenderBox &&
      to.localToGlobal(Offset.zero).dy >=
          from.localToGlobal(Offset.zero).dy + from.size.height;
}
