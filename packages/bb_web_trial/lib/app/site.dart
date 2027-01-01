// What every page of the site shares, as the site's own app wires it: the
// theme around the page, the header's links and the names.
import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat/theme/bb_theme.dart' show BbThemeScope;
import 'package:bb_ui/pages.dart';
import 'package:flutter/widgets.dart';

const writingTitle = 'Writing';
const writingSummary = 'What I learn while building my own tools.';
const _name = 'BubbleBuffer';

final siteLink = PageLink(_name, Uri.parse('./'));
final _allProjects = Uri.parse('./#projects');
final siteLinks = [
  PageLink('Projects', _allProjects),
  PageLink('GitHub', Uri.parse('https://github.com/BubbleBuffer')),
];
final backToProjects = PageLink('All projects', _allProjects);
final backToPosts = PageLink('All posts', Uri.parse('posts/'));

String pageTitle(String page) => '$page · $_name';

/// What stands around an island of a page in the browser: the theme, as around
/// the page itself.
Widget islandFrame(Widget island) =>
    SiteRoot((context) => PageTheme(child: island));

class SiteRoot extends StatelessWidget {
  const SiteRoot(this.page, {super.key});
  final WidgetBuilder page;

  @override
  Widget build(BuildContext context) => BbThemeScope(
    brightness: MediaQuery.platformBrightnessOf(context),
    density: Density.forPlatform(defaultTargetPlatform),
    child: Builder(builder: page),
  );
}
