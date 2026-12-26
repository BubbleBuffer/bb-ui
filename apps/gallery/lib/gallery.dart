// Standalone specimens of public primitives, without an agent or host.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import 'gallery_actions.dart';
import 'gallery_tokens.dart';
import 'canvas_gallery.dart';
import 'devices_gallery.dart';
import 'editor_gallery.dart';
import 'palette_gallery.dart';
import 'search_gallery.dart';
import 'session_gallery.dart';

/// How far text follows the system text size.
const _maxTextScale = 2.0;

/// Which specimen page the gallery shows.
enum GalleryScene {
  primitives,
  search,
  palette,
  devices,
  session,
  editor,
  canvas,
}

class GalleryApp extends StatefulWidget {
  const GalleryApp({
    super.key,
    this.initialBrightness = Brightness.light,
    this.scene = GalleryScene.primitives,
    this.profile,
  });

  final Brightness initialBrightness;
  final GalleryScene scene;

  /// The product profile the specimens are drawn in; standard when null.
  final ThemeProfile? profile;

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  late Brightness _brightness = widget.initialBrightness;

  // Above the Navigator, so pages and the routes they open all see it.
  late final Map<Type, Action<Intent>> _actions = {
    ToggleThemeIntent: CallbackAction<ToggleThemeIntent>(
      onInvoke: (_) {
        _toggleTheme();
        return null;
      },
    ),
  };

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'UI primitives',
    color: AppColors.light.desk,
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, animation, secondary) => builder(context),
    ),
    // The theme wraps the Navigator and its Overlay, including text handles.
    // A narrow window stands in for a phone: compact and by touch. Text
    // follows the system size up to double.
    builder: (context, child) => LayoutBuilder(
      builder: (context, constraints) {
        final sizeClass = SizeClass.forWidth(constraints.maxWidth);
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxTextScale,
          child: SizeClassScope(
            sizeClass: sizeClass,
            child: AppTheme.profile(
              profile: widget.profile ?? ThemeProfile.standard,
              dark: _brightness == Brightness.dark,
              density: sizeClass.isCompact ? Density.touch : Density.pointer,
              child: Actions(actions: _actions, child: child!),
            ),
          ),
        );
      },
    ),
    home: switch (widget.scene) {
      GalleryScene.primitives => const PrimitiveGallery(),
      GalleryScene.search => const SearchGallery(),
      GalleryScene.palette => const PaletteGallery(),
      GalleryScene.devices => const DevicesGallery(),
      GalleryScene.session => const SessionGallery(),
      GalleryScene.editor => const EditorGallery(),
      GalleryScene.canvas => const CanvasGallery(),
    },
  );

  void _toggleTheme() => setState(() {
    _brightness = _brightness == Brightness.light
        ? Brightness.dark
        : Brightness.light;
  });
}

/// Adds a sample to the count.
class AddSampleIntent extends Intent {
  const AddSampleIntent();
}

/// Sets the count back to zero.
class ResetSamplesIntent extends Intent {
  const ResetSamplesIntent();
}

/// Sets whether the sample is selected.
class SetCheckedIntent extends Intent {
  const SetCheckedIntent(this.checked);
  final bool checked;
}

class PrimitiveGallery extends StatefulWidget {
  const PrimitiveGallery({super.key});

  @override
  State<PrimitiveGallery> createState() => _PrimitiveGalleryState();
}

class _PrimitiveGalleryState extends State<PrimitiveGallery> {
  final _name = TextEditingController(text: 'Sample collection');
  int _count = 0;
  bool _checked = true;

  late final Map<Type, Action<Intent>> _actions = {
    AddSampleIntent: CallbackAction<AddSampleIntent>(
      onInvoke: (_) {
        setState(() => _count++);
        return null;
      },
    ),
    ResetSamplesIntent: CallbackAction<ResetSamplesIntent>(
      onInvoke: (_) {
        setState(() => _count = 0);
        return null;
      },
    ),
    SetCheckedIntent: CallbackAction<SetCheckedIntent>(
      onInvoke: (intent) {
        setState(() => _checked = intent.checked);
        return null;
      },
    ),
  };

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Actions(
      actions: _actions,
      child: ColoredBox(
        color: c.bgPrimary,
        child: SafeArea(
          child: SingleChildScrollView(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: PageWidths.standard,
                ),
                child: Padding(
                  padding: EdgeInsets.all(
                    context.adaptive(compact: Space.xl, medium: Space.xxxl),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: Space.xl,
                        runSpacing: Space.md,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'UI primitives',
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
                      const Gap(Space.md),
                      Text(
                        'Try the controls, edit a field, and open a stack. '
                        'Every specimen uses the same light and dark tokens.',
                        style: ts(context.type.body, c.textSecondary),
                      ),
                      const _Section('Buttons'),
                      Wrap(
                        spacing: Space.md,
                        runSpacing: Space.md,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Button.primary(
                            label: 'Add sample',
                            size: ControlSize.xxl,
                            intent: const AddSampleIntent(),
                          ),
                          SizedBox(
                            width: Specimen.buttonWidth,
                            child: Button.secondary(
                              label: 'Reset',
                              size: ControlSize.xxl,
                              intent: const ResetSamplesIntent(),
                            ),
                          ),
                          const Button.secondary(
                            label: 'Unavailable',
                            intent: UnavailableIntent(),
                          ),
                          Button.icon(
                            Ico.check,
                            size: ControlSize.xxl,
                            semanticLabel: 'Add with icon',
                            intent: const AddSampleIntent(),
                          ),
                        ],
                      ),
                      const Gap(Space.md),
                      Text(
                        'Samples added: $_count',
                        style: ts(context.type.ui, c.textSecondary),
                      ),
                      const _Section('Fields and selection'),
                      Text(
                        'Collection name',
                        style: ts(context.type.ui, c.textPrimary),
                      ),
                      const Gap(Space.sm),
                      Semantics(
                        label: 'Collection name',
                        textField: true,
                        child: Field(
                          controller: _name,
                          placeholder: 'Name a collection',
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const Gap(Space.sm),
                      Text(
                        'Preview: ${_name.text}',
                        style: ts(context.type.uiSmall, c.textSecondary),
                      ),
                      const Gap(Space.lg),
                      Row(
                        children: [
                          StacksCheckbox(
                            key: const ValueKey('selection-checkbox'),
                            checked: _checked,
                            size: Specimen.checkbox,
                            intent: SetCheckedIntent.new,
                          ),
                          const Gap(Space.md),
                          Expanded(
                            child: Text(
                              _checked
                                  ? 'Sample selected'
                                  : 'Sample not selected',
                              style: ts(context.type.ui, c.textPrimary),
                            ),
                          ),
                        ],
                      ),
                      const _Section('References and stacks'),
                      Wrap(
                        spacing: Space.sm,
                        runSpacing: Space.sm,
                        children: [
                          ReferenceChip(label: 'Reference', colour: c.accent),
                          ReferenceChip(label: 'Collection', colour: c.pawBg),
                        ],
                      ),
                      const Gap(Space.lg),
                      FoldableStackCard(
                        edge: c.accent,
                        label: 'Three items',
                        title: 'Sample stack',
                        stacked: true,
                        faceKey: const ValueKey('stack-toggle'),
                        peek: Text(
                          'Open to see the contents.',
                          style: ts(context.type.uiSmall, c.textSecondary),
                        ),
                        body: Text(
                          'A stack keeps related items together.',
                          style: ts(context.type.body, c.textPrimary),
                        ),
                      ),
                      const _Section('Semantic colours'),
                      Wrap(
                        spacing: Space.md,
                        runSpacing: Space.md,
                        children: [
                          for (final (label, colour) in [
                            ('Surface', c.bgSecondary),
                            ('Accent', c.accent),
                            ('Constructive', c.okBg),
                            ('Information', c.infoBg),
                            ('Attention', c.attnBg),
                            ('Danger', c.dangerBg),
                          ])
                            SizedBox(
                              width: Specimen.swatchWidth,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    height: ControlSize.xxl.height,
                                    decoration: BlockDecoration(
                                      color: colour,
                                      border: Border.all(color: c.borderStrong),
                                      borderRadius: Radii.field,
                                    ),
                                  ),
                                  const Gap(Space.xs),
                                  Text(
                                    label,
                                    style: ts(
                                      context.type.uiSmall,
                                      c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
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

class _Section extends StatelessWidget {
  const _Section(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.xxl, bottom: Space.lg),
    child: SettingsHeading(label),
  );
}
