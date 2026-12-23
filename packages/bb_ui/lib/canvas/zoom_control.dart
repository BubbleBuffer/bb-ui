// Compact zoom bar: zoom out, percentage label button, zoom in, optional fit.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/hover.dart';
import '../icons/icons.dart';
import '../layout/lines.dart';
import '../tokens.dart';
import '../menus/tooltip.dart';

const _defaultMinZoom = 0.1;
const _defaultMaxZoom = 16.0;
const _percentScale = 100;
const _zoomEpsilon = 1e-6;

/// A zoom control strip with zoom-out, percentage button, zoom-in, and an
/// optional zoom-to-fit button.
///
/// Zoom-out and zoom-in automatically disable at [min] and [max]. Each button
/// runs an Intent; the defaults are [ZoomOutIntent], [ZoomInIntent] and
/// [ZoomResetIntent], which a `ZoomActions` above the control answers.
class ZoomControl extends StatelessWidget {
  const ZoomControl({
    super.key,
    required this.zoom,
    this.min = _defaultMinZoom,
    this.max = _defaultMaxZoom,
    this.zoomOut = const ZoomOutIntent(),
    this.zoomIn = const ZoomInIntent(),
    this.label = const ZoomResetIntent(),
    this.fit,
    this.fitIcon = Ico.maximize,
    this.fitLabel = 'Zoom to fit',
    this.zoomOutLabel = 'Zoom out',
    this.zoomInLabel = 'Zoom in',
    this.readoutLabel = 'Zoom level',
    this.zoomOutShortcut,
    this.zoomInShortcut,
    this.readoutShortcut,
    this.fitShortcut,
    this.readoutButton = true,
  }) : assert(min < max);

  /// Current zoom factor where `1.0` represents `100%`.
  final double zoom;

  /// Minimum allowed zoom factor.
  final double min;

  /// Maximum allowed zoom factor.
  final double max;

  /// Run when zoom-out is pressed; disabled automatically when `zoom <= min`.
  final Intent zoomOut;

  /// Run when zoom-in is pressed; disabled automatically when `zoom >= max`.
  final Intent zoomIn;

  /// Run when the percentage readout is pressed (to reset, say, or to open
  /// presets).
  final Intent label;

  /// Run by the trailing "fit to view" icon button; null draws no button.
  /// `ZoomFitIntent` is answered by a `ZoomActions` with `fit` set.
  final Intent? fit;

  /// The icon of the fit button.
  final Ico fitIcon;

  /// The names of the buttons: the tooltip and the accessible name.
  final String fitLabel, zoomOutLabel, zoomInLabel, readoutLabel;

  /// The shortcut each button's tooltip shows as a hint (`Ctrl+0`).
  final String? zoomOutShortcut, zoomInShortcut, readoutShortcut, fitShortcut;

  /// Whether the percentage is a button. False draws it as plain text, for a
  /// cluster where the readout only reports.
  final bool readoutButton;

  /// A key for a part, derived from this control's own `ValueKey<String>`
  /// (`zoom` gives `zoom-in`), so `bb_agent` can address each part by id.
  Key? _part(String name) {
    final k = key;
    return k is ValueKey<String> ? ValueKey('${k.value}-$name') : null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final btnSize = context.touch ? ControlSize.xl : ControlSize.xs;
    final onLabelPressed = intentHandler(context, label);
    final canZoomOut = zoom > min + _zoomEpsilon;
    final canZoomIn = zoom < max - _zoomEpsilon;
    final percentText = '${(zoom * _percentScale).round()}%';

    return Container(
      padding: const EdgeInsets.all(Space.hair),
      decoration: BlockDecoration(
        color: c.bgElevated,
        borderRadius: context.shape.ctl,
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.hair,
        children: [
          _ZoomIconBtn(
            icon: Ico.minus,
            label: zoomOutLabel,
            shortcut: zoomOutShortcut,
            partKey: _part('out'),
            size: btnSize,
            intent: canZoomOut ? zoomOut : null,
          ),
          if (readoutButton)
            ControlMark(
              intent: label,
              control: runtimeType,
              controlKey: key,
              enabled: onLabelPressed != null,
              label: percentText,
              child: AppTooltip(
                label: readoutLabel,
                shortcut: readoutShortcut,
                child: Semantics(
                  button: true,
                  enabled: onLabelPressed != null,
                  label: 'Zoom $percentText',
                  excludeSemantics: true,
                  onTap: onLabelPressed,
                  child: Hover(
                    onTap: onLabelPressed,
                    lift: 0,
                    borderRadius: context.shape.ctl,
                    padding: const EdgeInsets.symmetric(horizontal: Space.xs),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: btnSize.height,
                        minWidth: ControlSize.xxl.height,
                      ),
                      child: Center(
                        heightFactor: 1,
                        child: Text(
                          percentText,
                          style:
                              ts(
                                context.type.uiSmall,
                                c.textPrimary,
                                weight: Weight.strong,
                              ).copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (!readoutButton)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.xs),
              child: Semantics(
                label: 'Zoom $percentText',
                excludeSemantics: true,
                child: Text(
                  percentText,
                  style:
                      ts(
                        context.type.uiSmall,
                        c.textPrimary,
                        weight: Weight.strong,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ),
            ),
          _ZoomIconBtn(
            icon: Ico.plus,
            label: zoomInLabel,
            shortcut: zoomInShortcut,
            partKey: _part('in'),
            size: btnSize,
            intent: canZoomIn ? zoomIn : null,
          ),
          if (fit != null) ...[
            const VLine(height: Space.lg),
            _ZoomIconBtn(
              icon: fitIcon,
              label: fitLabel,
              shortcut: fitShortcut,
              partKey: _part('fit'),
              size: btnSize,
              intent: fit,
            ),
          ],
        ],
      ),
    );
  }
}

class _ZoomIconBtn extends StatelessWidget {
  const _ZoomIconBtn({
    required this.icon,
    required this.label,
    required this.size,
    required this.intent,
    this.shortcut,
    this.partKey,
  });

  final Ico icon;
  final String label;
  final String? shortcut;
  final Key? partKey;
  final ControlSize size;
  final Intent? intent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final onTap = intentHandler(context, intent);
    final enabled = onTap != null;
    return ControlMark(
      intent: intent,
      control: runtimeType,
      controlKey: partKey,
      enabled: enabled,
      label: label,
      icon: icon,
      child: AppTooltip(
        label: label,
        shortcut: shortcut,
        child: Semantics(
          button: true,
          enabled: enabled,
          label: label,
          excludeSemantics: true,
          onTap: onTap,
          child: Hover(
            onTap: onTap,
            lift: 0,
            borderRadius: context.shape.ctl,
            child: SizedBox(
              width: size.height,
              height: size.height,
              child: Center(
                child: Icon20(
                  icon,
                  size: IconSize.sm,
                  color: enabled ? c.iconSecondary : c.textDisabled,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
