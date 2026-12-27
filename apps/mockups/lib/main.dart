import 'package:flutter/widgets.dart';

import 'board/board_controller.dart';
import 'platform/browser_source.dart';
import 'view/mockups_app.dart';

void main() => runApp(MockupsApp(BoardController(BrowserSource())..load()));
