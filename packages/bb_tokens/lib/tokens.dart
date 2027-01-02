// The kit's tokens: the unified BubbleBuffer language plus the app-wide type
// scale and bundled fonts. Every colour, radius, height, spacing step, weight,
// duration, curve and shadow comes from `src/bb_tokens.g.dart`, generated from
// the BubbleBufferDesign repository (packages/bb_tokens/README.md).
// No Material anywhere: this is the only theme the widgets read.

import 'package:flutter/widgets.dart';

import 'src/bb_tokens.g.dart';
import 'src/touch_reach.dart';

export 'src/bb_tokens.g.dart';
export 'src/content_colors.dart';
export 'src/tones.dart';
export 'src/touch_reach.dart';

/// Bundled fonts used identically on every platform and in golden tests.
String sansFamily = 'Atkinson Hyperlegible Next';
String monoFamily = 'Fragment Mono';
String displayFamily = 'Bricolage Grotesque';
const monoFallback = ['monospace'];

/// Fully transparent. `Colors.transparent` is Material, which the kit avoids.
const kTransparent = Color(0x00000000);

/// An opaque colour for alpha masks, where only the alpha channel matters.
const kMaskOpaque = Color(0xFF000000);

/// Quiet space colours shared by the tree, agenda and checklist progress.
const spaceColorNames = ['apricot', 'paw', 'moss', 'duvet', 'sun', 'sky'];
Color? spaceColor(String? name, Brightness brightness) {
  final p = brightness == Brightness.dark
      ? ProfileColors.dark
      : ProfileColors.light;
  return switch (name) {
    'apricot' => p.spaceApricot,
    'paw' => p.spacePaw,
    'moss' => p.spaceMoss,
    'duvet' => p.spaceDuvet,
    'sun' => p.spaceSun,
    'sky' => p.spaceSky,
    _ => null,
  };
}

/// Opaque edge/tile colours; the quiet dot/pill palette above stays separate.
class SpacePatch {
  const SpacePatch(this.fill, this.deep, this.ink);
  final Color fill, deep, ink;

  Color get hover => Color.alphaBlend(ink.withValues(alpha: .12), fill);

  /// Moss keeps its original backing behind title/glyphs on hover.
  Color get hoverTextBacking =>
      fill == ProfileColors.light.spacePatchMossFill ? fill : hover;
}

SpacePatch? spacePatch(
  String? name,
  Brightness brightness, {
  bool rail = false,
}) {
  final dark = brightness == Brightness.dark || (rail && name == 'duvet');
  final p = dark ? ProfileColors.dark : ProfileColors.light;
  return switch (name) {
    'apricot' => SpacePatch(
      p.spacePatchApricotFill,
      p.spacePatchApricotDeep,
      p.spacePatchApricotInk,
    ),
    'paw' => SpacePatch(
      p.spacePatchPawFill,
      p.spacePatchPawDeep,
      p.spacePatchPawInk,
    ),
    'moss' => SpacePatch(
      p.spacePatchMossFill,
      p.spacePatchMossDeep,
      p.spacePatchMossInk,
    ),
    'duvet' => SpacePatch(
      p.spacePatchDuvetFill,
      p.spacePatchDuvetDeep,
      p.spacePatchDuvetInk,
    ),
    'sun' => SpacePatch(
      p.spacePatchSunFill,
      p.spacePatchSunDeep,
      p.spacePatchSunInk,
    ),
    'sky' => SpacePatch(
      p.spacePatchSkyFill,
      p.spacePatchSkyDeep,
      p.spacePatchSkyInk,
    ),
    _ => null,
  };
}

class AppColors {
  const AppColors({
    required this.dark,
    required this.bgPrimary,
    required this.bgSecondary,
    required this.bgTertiary,
    required this.bgElevated,
    required this.bgHover,
    required this.bgPressed,
    required this.bgSelectedBlock,
    required this.textSelection,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textDisabled,
    required this.iconPrimary,
    required this.iconSecondary,
    required this.iconTertiary,
    required this.border,
    required this.borderSubtle,
    required this.borderStrong,
    required this.borderTranslucent,
    required this.divider,
    required this.accent,
    required this.accentHover,
    required this.inlineCodeBg,
    required this.inlineCodeText,
    required this.overlay,
    required this.desk,
    required this.accentInk,
    required this.onAccent,
    required this.focus,
    required this.thread,
    required this.threadStrong,
    required this.okBg,
    required this.infoBg,
    required this.attnBg,
    required this.dangerBg,
    required this.pawBg,
    required this.darkRail,
    required this.darkRail2,
    required this.darkRailInk,
    required this.darkRailMuted,
    required this.darkRailLine,
    required this.shadow,
    required this.shadowHover,
    required this.shadowStack,
    ProfileColors? palette,
    Color? stage,
    this.page = false,
  }) : palette = palette ?? (dark ? ProfileColors.dark : ProfileColors.light),
       stage = stage ?? desk;

  /// Every role of the agent-kit profile, including the ones below that
  /// have no field of their own (status, diff, context and control colours).
  final ProfileColors palette;
  final bool dark;
  final Color bgPrimary;
  final Color bgSecondary;
  final Color bgTertiary;
  final Color bgElevated;
  final Color bgHover;
  final Color bgPressed;
  final Color bgSelectedBlock;
  final Color textSelection;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textDisabled;
  final Color iconPrimary;
  final Color iconSecondary;
  final Color iconTertiary;
  final Color border;
  final Color borderSubtle;
  final Color borderStrong;
  final Color borderTranslucent;
  final Color divider;
  final Color accent;
  final Color accentHover;
  final Color inlineCodeBg;
  final Color inlineCodeText;
  final Color overlay;
  final Color desk;

  /// The field behind a drawing: darker than the chrome so the artwork leads.
  /// Profiles without a stage use [desk].
  final Color stage;

  /// Accent-coloured text on a surface.
  final Color accentInk;

  /// Ink on an accent fill.
  final Color onAccent;
  final Color focus;
  final Color thread;
  final Color threadStrong;
  final Color okBg;
  final Color infoBg;
  final Color attnBg;
  final Color dangerBg;
  final Color pawBg;

  /// The rail that is dark in both themes. The chat theme's `rail` follows the
  /// theme instead.
  final Color darkRail;
  final Color darkRail2;
  final Color darkRailInk;
  final Color darkRailMuted;
  final Color darkRailLine;

  /// The shadow of a raised surface, of one under the pointer or in a popover,
  /// and of a panel over the page.
  final List<BoxShadow> shadow, shadowHover, shadowStack;

  /// Whether these are the colours of a page people read, from [forPage].
  final bool page;

  /// The outline of a block: ink in light and on a page, a quieter light line
  /// in dark.
  Color get edge =>
      dark && !page ? Color.lerp(thread, threadStrong, .3)! : textPrimary;

  /// The side of a neutral block.
  Color get side => dark
      ? Color.lerp(bgTertiary, const Color(0xFF000000), .25)!
      : Color.lerp(bgTertiary, textPrimary, .12)!;

  /// These colours around another [accent], such as one the user picked. What
  /// stands on it stays [onAccent], so it should be a light or middle tone.
  AppColors withAccent(Color accent) => _copy(
    accent: accent,
    accentHover: page
        ? _lit(accent)
        : Color.alphaBlend(textPrimary.withValues(alpha: .14), accent),
    accentInk: Color.lerp(accent, textPrimary, .5)!,
  );

  /// These colours on a page people read rather than work in: outlines and the
  /// focus ring in full ink, also in dark, a ground close to the cards on it,
  /// and a hover as light as that ground. In dark the cards take the quieter
  /// surface's colour, so what is set off on them, such as code or a table's
  /// head, takes the raised one.
  AppColors forPage() {
    if (page) return this;
    final ground = dark ? desk : Color.lerp(desk, bgPrimary, .55)!;
    return _copy(
      page: true,
      desk: ground,
      bgPrimary: dark ? bgSecondary : bgPrimary,
      bgSecondary: dark ? bgElevated : bgSecondary,
      inlineCodeBg: dark ? bgElevated : inlineCodeBg,
      bgHover: ground,
      focus: textPrimary,
      accentHover: _lit(accent),
    );
  }

  static Color _lit(Color color) =>
      Color.lerp(color, const Color(0xFFFFFFFF), .12)!;

  AppColors _copy({
    Color? bgPrimary,
    Color? bgSecondary,
    Color? inlineCodeBg,
    Color? bgHover,
    Color? accent,
    Color? accentHover,
    Color? accentInk,
    Color? focus,
    Color? desk,
    bool? page,
  }) => AppColors(
    dark: dark,
    bgPrimary: bgPrimary ?? this.bgPrimary,
    bgSecondary: bgSecondary ?? this.bgSecondary,
    bgTertiary: bgTertiary,
    bgElevated: bgElevated,
    bgHover: bgHover ?? this.bgHover,
    bgPressed: bgPressed,
    bgSelectedBlock: bgSelectedBlock,
    textSelection: textSelection,
    textPrimary: textPrimary,
    textSecondary: textSecondary,
    textTertiary: textTertiary,
    textDisabled: textDisabled,
    iconPrimary: iconPrimary,
    iconSecondary: iconSecondary,
    iconTertiary: iconTertiary,
    border: border,
    borderSubtle: borderSubtle,
    borderStrong: borderStrong,
    borderTranslucent: borderTranslucent,
    divider: divider,
    accent: accent ?? this.accent,
    accentHover: accentHover ?? this.accentHover,
    inlineCodeBg: inlineCodeBg ?? this.inlineCodeBg,
    inlineCodeText: inlineCodeText,
    overlay: overlay,
    desk: desk ?? this.desk,
    accentInk: accentInk ?? this.accentInk,
    onAccent: onAccent,
    focus: focus ?? this.focus,
    thread: thread,
    threadStrong: threadStrong,
    okBg: okBg,
    infoBg: infoBg,
    attnBg: attnBg,
    dangerBg: dangerBg,
    pawBg: pawBg,
    darkRail: darkRail,
    darkRail2: darkRail2,
    darkRailInk: darkRailInk,
    darkRailMuted: darkRailMuted,
    darkRailLine: darkRailLine,
    shadow: shadow,
    shadowHover: shadowHover,
    shadowStack: shadowStack,
    palette: palette,
    stage: stage,
    page: page ?? this.page,
  );

  static final light = _appColors(ProfileColors.light, dark: false);

  static final darkTheme = _appColors(ProfileColors.dark, dark: true);

  /// The `pawth` product profile, light. Chrome is the family canvas colour
  /// and the stage a darker field. Seams are the family boundary.
  static final pawthLight = _pawthColors(
    FamilyColors.light,
    ProductDialect.pawth,
    ProfileColors.light,
    dark: false,
  );

  /// The `pawth` product profile, dark.
  static final pawthDark = _pawthColors(
    FamilyColors.dark,
    ProductDialect.pawthDark,
    ProfileColors.dark,
    dark: true,
  );
}

/// The `pawth` dialect over the generated palette: roles come from the family
/// colours, not from the dialect's `boundary`, which holds the strong seam.
/// The editor's own CSS (hover, selected, stage) is the reference for the
/// blends.
AppColors _pawthColors(
  FamilyColors f,
  ProductDialect d,
  ProfileColors p, {
  required bool dark,
}) {
  final hover = f.surfaceMuted.withValues(alpha: dark ? .7 : .55);
  final selected = Color.alphaBlend(
    f.accent.withValues(alpha: dark ? .22 : .24),
    f.canvas,
  );
  return AppColors(
    dark: dark,
    palette: p,
    stage: d.stage,
    bgPrimary: f.canvas,
    bgSecondary: f.surface,
    bgTertiary: f.surfaceMuted,
    bgElevated: f.surface,
    bgHover: hover,
    bgPressed: f.surfaceMuted,
    bgSelectedBlock: selected,
    textSelection: f.accent.withValues(alpha: .45),
    textPrimary: f.ink,
    textSecondary: f.muted,
    textTertiary: f.muted.withValues(alpha: .7),
    textDisabled: f.muted.withValues(alpha: .55),
    iconPrimary: f.ink,
    iconSecondary: f.muted,
    iconTertiary: f.muted.withValues(alpha: .7),
    border: f.boundary,
    borderSubtle: f.boundary.withValues(alpha: .5),
    borderStrong: f.boundaryStrong,
    borderTranslucent: f.boundary,
    divider: f.boundary,
    accent: f.accent,
    accentHover: Color.alphaBlend(f.ink.withValues(alpha: .14), f.accent),
    inlineCodeBg: f.canvas,
    inlineCodeText: f.accentText,
    overlay: p.scrim,
    desk: f.canvas,
    accentInk: f.accentText,
    onAccent: f.accentInk,
    focus: dark ? f.focus : f.accentText,
    thread: f.boundary,
    threadStrong: f.boundaryStrong,
    okBg: d.constructive,
    infoBg: d.information,
    attnBg: d.attention,
    dangerBg: d.danger,
    pawBg: p.pawTint,
    darkRail: p.scratchRail,
    darkRail2: p.scratchRail2,
    darkRailInk: p.scratchRailInk,
    darkRailMuted: p.scratchRailMuted,
    darkRailLine: p.scratchRailLine,
    shadow: p.shadow,
    shadowHover: p.shadowHover,
    shadowStack: p.shadowStack,
  );
}

/// Scratch's field names over the generated palette.
AppColors _appColors(ProfileColors p, {required bool dark}) => AppColors(
  dark: dark,
  palette: p,
  bgPrimary: p.surface,
  bgSecondary: p.surface2,
  bgTertiary: p.desk,
  bgElevated: p.raised,
  bgHover: p.hover,
  bgPressed: p.pressed,
  bgSelectedBlock: p.selected,
  textSelection: p.selection,
  textPrimary: p.ink,
  textSecondary: p.muted,
  textTertiary: p.faint,
  textDisabled: p.disabled,
  iconPrimary: p.ink,
  iconSecondary: p.icon,
  iconTertiary: p.iconFaint,
  border: p.seam,
  borderSubtle: p.seamSubtle,
  borderStrong: p.seamStrong,
  borderTranslucent: p.seam,
  divider: p.seam,
  accent: p.accent,
  accentHover: p.accentHover,
  inlineCodeBg: p.codeBg,
  inlineCodeText: p.codeInk,
  overlay: p.scrim,
  desk: p.desk,
  accentInk: p.accentText,
  onAccent: p.accentInk,
  focus: p.focus,
  thread: p.thread,
  threadStrong: p.threadStrong,
  okBg: p.constructive,
  infoBg: p.information,
  attnBg: p.attention,
  dangerBg: p.danger,
  pawBg: p.pawTint,
  darkRail: p.scratchRail,
  darkRail2: p.scratchRail2,
  darkRailInk: p.scratchRailInk,
  darkRailMuted: p.scratchRailMuted,
  darkRailLine: p.scratchRailLine,
  shadow: p.shadow,
  shadowHover: p.shadowHover,
  shadowStack: p.shadowStack,
);

// ---------------------------------------------------------------------------
// Scales. Widgets never write a number for spacing, size, type, stroke,
// opacity or timing: they pick a step from one of these. The bb_lints
// analyzer plugin enforces it (packages/bb_lints).
// ---------------------------------------------------------------------------

/// The spacing scale: every gap, padding, margin and inset is one step.
///
/// Gaps between siblings use `Row`/`Column` `spacing:` or bb_ui's `Gap`.
abstract final class Space {
  static const double hair = 2;
  static const double xxs = Contract.spacing1;
  static const double xs = 6;
  static const double sm = Contract.spacing2;
  static const double md = Contract.spacing3;
  static const double lg = Contract.spacing4;
  static const double xl = Contract.spacing6;
  static const double xxl = Contract.spacing8;
  static const double xxxl = Contract.spacing12;

  /// Every step, smallest first.
  static const steps = [hair, xxs, xs, sm, md, lg, xl, xxl, xxxl];
}

/// Heights of controls: buttons, fields, rows and chips.
enum ControlSize {
  /// The floor for dense tools.
  xs(Contract.controlHeightFloor),
  sm(28),
  md(32),

  /// The dense control of the unified language.
  dense(Contract.controlHeightDense),
  lg(36),
  xl(44),

  /// The default control of the unified language.
  standard(Contract.controlHeightDefault),

  /// The mobile control of the unified language.
  xxl(Contract.controlHeightMobile);

  const ControlSize(this.height);

  /// The control's height in logical pixels.
  final double height;
}

/// Icon sizes. From [lg] up an icon shows its apricot details; below it is drawn
/// in one colour, with wider gaps.
enum IconSize {
  xs(14),
  sm(16),
  md(18),
  lg(20),
  xl(24),

  /// The mark of an empty state.
  xxl(28);

  const IconSize(this.px);

  /// The glyph box in logical pixels.
  final double px;
}

/// Line widths for borders, rules and painted strokes.
abstract final class Stroke {
  static const double hair = 1;
  static const double regular = 1.5;
  static const double bold = 2;
  static const double seam = 3;
}

/// The block shape: how corners are cut, how thick a block is and how it
/// moves.
abstract final class Blocks {
  /// How far a button's side shows below its face, and a card's.
  static const double depth = 3, cardDepth = 5;

  /// The cut that turns a square into a regular octagon, as a share of half
  /// its side. No corner is cut deeper.
  static const double octagon = .586;

  /// How much darker a side is than its face, and the light on its corners.
  static const double sideShade = .18, facetShade = .12;

  /// What a side and its corners are shaded and lit with.
  static const shade = Color(0xFF000000), light = Color(0xFFFFFFFF);

  /// An ear on a card, and its distance from the corner.
  static const double ear = 26, earInset = 4;

  /// How far a card's ears stand above it.
  static const double earRise = ear * .9;

  /// Where a card's ear has its blunt tip, as shares of [ear], and how far its
  /// foot reaches.
  static const earTip = (Offset(.42, .86), Offset(.62, .9));
  static const double earFoot = 1.35;

  /// How far the inner ear stands in from the outer one, sideways and down.
  static const double earInnerX = .5, earInnerY = .36;

  /// A card with less height than this is flat and has no ears.
  static const double earsFrom = 180;

  /// An avatar's ears, as shares of its width.
  static const double cornerEar = .1, cornerEarWidth = .36;

  /// The shake of a control whose action failed, and how far it goes.
  static const failSpring = SpringDescription(
    mass: 1,
    stiffness: 2500,
    damping: 14,
  );
  static const double failShift = 6;

  /// A calico patch.
  static const double patchWidth = 24, patchHeight = 16;

  /// The two inner corners of a patch, as shares of its size, and the most of
  /// a block's width it covers.
  static const patchEdge = (Offset(.32, .86), Offset(.72, .42));
  static const double patchShare = 1 / 3;

  /// Where a twitching ear starts from.
  static const double twitch = .7;

  /// The spring a button comes back on, and the one ears stand up on.
  static const spring = SpringDescription(mass: 1, stiffness: 700, damping: 22);
  static const earSpring = SpringDescription(
    mass: 1,
    stiffness: 260,
    damping: 11,
  );

  /// The spring the mark of a choice slides on, and the one a dialog or menu
  /// grows into place on, with the sizes those start at.
  static const slideSpring = SpringDescription(
    mass: 1,
    stiffness: 520,
    damping: 34,
  );
  static const popSpring = SpringDescription(
    mass: 1,
    stiffness: 620,
    damping: 30,
  );
  static const double popFrom = .9, menuPopFrom = .95;

  /// How much a switch's thumb is squashed when it hits the end of its track,
  /// for each part of the way it would have run past it.
  static const double squash = 1.2;
}

/// Opacity steps for a colour laid over another.
abstract final class Alpha {
  /// A faint wash, for example a hover tint over a patch.
  static const double tint = .12;

  /// A visible but quiet ring or fill.
  static const double wash = .35;

  /// Half strength, for example a disabled or danger border.
  static const double muted = .5;

  /// Nearly opaque, for example a pressed fill.
  static const double strong = .9;
}

/// Widths of floating, side and centred surfaces.
abstract final class Widths {
  /// A column of names before controls.
  static const double label = 80;

  /// The least width of a number that shares its row with other numbers.
  static const double stat = 140;

  /// The least width of a tile in a grid.
  static const double tile = 200;
  static const double popover = 220;

  /// The least width of a card that shares its row with others.
  static const double card = 240;
  static const double menu = 260;
  static const double tooltip = 280;
  static const double panel = 280;
  static const double dialog = 320;
  static const double picker = 340;
  static const double notice = 360;
  static const double form = 420;
  static const double sheet = 480;
  static const double palette = 560;
  static const double content = 720;
}

/// Heights of bounded surfaces.
abstract final class Heights {
  /// A scrolling list inside a sheet or popover.
  static const double list = 360;

  /// A centred dialog's largest height.
  static const double dialog = 640;

  /// The shortest a centred dialog gets on a small screen.
  static const double dialogMin = 200;

  /// A picture's preview inside a form, and the least that holds a button.
  static const double preview = 120, previewMin = 64;

  /// A log or other long text that scrolls inside a form.
  static const double log = 220;

  /// A tile with a picture, a title and a status.
  static const double tile = 224;
}

/// Fixed sizes of small components: marks, tiles, handles and frames.
abstract final class Sizes {
  /// A status or legend dot.
  static const double dot = 8;

  /// A marker bullet in a list, and the bar-shaped marker beside it.
  static const double bullet = 8, barWidth = 4, barHeight = 12;

  /// A card's coloured leading edge.
  static const double edge = 4;

  /// The task checkbox.
  static const double checkbox = 22;

  /// A square icon tile at the start of a row.
  static const double tile = 40;

  /// A small icon tile, such as a notice's icon.
  static const double tileSmall = 36;

  /// The tile of a small part, and the picture in it.
  static const double partTile = 96, partPicture = 64;

  /// The round mark above an empty state.
  static const double emptyMark = 56;

  /// A pill-shaped label's height.
  static const double pill = 20;

  /// The switch track and its thumb.
  static const double switchWidth = 30, switchHeight = 18, switchThumb = 14;

  /// The grab handle at the top of a bottom sheet.
  static const double grabWidth = 36, grabHeight = 4;

  /// The label column of a key/value row.
  static const double labelColumn = 88;

  /// The frame a QR code sits in, and the quiet margin a QR code needs
  /// around its modules as a share of the frame.
  static const double qr = 200, qrQuietZone = 1 / 12;

  /// A sparkline's height.
  static const double sparkline = 24;

  /// A short vertical rule between toolbar items.
  static const double rule = 20;

  /// A text selection handle's radius.
  static const double selectionHandle = 7;

  /// How far a focus ring sits outside its control.
  static const double focusGap = 3;

  /// A display picker's preview of the screen arrangement.
  static const double displayMap = 124;

  /// The least width of an icon in a docked strip. The strip gives it more
  /// where there is room.
  static const double dockItem = 40;

  /// The least height of a docked strip's icon with its name under it.
  static const double dockLabelled = 60;

  /// A key of an arrow pad, for a thumb that finds it without looking.
  static const double arrowKeyWidth = 56, arrowKeyHeight = 52;

  /// The mark under a key that is on: a dot for the next key only, a bar while
  /// it is locked.
  static const double latchDot = 4, latchBar = 16;
}

/// A font weight from the type ramp: the contract weights of tokens.json.
///
/// Atkinson Hyperlegible Next and Bricolage Grotesque ship as variable fonts,
/// so [axis] is applied exactly through the `wght` axis (450, 720, 620, 760).
/// [fontWeight] is the nearest static weight, used only for a face without a
/// weight axis. Fragment Mono is static (Regular only): code text keeps 400.
enum Weight {
  regular(FontWeight.w400, Contract.typographyUiWeightRegular),

  /// Running text on a page, a little lighter than [regular].
  book(FontWeight.w400, 400),
  strong(FontWeight.w700, Contract.typographyUiWeightStrong),

  /// Between regular and strong: the weight of a labelled control in the
  /// `pawth` ramp.
  semibold(FontWeight.w600, 600),

  /// The display face's title weight.
  display(FontWeight.w600, Contract.typographyDisplayWeightRegular),

  /// The display face's heading weight.
  displayStrong(FontWeight.w800, Contract.typographyDisplayWeightStrong);

  const Weight(this.fontWeight, this.axis);

  /// The nearest static weight, for faces without a weight axis.
  final FontWeight fontWeight;

  /// The value of a variable font's `wght` axis.
  final double axis;
}

/// One entry of the type scale: size and line height in logical px, weight.
/// Only [TypeScale] makes them; widgets pick a role from `context.type`.
class TypeSpec {
  const TypeSpec._(this.size, this.line, this.weight);
  final double size, line;
  final Weight weight;
}

/// The type ramp. [pointer] is for mouse and trackpad, [touch] for fingers;
/// `AppTheme` picks one from its [Density].
class TypeScale {
  const TypeScale._({
    required this.pageTitle,
    required this.display,
    required this.h1,
    required this.h2,
    required this.h3,
    required this.title,
    required this.body,
    required this.item,
    required this.ui,
    required this.uiSmall,
    required this.caption,
    required this.micro,
    required this.code,
    required this.codeSmall,
  });

  /// The page's name above everything else.
  final TypeSpec pageTitle;

  /// A large name in the display face, such as a selected item's title.
  final TypeSpec display;

  /// Section headings, largest first.
  final TypeSpec h1, h2, h3;

  /// The name on a row or card.
  final TypeSpec title;

  /// Running text.
  final TypeSpec body;

  /// A row in a menu, list or setting: [ui] with a pointer, [body] by touch.
  final TypeSpec item;

  /// Labels on controls.
  final TypeSpec ui;

  /// Secondary labels and descriptions.
  final TypeSpec uiSmall;

  /// Fine print: metrics, counts and timestamps.
  final TypeSpec caption;

  /// Badges and eyebrows inside small marks.
  final TypeSpec micro;

  /// Monospace for code and identifiers.
  final TypeSpec code, codeSmall;

  static const pointer = TypeScale._(
    pageTitle: TypeSpec._(40, 48, Weight.strong),
    display: TypeSpec._(32, 34, Weight.strong),
    h1: TypeSpec._(30, 39, Weight.strong),
    h2: TypeSpec._(24, 31.2, Weight.strong),
    h3: TypeSpec._(20, 26, Weight.strong),
    title: TypeSpec._(16, 20, Weight.display),
    body: TypeSpec._(16, 24, Weight.regular),
    item: TypeSpec._(14, 20, Weight.strong),
    ui: TypeSpec._(14, 20, Weight.strong),
    uiSmall: TypeSpec._(12, 16, Weight.strong),
    caption: TypeSpec._(11, 15, Weight.regular),
    micro: TypeSpec._(10, 12, Weight.strong),
    code: TypeSpec._(13.6, 20.4, Weight.regular),
    codeSmall: TypeSpec._(12, 16, Weight.regular),
  );

  /// The `pawth` ramp: a 13 px body at 1.45, labels, 12 px notes and 11 px
  /// mono, for a dense editor. [display] is the wordmark.
  static const pawth = TypeScale._(
    pageTitle: TypeSpec._(28, 30, Weight.strong),
    display: TypeSpec._(19, 20, Weight.strong),
    h1: TypeSpec._(20, 26, Weight.strong),
    h2: TypeSpec._(15, 20, Weight.strong),
    h3: TypeSpec._(13, 18.85, Weight.strong),
    title: TypeSpec._(15, 20, Weight.strong),
    body: TypeSpec._(13, 18.85, Weight.regular),
    item: TypeSpec._(13, 18.85, Weight.regular),
    ui: TypeSpec._(13, 18.85, Weight.semibold),
    uiSmall: TypeSpec._(12, 16, Weight.regular),
    caption: TypeSpec._(12, 16, Weight.regular),
    micro: TypeSpec._(10, 12, Weight.regular),
    code: TypeSpec._(11, 16, Weight.regular),
    codeSmall: TypeSpec._(11, 16, Weight.regular),
  );

  /// A page people read, by pointer and by touch: labels the size of its text.
  /// `PageType` has the rest of a page's type.
  static const page = TypeScale._(
    pageTitle: TypeSpec._(48, 52.8, Weight.strong),
    display: TypeSpec._(40, 44, Weight.strong),
    h1: TypeSpec._(28, 30.8, Weight.strong),
    h2: TypeSpec._(24, 26.4, Weight.strong),
    h3: TypeSpec._(22, 24.2, Weight.strong),
    title: TypeSpec._(18, 25.2, Weight.display),
    body: TypeSpec._(18, 28.8, Weight.book),
    item: TypeSpec._(18, 25.2, Weight.strong),
    ui: TypeSpec._(18, 25.2, Weight.strong),
    uiSmall: TypeSpec._(14, 20, Weight.strong),
    caption: TypeSpec._(14, 20, Weight.book),
    micro: TypeSpec._(12, 16, Weight.strong),
    code: TypeSpec._(16, 24, Weight.book),
    codeSmall: TypeSpec._(14, 20, Weight.book),
  );

  static const touch = TypeScale._(
    pageTitle: TypeSpec._(28, 33.6, Weight.strong),
    display: TypeSpec._(28, 32, Weight.strong),
    h1: TypeSpec._(24, 31.2, Weight.strong),
    h2: TypeSpec._(20, 26, Weight.strong),
    h3: TypeSpec._(18, 23.4, Weight.strong),
    title: TypeSpec._(16, 20, Weight.display),
    body: TypeSpec._(16, 22, Weight.regular),
    item: TypeSpec._(16, 22, Weight.strong),
    ui: TypeSpec._(15, 20, Weight.strong),
    uiSmall: TypeSpec._(13, 16, Weight.strong),
    caption: TypeSpec._(11, 15, Weight.regular),
    micro: TypeSpec._(10, 12, Weight.strong),
    code: TypeSpec._(13.6, 20.4, Weight.regular),
    codeSmall: TypeSpec._(12, 16, Weight.regular),
  );
}

/// Large monospace numerals for codes people type in elsewhere ([md]) or
/// compare at a glance ([lg]).
enum NumeralSize {
  md(TypeSpec._(22, 25.3, Weight.regular)),
  lg(TypeSpec._(44, 50.6, Weight.regular));

  const NumeralSize(this.spec);
  final TypeSpec spec;
}

/// The monospace style for numerals of [size], slightly tracked out.
TextStyle tsNumeral(NumeralSize size, Color color) => ts(
  size.spec,
  color,
  mono: true,
).copyWith(letterSpacing: _numeralTracking * size.spec.size);

const _numeralTracking = .04;

/// The body text style for [s] in [color]. [weight] overrides the role's.
TextStyle ts(TypeSpec s, Color color, {Weight? weight, bool mono = false}) =>
    TextStyle(
      inherit: false,
      fontFamily: mono ? monoFamily : sansFamily,
      // Fragment Mono supplies symbols missing from the bundled body font.
      fontFamilyFallback: mono ? monoFallback : [monoFamily],
      fontSize: s.size,
      height: s.line / s.size,
      leadingDistribution: TextLeadingDistribution.even,
      fontWeight: (weight ?? s.weight).fontWeight,
      fontVariations: mono
          ? null
          : [FontVariation('wght', (weight ?? s.weight).axis)],
      color: color,
      decoration: TextDecoration.none,
    );

/// A style in another [Weight]. A variable font draws the weight its axis says
/// and only thickens the letters for a bolder [TextStyle.fontWeight], so both
/// are set here.
extension TextWeight on TextStyle {
  TextStyle withWeight(Weight weight) => copyWith(
    fontWeight: weight.fontWeight,
    fontVariations: fontVariations == null
        ? null
        : [
            for (final one in fontVariations!)
              if (one.axis != 'wght') one,
            FontVariation('wght', weight.axis),
          ],
  );
}

/// Display typography, with the condensed variable axes of the display face.
TextStyle tsDisplay(TypeSpec s, Color color, {Weight weight = Weight.display}) {
  return ts(s, color, weight: weight).copyWith(
    fontFamily: displayFamily,
    fontVariations: [
      FontVariation('opsz', s.size.clamp(_opszMin, _opszMax)),
      const FontVariation('wdth', _displayWidth),
      FontVariation('wght', weight.axis),
    ],
    letterSpacing: _displayTracking * s.size,
  );
}

/// The measures of a note somebody reads, and of its blocks.
abstract final class NoteSizes {
  /// The widest its sheet gets, and from which window width down the sheet
  /// fills the window.
  static const double sheet = 816, fills = 640;

  /// Inside the sheet, wide and narrow.
  static const sheetSide = 48.0;
  static const sheetPadding = EdgeInsets.fromLTRB(sheetSide, 40, sheetSide, 56);
  static const narrowSheetPadding = EdgeInsets.fromLTRB(
    Space.xl,
    Space.lg,
    Space.xl,
    40,
  );

  /// Above and below a line in its block, so a line of text takes 28 with a
  /// mouse.
  static const double pad = Space.hair, touchPad = 3;

  /// The room above a heading of level 1, 2 and 3.
  static const headingSpace = [32.0, 22.0, 16.0];
  static const touchHeadingSpace = [20.0, 16.0, 12.0];

  /// The column of a list's markers, and the marks in it.
  static const double marker = 24, markBox = 8;
  static const double disc = 6, ring = 5.5, ringStroke = 1.2, square = 5.5;
  static const double checkbox = 22;

  /// From a check box's column to its words: 8 from the box itself.
  static const double checkboxSpace = Space.sm - (marker - checkbox) / 2;

  /// The room a box (a table, code, a callout, an image, a bookmark) has above
  /// and below beyond a line of words.
  static const double boxSpace = Space.sm;

  static const double calloutIcon = 32, emoji = 17;
  static const double quoteBar = Stroke.seam;
  static const double divider = 13;
  static const double codeLabel = 24;
  static const double imageLeast = 48;
  static const double bookmark = 72, favicon = 14;

  /// A linked note's line, and a line of the table of contents.
  static const double pageRow = 28, pageIcon = 24, tocRow = 30;

  /// Between two columns, and the least a column takes beside another.
  static const double columnGap = 46, column = 180;

  /// The width a table's column is not made wider than by its words: a longer
  /// cell wraps.
  static const double tableColumnMost = 280;

  /// What a table's column has over its words, so that they do not wrap in
  /// a width that is theirs but for the rounding.
  static const double tableSlack = .05;

  /// The length of the fade at an edge that cuts off what scrolls sideways.
  static const double cutFade = 28;

  static const double washOut = Space.hair;

  /// Between the washes of two lines of words that follow each other.
  static const double washGap = Space.xxs;

  /// Inline code and a date against the text around them.
  static const double codeScale = .85, dateScale = .8;
}

/// [base] as inline code: the fixed-width face, a little smaller.
TextStyle inlineCodeStyle(TextStyle base, Color ink) => base.copyWith(
  fontFamily: monoFamily,
  fontFamilyFallback: monoFallback,
  fontSize: base.fontSize! * NoteSizes.codeScale,
  color: ink,
);

/// [base] as a date among words.
TextStyle dateStyle(TextStyle base, Color ink) =>
    base.copyWith(fontSize: base.fontSize! * NoteSizes.dateScale, color: ink);

/// [base] at the size of an emoji that stands for an icon.
TextStyle emojiStyle(TextStyle base) => base.copyWith(
  fontSize: NoteSizes.emoji,
  height: base.height! * base.fontSize! / NoteSizes.emoji,
);

/// The measures of a page people read rather than work in.
abstract final class PageSizes {
  /// The widest its content and its title get.
  static const double content = 1040;
  static const double title = 540;

  /// The least width of a project's card that shares its row.
  static const double card = 320;

  /// The line under the title where a [companion] sits beside it.
  static const double besideCompanion = 200;

  /// What sits on the edge of the first card, and its size on a phone.
  static const double companion = 200;
  static const double smallCompanion = 128;

  /// How deep a companion sits into that edge, and how much stays free to its
  /// right, as shares of its size.
  static const double companionSits = .035;
  static const double companionInset = 1 / 3;

  /// A project's icon, also on a card across the page, and its corners as a
  /// share of its size.
  static const double icon = 56;
  static const double wideIcon = 72;
  static const double iconCorner = .15;

  /// The facts beside a text.
  static const double facts = 240;

  /// Pictures share a row while it is at least this high, and a tall one alone
  /// gets no higher than that.
  static const double pictureRow = 240;
  static const double picture = 560;

  /// The shape of a cover's window.
  static const double coverWindow = 16 / 10;
}

/// The type of a page people read rather than work in: a home page, a project
/// page, an article. Each role has a size for a phone and one for more room.
enum PageType {
  /// The page's title.
  title(
    TypeSpec._(48, 52.8, Weight.strong),
    TypeSpec._(34, 37.4, Weight.strong),
  ),

  /// The name on the card that leads a page.
  leadName(
    TypeSpec._(40, 44, Weight.strong),
    TypeSpec._(28, 30.8, Weight.strong),
  ),

  /// A heading in the text, and the name on a wide card.
  heading(
    TypeSpec._(28, 30.8, Weight.strong),
    TypeSpec._(28, 30.8, Weight.strong),
  ),

  /// The name on a card, and the name of the site.
  name(
    TypeSpec._(24, 26.4, Weight.strong),
    TypeSpec._(24, 26.4, Weight.strong),
  ),

  /// A heading below [heading], and one inside a demo.
  subheading(
    TypeSpec._(22, 24.2, Weight.strong),
    TypeSpec._(22, 24.2, Weight.strong),
  ),

  /// The sentence under the title.
  lead(TypeSpec._(22, 31.9, Weight.book), TypeSpec._(20, 29, Weight.book)),

  /// The text of a wide card.
  wide(TypeSpec._(20, 29, Weight.book), TypeSpec._(18, 26.1, Weight.book)),

  /// The text of a card that shares its row.
  card(TypeSpec._(18, 26.1, Weight.book), TypeSpec._(17, 24.65, Weight.book)),

  /// Running text.
  body(TypeSpec._(18, 28.8, Weight.book), TypeSpec._(17, 27.2, Weight.book)),

  /// A state or a date beside a name.
  note(TypeSpec._(16, 22.4, Weight.book), TypeSpec._(16, 22.4, Weight.book));

  const PageType(this.roomy, this.compact);
  final TypeSpec roomy, compact;

  bool get _display => index <= subheading.index;

  /// The style in [color], for a phone when [compact].
  TextStyle style(Color color, {required bool compact, Weight? weight}) {
    final spec = compact ? this.compact : roomy;
    final text = ts(spec, color, weight: weight);
    return _display
        ? text.copyWith(
            fontFamily: displayFamily,
            fontVariations: [
              FontVariation('opsz', spec.size.clamp(_opszMin, _opszMax)),
              const FontVariation('wdth', 100),
              const FontVariation('wght', 700),
            ],
            letterSpacing: _pageTracking * spec.size,
          )
        : text;
  }
}

const _pageTracking = -.02;

const _opszMin = 12.0, _opszMax = 96.0, _displayWidth = 90.0;
const _displayTracking = -.03;

class Layout {
  static const contentWidth = Widths.content;
  static const textWidth = 708.0;
  static const blockPaddingX = Space.hair;
  static const blockRowGap = Space.hair;
  static const textBlockHeight = 28.0;
  static const topbarHeight = 44.0;
  static const sidebarWidth = 240.0;

  /// A rail of an app's main places, each an icon over its name.
  static const railWidth = 92.0;
  static const sidebarRowHeight = 30.0;
  static const handleOffset = -44.0;

  /// Side padding of a full-width page or list on a compact screen.
  static const gutter = Space.lg;
  static const keyboardToolbarHeight = 44.0;
  static const minTapTarget = 44.0;
  static const listRowHeight = 44.0;
  static const indent = Space.xl;

  /// Shares of the window a floating surface takes: the command palette's
  /// distance from the top and its largest height, and a bottom sheet's
  /// largest height.
  static const paletteTop = .14, paletteHeight = .6, sheetHeight = .85;
}

class Radii {
  static const sm = 4.0, md = 6.0, lg = 10.0, sheet = 12.0;
  static const ctl = Contract.radiusControl;
  static const field = Contract.radiusField;
  static const panel = Contract.radiusPanel;
  static const pill = BorderRadius.all(Radius.circular(999));

  /// Four different corners around [size], in the proportions of [panel].
  static BorderRadius uneven(double size) => BorderRadius.only(
    topLeft: Radius.circular(size * .85),
    topRight: Radius.circular(size * 1.3),
    bottomRight: Radius.circular(size * .7),
    bottomLeft: Radius.circular(size * 1.15),
  );

  /// Four equal corners, for a small mark. A box takes [uneven].
  static BorderRadius all(double r) => BorderRadius.all(Radius.circular(r));
}

/// The asymmetric corner radii of a look. Widgets read them from
/// `context.shape`, so a profile changes every control at once.
@immutable
class Shapes {
  const Shapes({required this.ctl, required this.field, required this.panel});

  /// Buttons, tools and chips.
  final BorderRadius ctl;

  /// Inputs, rows and swatches.
  final BorderRadius field;

  /// Panels and cards.
  final BorderRadius panel;

  /// The unified language: [Radii.ctl], [Radii.field] and [Radii.panel].
  static const standard = Shapes(
    ctl: Contract.radiusControl,
    field: Contract.radiusField,
    panel: Contract.radiusPanel,
  );

  /// The `pawth` profile's tighter corners.
  static final pawth = Shapes(
    ctl: ProductDialect.pawth.radiusControl,
    field: ProductDialect.pawth.radiusField,
    panel: ProductDialect.pawth.radiusPanel,
  );
}

/// A look the app picks once at its root: a palette per brightness, the
/// corner radii and, when it differs, the type ramp.
@immutable
class ThemeProfile {
  const ThemeProfile({
    required this.light,
    required this.dark,
    this.shape = Shapes.standard,
    this.type,
    this.metrics,
  });

  final AppColors light, dark;
  final Shapes shape;

  /// The pointer type ramp; null keeps the density's own.
  final TypeScale? type;

  /// The pointer sizes; null keeps the density's own.
  final Metrics? metrics;

  /// The unified BubbleBuffer language.
  static final standard = ThemeProfile(
    light: AppColors.light,
    dark: AppColors.darkTheme,
  );

  /// The `pawth` product profile: milk chrome, a darker stage, tight corners,
  /// a 13 px type ramp.
  static final pawth = ThemeProfile(
    light: AppColors.pawthLight,
    dark: AppColors.pawthDark,
    shape: Shapes.pawth,
    type: TypeScale.pawth,
    metrics: Metrics.dense,
  );

  AppColors colors({required bool dark}) => dark ? this.dark : light;
}

class Motion {
  static const fast = Contract.motionFast;
  static const standard = Contract.motionFunctional;
  static const sheet = Contract.motionSheet;
  static const wiggle = Duration(milliseconds: 200);

  /// How long a button's face takes to go down.
  static const pressDown = Duration(milliseconds: 60);

  /// How long a pointer rests on a control before its tooltip shows.
  static const hoverDelay = Duration(milliseconds: 500);

  /// How long a tooltip stays after a long press ends.
  static const linger = Duration(milliseconds: 1500);

  /// How long a confirmation such as "Copied" replaces a label.
  static const confirm = Duration(seconds: 2);

  /// How long a control shows that its action failed.
  static const failure = Duration(milliseconds: 1500);

  /// How long a toast stays before it dismisses itself.
  static const toast = Duration(seconds: 4);

  /// How long a toast with an action stays.
  static const toastAction = Duration(seconds: 7);

  /// After a tooltip hides, how long the next one shows without the delay.
  static const warm = Duration(milliseconds: 300);

  /// One turn of a spinner.
  static const spin = Duration(milliseconds: 900);

  static const ease = Contract.motionEasing;

  /// The overshoot is kit-only: the contract has no settle curve.
  static const settle = Cubic(.22, 1.25, .36, 1);
  static const easing = ease;
  static MotionDurations of(BuildContext context) =>
      MotionDurations(MediaQuery.disableAnimationsOf(context));
}

class MotionDurations {
  const MotionDurations(this.reduced);
  final bool reduced;
  Duration get fast => reduced ? Duration.zero : Motion.fast;
  Duration get standard => reduced ? Duration.zero : Motion.standard;
  Duration get sheet => reduced ? Duration.zero : Motion.sheet;
  Duration get wiggle => reduced ? Duration.zero : Motion.wiggle;
}

// ---------------------------------------------------------------------------
// Adapting. Two independent questions replace the old desktop/mobile switch:
// how the user points (Density, set by the host) and how much room a widget
// has (SizeClass, from the nearest SizeClassScope or else the window).
// ---------------------------------------------------------------------------

/// How the user points. It sets control heights, icon sizes, row padding and
/// the type ramp, not the layout.
enum Density {
  pointer,
  touch;

  /// Touch on phones and tablets, pointer elsewhere.
  static Density forPlatform(TargetPlatform platform) => switch (platform) {
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => touch,
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => pointer,
  };

  Metrics get metrics => this == touch ? Metrics.touch : Metrics.pointer;
  TypeScale get type => this == touch ? TypeScale.touch : TypeScale.pointer;
}

/// Sizes that follow [Density]. Read them with `context.metrics`.
class Metrics {
  const Metrics._({
    required this.row,
    required this.listRow,
    required this.tallRow,
    required this.field,
    required this.control,
    required this.target,
    required this.icon,
    required this.iconSmall,
    required this.iconGap,
    required this.padX,
    required this.insetX,
    this.block = ControlSize.lg,
    this.blockPadX = Space.md,
  });

  /// These sizes on a page people read, where buttons are as large as its text.
  Metrics forPage() => Metrics._(
    row: row,
    listRow: listRow,
    tallRow: tallRow,
    field: field,
    control: control,
    target: target,
    icon: icon,
    iconSmall: iconSmall,
    iconGap: iconGap,
    padX: padX,
    insetX: insetX,
    block: ControlSize.standard,
    blockPadX: Space.xl - Space.hair,
  );

  /// The pointer sizes with 28 px fields and controls, for dense tools.
  static const dense = Metrics._(
    row: ControlSize.sm,
    listRow: ControlSize.lg,
    tallRow: 64,
    field: ControlSize.sm,
    control: ControlSize.sm,
    target: ControlSize.xs,
    icon: IconSize.lg,
    iconSmall: IconSize.sm,
    iconGap: Space.sm,
    padX: Space.sm,
    insetX: Space.sm,
  );

  static const pointer = Metrics._(
    row: ControlSize.sm,
    listRow: ControlSize.lg,
    tallRow: 64,
    field: ControlSize.md,
    control: ControlSize.md,
    target: ControlSize.xs,
    icon: IconSize.lg,
    iconSmall: IconSize.sm,
    iconGap: Space.sm,
    padX: Space.sm,
    insetX: Space.sm,
  );

  static const touch = Metrics._(
    row: ControlSize.xl,
    listRow: ControlSize.xl,
    tallRow: 72,
    field: ControlSize.xl,
    control: ControlSize.xl,
    target: ControlSize.xl,
    icon: IconSize.xl,
    iconSmall: IconSize.lg,
    iconGap: Space.md,
    padX: Space.md,
    insetX: Space.lg,
    block: ControlSize.xxl,
  );

  /// A menu row.
  final ControlSize row;

  /// A row in a long list such as the command palette.
  final ControlSize listRow;

  /// A two-line row: a title over a detail line.
  final double tallRow;

  /// A text or search field.
  final ControlSize field;

  /// A button in a dialog or form.
  final ControlSize control;

  /// The smallest hit area of a tappable thing.
  final ControlSize target;

  /// A row's leading icon, and a smaller one for fields and chips.
  final IconSize icon, iconSmall;

  /// Between an icon and its label.
  final double iconGap;

  /// Inside a control, left and right.
  final double padX;

  /// A row's inset from the edge of its list.
  final double insetX;

  /// A filled or outlined button, and a field beside one.
  final ControlSize block;

  /// Inside a filled or outlined button, left and right.
  final double blockPadX;
}

/// How much room there is: compact (phone, narrow pane), medium, expanded.
enum SizeClass {
  compact,
  medium,
  expanded;

  /// The narrowest medium width.
  static const mediumWidth = 600.0;

  /// The narrowest expanded width.
  static const expandedWidth = 1000.0;

  static SizeClass forWidth(double width) => width < mediumWidth
      ? compact
      : width < expandedWidth
      ? medium
      : expanded;

  bool get isCompact => this == compact;

  /// Whether this class is [other] or wider.
  bool atLeast(SizeClass other) => index >= other.index;
}

/// Sets the [SizeClass] below it. The app puts one at the root from the
/// window; a pane can put its own from its constraints (bb_ui's
/// `AdaptiveLayout` does).
class SizeClassScope extends InheritedWidget {
  const SizeClassScope({
    super.key,
    required this.sizeClass,
    required super.child,
  });

  final SizeClass sizeClass;

  /// The nearest scope's class, or the window's when there is none.
  static SizeClass of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SizeClassScope>()?.sizeClass ??
      SizeClass.forWidth(MediaQuery.sizeOf(context).width);

  @override
  bool updateShouldNotify(SizeClassScope old) => old.sizeClass != sizeClass;
}

class AppTheme extends InheritedWidget {
  const AppTheme({
    super.key,
    required this.colors,
    required this.density,
    this.shape = Shapes.standard,
    this.typeScale,
    this.metricsOverride,
    required super.child,
  });

  /// The theme of [profile] in the given brightness.
  factory AppTheme.profile({
    Key? key,
    required ThemeProfile profile,
    required bool dark,
    Density density = Density.pointer,
    required Widget child,
  }) => AppTheme(
    key: key,
    colors: profile.colors(dark: dark),
    density: density,
    shape: profile.shape,
    typeScale: density == Density.pointer ? profile.type : null,
    metricsOverride: density == Density.pointer ? profile.metrics : null,
    child: child,
  );

  final AppColors colors;
  final Density density;

  /// Corner radii of controls, fields and panels.
  final Shapes shape;

  /// Overrides the density's type ramp.
  final TypeScale? typeScale;

  /// Overrides the density's sizes.
  final Metrics? metricsOverride;

  TypeScale get type => typeScale ?? density.type;
  Metrics get metrics => metricsOverride ?? density.metrics;

  static AppTheme of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppTheme>()!;

  @override
  InheritedElement createElement() => _AppThemeElement(this);

  @override
  bool updateShouldNotify(AppTheme old) =>
      old.colors != colors ||
      old.density != density ||
      old.shape != shape ||
      old.typeScale != typeScale ||
      old.metricsOverride != metricsOverride;
}

/// Puts the [TouchReachHost] around the theme's child, which keeps [AppTheme]
/// const.
class _AppThemeElement extends InheritedElement {
  _AppThemeElement(AppTheme super.widget);

  @override
  Widget build() => TouchReachHost(child: super.build());
}

extension ThemeX on BuildContext {
  AppColors get colors => AppTheme.of(this).colors;
  TypeScale get type => AppTheme.of(this).type;
  Shapes get shape => AppTheme.of(this).shape;
  Density get density => AppTheme.of(this).density;
  Metrics get metrics => AppTheme.of(this).metrics;
  bool get touch => density == Density.touch;
  SizeClass get sizeClass => SizeClassScope.of(this);

  /// The window's class, whatever pane this context is in. Overlays and app
  /// chrome follow it: whether a menu opens as a sheet or a popover, whether
  /// the command palette fills the screen. Content inside a pane follows
  /// [sizeClass].
  SizeClass get windowSizeClass =>
      SizeClass.forWidth(MediaQuery.sizeOf(this).width);

  /// The value for the current [SizeClass]; a missing class takes the next
  /// narrower one that is given.
  T adaptive<T>({required T compact, T? medium, T? expanded}) =>
      switch (sizeClass) {
        SizeClass.compact => compact,
        SizeClass.medium => medium ?? compact,
        SizeClass.expanded => expanded ?? medium ?? compact,
      };
}

// ---------------------------------------------------------------------------
// Agent kit tokens: the values of the approved Scratch-skin mockup's
// `theme.css` that the shared scales above do not have.
// ---------------------------------------------------------------------------

/// Sizes of the agent kit (`--fit-composer`, `--pane-min-*`, `--edge-tab`,
/// `--ctl-h`, `--row` in `theme.css`). Breakpoints are [SizeClass]'s.
class KitLayout {
  const KitLayout({
    this.fitComposer = 460,
    this.contextSplit = 680,
    this.paneMinWidth = 200,
    this.paneMinHeight = 120,
    this.edgeTab = 28,
    this.controlHeight = 32,
    this.rowHeight = 28,
  });

  /// The values of `theme.css`.
  static const standard = KitLayout();

  /// Composer width below which Stop and Send drop their labels.
  final double fitComposer;

  /// Context pane width from which a summary's detail sits beside the list
  /// instead of replacing it.
  final double contextSplit;

  /// A workspace pane never renders narrower than this.
  final double paneMinWidth;

  /// A workspace pane never renders shorter than this.
  final double paneMinHeight;

  /// Width of a collapsed pane's edge tab.
  final double edgeTab;

  /// Height of the agent's buttons (`--ctl-h`).
  final double controlHeight;

  /// Height of a list row (`--row`).
  final double rowHeight;
}

/// Motion beyond [Motion]'s.
class KitMotion {
  const KitMotion({this.breathe = const Duration(milliseconds: 2400)});

  static const standard = KitMotion();

  /// One cycle of the running mark's breathing loop (`--breathe`).
  final Duration breathe;
}

/// Text colours for the state roles. Scratch has only fills for them
/// (`okBg`, `dangerBg`, ...); these are the inks the mockup chose:
/// constructive and danger from the edit-row counts in Scratch's
/// `agent_turn.dart`, attention from `accentText` (light) or the attention
/// hue at full strength (dark, 5.3:1 on the 20% fill).
class KitInks {
  const KitInks({
    required this.constructive,
    required this.danger,
    required this.attention,
  });

  static final light = KitInks(
    constructive: ProfileColors.light.constructiveInk,
    danger: ProfileColors.light.dangerInk,
    attention: ProfileColors.light.attentionInk,
  );

  static final dark = KitInks(
    constructive: ProfileColors.dark.constructiveInk,
    danger: ProfileColors.dark.dangerInk,
    attention: ProfileColors.dark.attentionInk,
  );

  /// The inks that go with [colors].
  static KitInks of(AppColors colors) => colors.dark ? dark : light;

  final Color constructive, danger, attention;
}
