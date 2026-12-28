// The named tones: quiet colours an app can give a card, a tile, a button, a
// pill or a destination. All of them come from the palette, laid over the
// profile's own surface.

import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// A colour option for a surface. [neutral] is the kit as it is; the others
/// are pastels, in light and dark.
///
/// A tone tells things apart and says nothing by itself: whatever it stands
/// for also has a word or a mark. The status colours (danger, attention, went
/// well) are not tones and keep their meaning on every one of them.
enum Tone { neutral, apricot, sun, moss, sky, lilac, paw }

/// The colours of one [Tone] in one theme. [ink], [quiet] and [link] are
/// readable (at least 4.5:1) on [fill], [hover] and [pressed].
@immutable
class ToneColors {
  const ToneColors({
    required this.fill,
    required this.hover,
    required this.pressed,
    required this.side,
    required this.line,
    required this.ink,
    required this.quiet,
    required this.link,
  });

  /// The surface, and the same under the pointer and while it is pressed.
  final Color fill, hover, pressed;

  /// The side of a block below its face.
  final Color side;

  /// A seam on the surface, between two rows.
  final Color line;

  /// Text, quieter text and accent-coloured text.
  final Color ink, quiet, link;
}

/// How strong a tone's colour is over the surface, and its hue in a dark theme.
/// The palette's own spaces are pale, which over a dark surface is only grey.
const _washes = <Tone, ({double light, double dark, double darkHue})>{
  Tone.apricot: (light: .62, dark: .38, darkHue: 22),
  Tone.sun: (light: .85, dark: .27, darkHue: 50),
  Tone.moss: (light: .42, dark: .27, darkHue: 105),
  Tone.sky: (light: .7, dark: .42, darkHue: 210),
  Tone.lilac: (light: .42, dark: .42, darkHue: 271),
  Tone.paw: (light: .55, dark: .42, darkHue: 350),
};

/// How strong and how light a hue is before it is laid over a dark surface.
const _darkSaturation = .5, _darkLightness = .48;

/// How far a surface goes towards the ink under the pointer and pressed.
const _hoverStep = .04, _pressedStep = .08;

/// How far quiet text and links go towards the ink on a tone, and how far a
/// seam does from the surface.
const _quietStep = .75, _linkStep = .7, _lineStep = .2;

/// How far a side goes towards the ink (light) or the shade (dark).
const _sideLight = .16, _sideDark = .25;

/// The hue of lilac, which the palette does not have: paw, turned.
const _lilacHue = 271.0;

/// The sky as a wash; the palette's own is nearly grey.
const _skySaturation = .66, _skyLightness = .78;

/// The words on the fills of the status colours: the palette's own inks, which
/// also stand on plain surfaces, are too close to these fills to read.
const _onDanger = (light: Color(0xFF822B2B), dark: Color(0xFFF4C6C6));
const _onOk = (light: Color(0xFF256234), dark: Color(0xFFAEDFB7));

/// How much sun is in moss, so that it is not the green of "went well".
const _mossSun = .35;

/// A tone's colour before it is laid over a light surface.
Color _seed(Tone tone, ProfileColors p) => switch (tone) {
  Tone.neutral => p.raised,
  Tone.apricot => p.spaceApricot,
  Tone.sun => p.spaceSun,
  Tone.moss => Color.lerp(
    ProfileColors.light.constructiveInk,
    p.spaceSun,
    _mossSun,
  )!,
  Tone.sky => HSLColor.fromColor(
    p.spaceSky,
  ).withSaturation(_skySaturation).withLightness(_skyLightness).toColor(),
  Tone.lilac => HSLColor.fromColor(
    ProfileColors.light.spacePaw,
  ).withHue(_lilacHue).toColor(),
  Tone.paw => p.spacePaw,
};

// Kept for each theme, so that a surface that builds again hands the same
// colours down and nothing below it has to.
final _tones = Expando<Map<Tone, ToneColors>>('tones');
final _surfaces = Expando<Map<Tone, AppColors>>('surfaces');
final _toned = Expando<bool>('toned');

extension AppTones on AppColors {
  /// A word on the danger and the "went well" fill, readable (at least 4.5:1)
  /// there. A mark keeps the palette's `dangerInk` or `constructiveInk`.
  Color get onDanger => dark ? _onDanger.dark : _onDanger.light;
  Color get onOk => dark ? _onOk.dark : _onOk.light;

  /// The colours of [tone] in this theme. [Tone.neutral] is a raised surface
  /// as it is without a tone.
  ToneColors tone(Tone tone) =>
      (_tones[this] ??= {}).putIfAbsent(tone, () => _resolve(tone));

  ToneColors _resolve(Tone tone) {
    final wash = _washes[tone];
    if (wash == null) {
      return ToneColors(
        fill: bgElevated,
        hover: Color.alphaBlend(bgHover, bgElevated),
        pressed: Color.alphaBlend(bgPressed, bgElevated),
        side: side,
        line: borderSubtle,
        ink: textPrimary,
        quiet: textSecondary,
        link: accentInk,
      );
    }
    final fill = Color.lerp(
      bgElevated,
      dark
          ? HSLColor.fromAHSL(
              1,
              wash.darkHue,
              _darkSaturation,
              _darkLightness,
            ).toColor()
          : _seed(tone, palette),
      dark ? wash.dark : wash.light,
    )!;
    Color towardsInk(Color from, double step) =>
        Color.lerp(from, textPrimary, step)!;
    return ToneColors(
      fill: fill,
      hover: towardsInk(fill, _hoverStep),
      pressed: towardsInk(fill, _pressedStep),
      side: dark
          ? Color.lerp(fill, Blocks.shade, _sideDark)!
          : towardsInk(fill, _sideLight),
      line: towardsInk(fill, _lineStep),
      ink: textPrimary,
      quiet: towardsInk(textSecondary, _quietStep),
      link: towardsInk(accentInk, _linkStep),
    );
  }

  /// This theme for what stands on a surface in [tone]: quiet text, icons,
  /// seams and hover fills are the tone's, so that they stay readable there.
  /// [Tone.neutral] gives this theme back.
  AppColors on(Tone tone) => tone == Tone.neutral
      ? this
      : (_surfaces[this] ??= {}).putIfAbsent(tone, () {
          final colors = _on(this.tone(tone));
          _toned[colors] = true;
          return colors;
        });

  /// A status fill for this theme. In a dark theme they are washes, which would
  /// mix with a tone below them: on a tone this is [wash] as it looks on a
  /// plain surface. Anywhere else it is [wash] itself.
  Color statusFill(Color wash) =>
      _toned[this] ?? false ? Color.alphaBlend(wash, bgElevated) : wash;

  AppColors _on(ToneColors t) => AppColors(
    dark: dark,
    palette: palette,
    stage: stage,
    bgPrimary: bgPrimary,
    bgSecondary: bgSecondary,
    bgTertiary: bgTertiary,
    bgElevated: bgElevated,
    bgHover: t.hover,
    bgPressed: t.pressed,
    bgSelectedBlock: bgSelectedBlock,
    textSelection: textSelection,
    textPrimary: t.ink,
    textSecondary: t.quiet,
    textTertiary: t.quiet,
    textDisabled: textDisabled,
    iconPrimary: iconPrimary,
    iconSecondary: t.quiet,
    iconTertiary: t.quiet,
    border: t.line,
    borderSubtle: t.line,
    borderStrong: borderStrong,
    borderTranslucent: t.line,
    divider: t.line,
    accent: accent,
    accentHover: accentHover,
    inlineCodeBg: inlineCodeBg,
    inlineCodeText: inlineCodeText,
    overlay: overlay,
    desk: desk,
    accentInk: t.link,
    onAccent: onAccent,
    focus: focus,
    thread: thread,
    threadStrong: threadStrong,
    okBg: Color.alphaBlend(okBg, bgElevated),
    infoBg: Color.alphaBlend(infoBg, bgElevated),
    attnBg: Color.alphaBlend(attnBg, bgElevated),
    dangerBg: Color.alphaBlend(dangerBg, bgElevated),
    pawBg: Color.alphaBlend(pawBg, bgElevated),
    darkRail: darkRail,
    darkRail2: darkRail2,
    darkRailInk: darkRailInk,
    darkRailMuted: darkRailMuted,
    darkRailLine: darkRailLine,
    shadow: shadow,
    shadowHover: shadowHover,
    shadowStack: shadowStack,
  );
}
