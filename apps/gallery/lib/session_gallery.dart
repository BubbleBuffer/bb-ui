// A specimen of the session chrome over an empty stage: the edge tab and strip,
// the display picker, the metrics panel, toasts and keycaps. No stream.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import 'gallery_actions.dart';
import 'gallery_tokens.dart';
import 'key_bar_specimen.dart';

const _displays = [
  DisplayInfo(
    id: '1',
    label: 'Display 1 · main',
    width: 2560,
    height: 1440,
    detail: '2560 x 1440 · 144 Hz',
  ),
  DisplayInfo(
    id: '2',
    label: 'Display 2',
    width: 1920,
    height: 1080,
    x: 2560,
    detail: '1920 x 1080 · 60 Hz',
  ),
  DisplayInfo(
    id: '3',
    label: 'Display 3',
    width: 1080,
    height: 1920,
    x: -1080,
    detail: '1080 x 1920 · 60 Hz',
  ),
];

const _trend = [
  16.8, 16.7, 16.9, 16.6, 16.7, 17.4, 16.8, 16.7, 20.9, 16.9, 16.7, 16.6, //
  16.8, 16.7, 16.9, 16.7, 16.8, 16.6, 16.7, 16.8,
];

/// Opens or closes the display menu in the strip.
class ToggleDisplayMenuIntent extends Intent {
  const ToggleDisplayMenuIntent();
}

/// Shows or hides the stream statistics.
class ToggleStatsIntent extends Intent {
  const ToggleStatsIntent();
}

/// Shows the chosen display.
class PickDisplayIntent extends Intent {
  const PickDisplayIntent(this.display);
  final DisplayInfo display;
}

/// Shows a toast over the page.
class ShowToastIntent extends Intent {
  const ShowToastIntent();
}

class SessionGallery extends StatefulWidget {
  const SessionGallery({super.key});

  @override
  State<SessionGallery> createState() => _SessionGalleryState();
}

class _SessionGalleryState extends State<SessionGallery> {
  String _display = '1';
  bool _stats = true;
  bool _open = false;
  int _toasts = 0;

  late final Map<Type, Action<Intent>> _actions = {
    NoopIntent: CallbackAction<NoopIntent>(onInvoke: (_) => null),
    ToggleDisplayMenuIntent: CallbackAction<ToggleDisplayMenuIntent>(
      onInvoke: (_) {
        setState(() => _open = !_open);
        return null;
      },
    ),
    ToggleStatsIntent: CallbackAction<ToggleStatsIntent>(
      onInvoke: (_) {
        setState(() => _stats = !_stats);
        return null;
      },
    ),
    PickDisplayIntent: CallbackAction<PickDisplayIntent>(
      onInvoke: (intent) {
        setState(() => _display = intent.display.id);
        return null;
      },
    ),
    ShowToastIntent: CallbackAction<ShowToastIntent>(
      onInvoke: (_) {
        setState(() => _toasts++);
        showToast(
          context,
          duration: Motion.toast,
          builder: (context, progress) => ToastCard(
            title: 'Toast $_toasts',
            message: 'Closes by itself after four seconds.',
            icon: Ico.info,
            progress: progress,
            width: Widths.notice,
          ),
        );
        return null;
      },
    ),
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final compact = context.sizeClass.isCompact;
    final strip = EdgeStrip(
      pinLast: true,
      groups: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.sm),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: Sizes.dot,
                height: Sizes.dot,
                decoration: BlockDecoration(
                  color: c.accent,
                  shape: BoxShape.circle,
                ),
              ),
              const Gap(Space.sm),
              Text(
                'Studio PC',
                style: ts(
                  context.type.uiSmall,
                  c.textPrimary,
                  weight: Weight.strong,
                ),
              ),
              const Gap(Space.sm),
              Text(
                '12 ms',
                style: ts(context.type.caption, c.textPrimary, mono: true),
              ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const EdgeStripButton(
              icon: Ico.pointer,
              label: 'Captured',
              signal: true,
              intent: NoopIntent(),
            ),
            const Gap(Space.xs),
            const KeyChord(['Ctrl', 'Alt', 'Shift', 'Z']),
            const Gap(Space.xs),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            EdgeStripButton(
              icon: Ico.monitor,
              label: 'Display $_display',
              menu: true,
              selected: _open,
              intent: const ToggleDisplayMenuIntent(),
            ),
            const EdgeStripButton(
              icon: Ico.gamepad,
              label: 'Game',
              menu: true,
              intent: NoopIntent(),
            ),
            const EdgeStripButton(
              icon: Ico.gauge,
              label: 'Auto',
              menu: true,
              intent: NoopIntent(),
            ),
            const EdgeStripButton(
              icon: Ico.volume,
              semanticLabel: 'Audio',
              intent: NoopIntent(),
            ),
            EdgeStripButton(
              icon: Ico.activity,
              label: 'Stats',
              selected: _stats,
              intent: const ToggleStatsIntent(),
            ),
            const EdgeStripButton(
              icon: Ico.settings,
              semanticLabel: 'Settings',
              intent: UnavailableIntent(),
            ),
          ],
        ),
        const EdgeStripButton(
          icon: Ico.logOut,
          label: 'Leave',
          intent: NoopIntent(),
        ),
      ],
    );
    return Actions(
      actions: _actions,
      child: ColoredBox(
        color: c.bgPrimary,
        child: SafeArea(
          child: SingleChildScrollView(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: PageWidths.wide),
                child: Padding(
                  padding: EdgeInsets.all(compact ? Space.xl : Space.xxxl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: Space.xl,
                        runSpacing: Space.md,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Session chrome',
                            style: tsDisplay(context.type.h1, c.textPrimary),
                          ),
                          Button.quiet(
                            label: c.dark
                                ? 'Use light theme'
                                : 'Use dark theme',
                            key: const ValueKey('theme-toggle'),
                            intent: const ToggleThemeIntent(),
                            size: ControlSize.xl,
                          ),
                        ],
                      ),
                      const _Section('Resting tab and open strip'),
                      _Stage(
                        height: Specimen.strip,
                        child: Column(
                          children: [
                            EdgeTab(
                              label: 'Studio PC',
                              value: '12 ms',
                              mark: c.accent,
                              intent: const NoopIntent(),
                            ),
                            const Gap(Space.xxl),
                            if (compact)
                              strip
                            else
                              FittedBox(fit: BoxFit.scaleDown, child: strip),
                          ],
                        ),
                      ),
                      const _Section('Docked strip and keys'),
                      const Align(
                        alignment: Alignment.topLeft,
                        child: KeyBarSpecimen(),
                      ),
                      const _Section('Display picker'),
                      Wrap(
                        spacing: Space.xl,
                        runSpacing: Space.lg,
                        children: [
                          DisplayPicker(
                            displays: _displays,
                            selectedId: _display,
                            subtitle: '3 on Studio PC',
                            width: Widths.picker,
                            intent: PickDisplayIntent.new,
                            footer: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Follow active window',
                                    style: ts(
                                      context.type.ui,
                                      c.textPrimary,
                                      weight: Weight.strong,
                                    ),
                                  ),
                                ),
                                Text(
                                  'Host supports it',
                                  style: ts(
                                    context.type.uiSmall,
                                    c.textTertiary,
                                    weight: Weight.regular,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            'Showing display $_display',
                            style: ts(context.type.ui, c.textSecondary),
                          ),
                        ],
                      ),
                      const _Section('Metrics panel'),
                      const MetricsPanel(
                        title: 'Stream',
                        hint: 'Ctrl+Alt+Shift+S',
                        trend: _trend,
                        trendCaption: 'frame time, last 4 s',
                        trendValue: '16.7 ms line',
                        metrics: [
                          Metric('round trip', '12 ms'),
                          Metric('decode', '2.1 ms'),
                          Metric('frames', '143.8 fps'),
                          Metric('dropped', '3 (0.1%)'),
                          Metric('bitrate', '38.2 Mb/s'),
                          Metric('packet loss', '0.0%'),
                          Metric('resolution', '2560 x 1440'),
                        ],
                      ),
                      const _Section('Toasts and keycaps'),
                      Wrap(
                        spacing: Space.xl,
                        runSpacing: Space.lg,
                        crossAxisAlignment: WrapCrossAlignment.start,
                        children: [
                          ToastCard(
                            title: 'Mouse and keyboard now go to Studio PC',
                            icon: Ico.pointerClick,
                            content: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              runSpacing: Space.xxs,
                              children: [
                                Text(
                                  'Release with ',
                                  style: ts(
                                    context.type.uiSmall,
                                    c.textSecondary,
                                  ),
                                ),
                                const KeyChord(['Ctrl', 'Alt', 'Shift', 'Z']),
                              ],
                            ),
                            progress: Specimen.toastProgress,
                            width: Specimen.toast,
                          ),
                          const ToastCard(
                            title: 'Input released',
                            message: 'One click on the stream captures again.',
                            icon: Ico.pointer,
                            width: Specimen.toast,
                          ),
                        ],
                      ),
                      const Gap(Space.lg),
                      Wrap(
                        spacing: Space.md,
                        runSpacing: Space.md,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Button.secondary(
                            label: 'Show',
                            semanticLabel: 'Show a toast',
                            size: ControlSize.xl,
                            intent: const ShowToastIntent(),
                          ),
                          Text(
                            'Toasts shown: $_toasts',
                            style: ts(context.type.ui, c.textSecondary),
                          ),
                          const KeyChord(['Ctrl', 'Alt', 'Shift', 'Q']),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A calm area standing in for the content the chrome sits over.
class _Stage extends StatelessWidget {
  const _Stage({required this.child, required this.height});

  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BlockDecoration(
        color: c.bgTertiary,
        borderRadius: Radii.field,
        border: Border.all(color: c.borderSubtle),
      ),
      child: Align(alignment: Alignment.topCenter, child: child),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.xxl, bottom: Space.lg),
    child: SettingsHeading(label),
  );
}
