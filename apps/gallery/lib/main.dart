import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import 'catalog/catalog_app.dart';
import 'gallery.dart';

/// With no scene the catalog opens: every component, live. `SCENE=primitives`,
/// `search`, `palette`, `devices`, `session`, `editor` or `canvas` opens that
/// scene as a full page instead (tests, journeys and goldens use these).
/// `--dart-define=PROFILE=pawth` draws in the `pawth` product profile.
const _scene = String.fromEnvironment('SCENE');
const _profile = String.fromEnvironment('PROFILE');

void main() {
  final profile = _profile == 'pawth' ? ThemeProfile.pawth : null;
  final scene = switch (_scene) {
    'primitives' => GalleryScene.primitives,
    'search' => GalleryScene.search,
    'palette' => GalleryScene.palette,
    'devices' => GalleryScene.devices,
    'session' => GalleryScene.session,
    'editor' => GalleryScene.editor,
    'canvas' => GalleryScene.canvas,
    _ => null,
  };
  runApp(
    scene == null
        ? CatalogApp(profile: profile)
        : GalleryApp(profile: profile, scene: scene),
  );
}
