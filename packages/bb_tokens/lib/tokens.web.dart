// AppTheme on the web: its colours become CSS variables on a box of no layout,
// and the widgets below get colours that name them.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import 'tokens.dart';

Widget webAppTheme(BuildContext context, AppTheme theme) {
  final (variables, made) = _named(theme);
  return Dom(
    css: variables,
    children: [Provide(value: made, child: theme.child)],
  );
}

/// What each set of colours was last named to: the widgets below get the same
/// object while nothing changed, so their rows are not rebuilt.
final _last =
    Expando<Map<Density, (AppTheme, Map<String, String>, AppTheme)>>();

(Map<String, String>, AppTheme) _named(AppTheme theme) {
  final c = theme.colors;
  if (_last[c]?[theme.density] case (final from, final variables, final made)
      when from.shape == theme.shape &&
          from.typeScale == theme.typeScale &&
          from.metricsOverride == theme.metricsOverride) {
    return (variables, made);
  }
  final variables = <String, String>{'display': 'contents'};
  Color name(String role, Color color) {
    final value = color.toARGB32();
    variables['--$role'] = Color(value).css;
    return Color.css(value, 'var(--$role)');
  }

  final colors = AppColors(
    dark: c.dark,
    page: c.page,
    palette: c.palette,
    stage: name('stage', c.stage),
    bgPrimary: name('bgPrimary', c.bgPrimary),
    bgSecondary: name('bgSecondary', c.bgSecondary),
    bgTertiary: name('bgTertiary', c.bgTertiary),
    bgElevated: name('bgElevated', c.bgElevated),
    bgHover: name('bgHover', c.bgHover),
    bgPressed: name('bgPressed', c.bgPressed),
    bgSelectedBlock: name('bgSelectedBlock', c.bgSelectedBlock),
    textSelection: name('textSelection', c.textSelection),
    textPrimary: name('textPrimary', c.textPrimary),
    textSecondary: name('textSecondary', c.textSecondary),
    textTertiary: name('textTertiary', c.textTertiary),
    textDisabled: name('textDisabled', c.textDisabled),
    iconPrimary: name('iconPrimary', c.iconPrimary),
    iconSecondary: name('iconSecondary', c.iconSecondary),
    iconTertiary: name('iconTertiary', c.iconTertiary),
    border: name('border', c.border),
    borderSubtle: name('borderSubtle', c.borderSubtle),
    borderStrong: name('borderStrong', c.borderStrong),
    borderTranslucent: name('borderTranslucent', c.borderTranslucent),
    divider: name('divider', c.divider),
    accent: name('accent', c.accent),
    accentHover: name('accentHover', c.accentHover),
    inlineCodeBg: name('inlineCodeBg', c.inlineCodeBg),
    inlineCodeText: name('inlineCodeText', c.inlineCodeText),
    overlay: name('overlay', c.overlay),
    desk: name('desk', c.desk),
    accentInk: name('accentInk', c.accentInk),
    onAccent: name('onAccent', c.onAccent),
    focus: name('focus', c.focus),
    thread: name('thread', c.thread),
    threadStrong: name('threadStrong', c.threadStrong),
    okBg: name('okBg', c.okBg),
    infoBg: name('infoBg', c.infoBg),
    attnBg: name('attnBg', c.attnBg),
    dangerBg: name('dangerBg', c.dangerBg),
    pawBg: name('pawBg', c.pawBg),
    darkRail: name('darkRail', c.darkRail),
    darkRail2: name('darkRail2', c.darkRail2),
    darkRailInk: name('darkRailInk', c.darkRailInk),
    darkRailMuted: name('darkRailMuted', c.darkRailMuted),
    darkRailLine: name('darkRailLine', c.darkRailLine),
    shadow: c.shadow,
    shadowHover: c.shadowHover,
    shadowStack: c.shadowStack,
  );
  final made = AppTheme(
    colors: colors,
    density: theme.density,
    shape: theme.shape,
    typeScale: theme.typeScale,
    metricsOverride: theme.metricsOverride,
    child: const SizedBox.shrink(),
  );
  (_last[c] ??= {})[theme.density] = (theme, variables, made);
  return (variables, made);
}
