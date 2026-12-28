import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../board/board_controller.dart';
import 'app_parts.dart';
import 'board_page.dart';

/// The board. An app that wants its own widgets on it has a `main` of its own:
///
/// ```dart
/// runApp(
///   MockupsApp(
///     BoardController(BrowserSource())..load(),
///     parts: {'map': (context, data) => MapMockup(data)},
///     profile: appTheme,
///   ),
/// );
/// ```
class MockupsApp extends StatelessWidget {
  const MockupsApp(
    this.controller, {
    super.key,
    this.parts = const {},
    this.profile,
  });

  final BoardController controller;

  /// The app's widgets, by the name a `part` in the board has.
  final Map<String, PartBuilder> parts;

  /// The theme of the screens; the kit's when null.
  final ThemeProfile? profile;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'Mockups',
    color: AppColors.light.desk,
    debugShowCheckedModeBanner: false,
    // The theme wraps the Navigator, so popovers and dialogs are drawn in it.
    builder: (context, child) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) => AppTheme.profile(
        profile: ThemeProfile.standard,
        dark: controller.dark,
        child: AppParts(
          builders: parts,
          profile: profile ?? ThemeProfile.standard,
          child: child!,
        ),
      ),
    ),
    home: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => BoardPage(controller),
    ),
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
  );
}
