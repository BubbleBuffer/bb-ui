// What the catalog page holds: the switches, the search, the link and the
// scroll position. One object, so the sidebar, the top bar, the content and
// the address bar all read the same state.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../canvas_gallery.dart';
import '../devices_gallery.dart';
import '../editor_gallery.dart';
import '../gallery.dart';
import '../palette_gallery.dart';
import '../search_gallery.dart';
import '../session_gallery.dart';
import 'catalog_model.dart';
import 'catalog_tokens.dart';
import 'registry.dart';

/// A page the gallery showed before the catalog: still reachable whole.
class SceneEntry {
  const SceneEntry(this.id, this.title, this.builder);

  /// The link is `#/scene/<id>`.
  final String id;
  final String title;
  final WidgetBuilder builder;

  String get link => '/scene/$id';
}

final List<SceneEntry> scenes = [
  SceneEntry('primitives', 'Primitives', (_) => const PrimitiveGallery()),
  SceneEntry('search', 'Search', (_) => const SearchGallery()),
  SceneEntry('palette', 'Palette', (_) => const PaletteGallery()),
  SceneEntry('devices', 'Devices', (_) => const DevicesGallery()),
  SceneEntry('session', 'Session', (_) => const SessionGallery()),
  SceneEntry('editor', 'Editor', (_) => const EditorGallery()),
  SceneEntry('canvas', 'Canvas', (_) => const CanvasGallery()),
];

/// Sets one of the top bar's switches.
class SetDarkIntent extends Intent {
  const SetDarkIntent(this.dark);
  final bool dark;
}

class SetProfileIntent extends Intent {
  const SetProfileIntent(this.profile);
  final ThemeProfile profile;
}

class SetTouchIntent extends Intent {
  const SetTouchIntent(this.touch);
  final bool touch;
}

class SetPhoneIntent extends Intent {
  const SetPhoneIntent(this.phone);
  final bool phone;
}

/// Opens a section, a component or a scene by its link.
class GoIntent extends Intent {
  const GoIntent(this.link);
  final String link;
}

/// A scene link is `/scene/<id>`: three parts when split on the slash.
const _sceneParts = 3;

class CatalogController extends ChangeNotifier {
  CatalogController({
    String link = '/',
    this.dark = false,
    ThemeProfile? profile,
  }) : profile = profile ?? ThemeProfile.standard,
       _link = link {
    search.addListener(_searchChanged);
    scroll.addListener(spy);
    inView = _target(link) ?? sections.first.id;
  }

  /// The profiles the switch offers, by name.
  static final profiles = <(String, ThemeProfile)>[
    ('Standard', ThemeProfile.standard),
    ('Pawth', ThemeProfile.pawth),
  ];

  bool dark;
  ThemeProfile profile;
  bool touch = false;
  bool phone = false;

  final search = TextEditingController();
  final searchFocus = FocusNode();
  final scroll = ScrollController();

  /// Where the viewport of the scrolling page is, for the section in view.
  final viewportKey = GlobalKey();
  final sectionKeys = {for (final s in sections) s.id: GlobalKey()};
  final entryKeys = {
    for (final s in sections)
      for (final e in s.entries) e.name: GlobalKey(),
  };

  String _link;
  String get link => _link;

  /// The section id in view, or `scene/<id>`.
  late String inView;

  /// Counts requests to scroll to [link], so the page scrolls once per ask.
  int scrollRequests = 0;
  bool _scrolling = false;

  String get query => search.text.trim().toLowerCase();

  SceneEntry? get scene {
    final parts = _link.split('/');
    if (parts.length == _sceneParts && parts[1] == 'scene') {
      for (final s in scenes) {
        if (s.id == parts[2]) return s;
      }
    }
    return null;
  }

  /// The section or entry id a link names, or null.
  String? _target(String link) {
    final name = link.replaceFirst('/', '').toLowerCase();
    for (final s in sections) {
      if (s.id == name) return s.id;
      for (final e in s.entries) {
        if (e.name.toLowerCase() == name) return s.id;
      }
    }
    return scenes.any((s) => s.link.toLowerCase() == link.toLowerCase())
        ? 'scene/${link.split('/').last}'
        : null;
  }

  /// The key to scroll to for [link].
  GlobalKey? keyFor(String link) {
    final name = link.replaceFirst('/', '').toLowerCase();
    for (final s in sections) {
      if (s.id == name) return sectionKeys[s.id];
      for (final e in s.entries) {
        if (e.name.toLowerCase() == name) return entryKeys[e.name];
      }
    }
    return null;
  }

  /// Opens [link]: a section, a component, a scene, or the first section.
  void go(String link) {
    final target = _target(link);
    _link = target == null ? '/' : link;
    if (query.isNotEmpty) {
      search.removeListener(_searchChanged);
      search.clear();
      search.addListener(_searchChanged);
    }
    inView = target ?? sections.first.id;
    scrollRequests++;
    _scrolling = true;
    notifyListeners();
  }

  /// The scroll the request started has ended.
  void scrolled() => _scrolling = false;

  void setDark(bool value) {
    dark = value;
    notifyListeners();
  }

  void setProfile(ThemeProfile value) {
    profile = value;
    notifyListeners();
  }

  void setTouch(bool value) {
    touch = value;
    notifyListeners();
  }

  void setPhone(bool value) {
    phone = value;
    notifyListeners();
  }

  void _searchChanged() => notifyListeners();

  /// Marks the section whose top is last above the viewport's top.
  void spy() {
    if (_scrolling || scene != null) return;
    final viewport = viewportKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox) return;
    var current = sections.first.id;
    for (final s in sections) {
      final box = sectionKeys[s.id]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      if (top <= Chrome.spyOffset) current = s.id;
    }
    if (current != inView) {
      inView = current;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    search.dispose();
    searchFocus.dispose();
    scroll.dispose();
    super.dispose();
  }

  /// What the switches and the sidebar send.
  late final Map<Type, Action<Intent>> actions = {
    RunIntent: IntentAction<RunIntent>(
      (intent, context) => intent.run(context),
    ),
    GoIntent: CallbackAction<GoIntent>(
      onInvoke: (intent) {
        go(intent.link);
        return null;
      },
    ),
    SetDarkIntent: CallbackAction<SetDarkIntent>(
      onInvoke: (intent) {
        setDark(intent.dark);
        return null;
      },
    ),
    SetProfileIntent: CallbackAction<SetProfileIntent>(
      onInvoke: (intent) {
        setProfile(intent.profile);
        return null;
      },
    ),
    SetTouchIntent: CallbackAction<SetTouchIntent>(
      onInvoke: (intent) {
        setTouch(intent.touch);
        return null;
      },
    ),
    SetPhoneIntent: CallbackAction<SetPhoneIntent>(
      onInvoke: (intent) {
        setPhone(intent.phone);
        return null;
      },
    ),
  };
}
