// The look of a page people read, around the theme an app already has.

import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// The look of a page people read rather than work in, below it: outlines and
/// the focus ring in full ink, larger labels and buttons, a ground close to the
/// cards on it. The page templates bring it along; it changes nothing outside
/// them.
///
/// The colours and corners are those of the theme around it, unless [colors] or
/// [shape] are given, for a part of a page that shows another look.
class PageTheme extends StatefulWidget {
  const PageTheme({super.key, this.colors, this.shape, required this.child});

  final AppColors? colors;
  final Shapes? shape;
  final Widget child;

  @override
  State<PageTheme> createState() => _PageThemeState();
}

class _PageThemeState extends State<PageTheme> {
  // Kept, so that what reads the theme is not built again for equal colours.
  AppColors? _from, _colors;
  Metrics? _sizes, _metrics;

  @override
  Widget build(BuildContext context) {
    final around = AppTheme.of(context);
    final from = widget.colors ?? around.colors;
    if (from != _from) _colors = (_from = from).forPage();
    if (around.metrics != _sizes) {
      _metrics = (_sizes = around.metrics).forPage();
    }
    return AppTheme(
      colors: _colors!,
      density: around.density,
      shape: widget.shape ?? around.shape,
      typeScale: TypeScale.page,
      metricsOverride: _metrics,
      child: widget.child,
    );
  }
}
