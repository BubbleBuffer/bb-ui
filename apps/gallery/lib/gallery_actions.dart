// Intents the specimen pages share. A control names what it does with an
// Intent; an Actions widget above it answers. The theme toggle's Action sits
// above the Navigator (see gallery.dart), so every page and every route the
// pages open can see it.

import 'package:flutter/widgets.dart';

/// Flips the gallery between light and dark.
class ToggleThemeIntent extends Intent {
  const ToggleThemeIntent();
}

/// For a control that is shown enabled but does nothing: the page answers it
/// with an Action that does nothing.
class NoopIntent extends Intent {
  const NoopIntent();
}

/// For a control that is shown disabled: no Action answers it, so the control
/// draws itself unavailable.
class UnavailableIntent extends Intent {
  const UnavailableIntent();
}
