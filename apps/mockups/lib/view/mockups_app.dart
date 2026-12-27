import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../board/board_controller.dart';
import 'board_page.dart';

class MockupsApp extends StatelessWidget {
  const MockupsApp(this.controller, {super.key});

  final BoardController controller;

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
        child: child!,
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
