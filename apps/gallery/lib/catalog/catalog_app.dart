// The catalog as an app: a router whose one location is the link in the
// address bar (`#/buttons`, `#/MenuItem`, `#/scene/search`).

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../gallery_actions.dart';
import 'catalog_page.dart';
import 'catalog_state.dart';

/// How far text follows the system text size.
const _maxTextScale = 2.0;

class CatalogApp extends StatefulWidget {
  const CatalogApp({
    super.key,
    this.initialLink,
    this.initialDark = false,
    this.profile,
  });

  /// Where to open; the address bar's link when null.
  final String? initialLink;
  final bool initialDark;
  final ThemeProfile? profile;

  @override
  State<CatalogApp> createState() => _CatalogAppState();
}

class _CatalogAppState extends State<CatalogApp> {
  late final CatalogController _controller;
  late final _Delegate _delegate;
  late final RouteInformationProvider _provider;

  @override
  void initState() {
    super.initState();
    final start =
        widget.initialLink ??
        WidgetsBinding.instance.platformDispatcher.defaultRouteName;
    _controller = CatalogController(
      link: start,
      dark: widget.initialDark,
      profile: widget.profile,
    );
    _controller.actions[ToggleThemeIntent] = CallbackAction<ToggleThemeIntent>(
      onInvoke: (_) {
        _controller.setDark(!_controller.dark);
        return null;
      },
    );
    _delegate = _Delegate(_controller);
    _provider = PlatformRouteInformationProvider(
      initialRouteInformation: RouteInformation(uri: Uri.parse(start)),
    );
  }

  @override
  void dispose() {
    _delegate.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WidgetsApp.router(
    title: 'bb_ui catalog',
    color: AppColors.light.desk,
    debugShowCheckedModeBanner: false,
    routeInformationProvider: _provider,
    routeInformationParser: _Parser(),
    routerDelegate: _delegate,
    // The theme wraps the router's Navigator and its Overlay, so menus,
    // dialogs and toasts they open are drawn in it.
    builder: (context, child) => ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: _maxTextScale,
        child: AppTheme.profile(
          profile: _controller.profile,
          dark: _controller.dark,
          density: _controller.touch ? Density.touch : Density.pointer,
          child: Actions(actions: _controller.actions, child: child!),
        ),
      ),
    ),
  );
}

class _Parser extends RouteInformationParser<String> {
  @override
  Future<String> parseRouteInformation(RouteInformation routeInformation) =>
      SynchronousFuture(routeInformation.uri.path);

  @override
  RouteInformation? restoreRouteInformation(String configuration) =>
      RouteInformation(uri: Uri(path: configuration));
}

class _Delegate extends RouterDelegate<String> with ChangeNotifier {
  _Delegate(this.controller) : _reported = controller.link {
    controller.addListener(_onChanged);
  }

  final CatalogController controller;
  String _reported;

  // Only a new link is a new place for the address bar; a switch or a
  // search is not.
  void _onChanged() {
    if (controller.link == _reported) return;
    _reported = controller.link;
    notifyListeners();
  }

  @override
  String get currentConfiguration => controller.link;

  @override
  Future<void> setNewRoutePath(String configuration) {
    _reported = configuration;
    if (configuration != controller.link) controller.go(configuration);
    return SynchronousFuture(null);
  }

  @override
  Future<bool> popRoute() => SynchronousFuture(false);

  @override
  Widget build(BuildContext context) => Navigator(
    onGenerateRoute: (settings) => PageRouteBuilder<void>(
      settings: settings,
      pageBuilder: (context, animation, secondary) =>
          CatalogPage(controller: controller),
    ),
  );

  @override
  void dispose() {
    controller.removeListener(_onChanged);
    super.dispose();
  }
}
