// What the catalog page holds: the switches, the search, the link and the
// scroll position. One object, so the sidebar, the top bar, the content and
// the address bar all read the same state.

import 'dart:async';

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/rendering.dart';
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

  bool _scrolling = false;
  int _anchorToken = 0;

  /// Whether the page position follows [link]; a scroll by hand ends it.
  bool _anchored = true;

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
    _anchored = true;
    if (scene == null) _anchor(_linkOffset, animate: true);
    notifyListeners();
  }

  /// Puts the page where its link says, once it is laid out; the page calls
  /// it when it first builds.
  void start() {
    if (scene == null) _anchor(_linkOffset, animate: false);
  }

  /// The page is scrolled by hand: stop holding it at the link.
  void cancelAnchor() {
    _anchorToken++;
    _scrolling = false;
    _anchored = false;
  }

  /// Where the viewport must scroll to so the heading of [key] sits
  /// [Chrome.anchorGap] below the top; null while it is not laid out.
  double? _offsetOf(GlobalKey? key, double gap) {
    final box = key?.currentContext?.findRenderObject();
    if (box == null || !box.attached || !scroll.hasClients) return null;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) return null;
    final position = scroll.position;
    return (viewport.getOffsetToReveal(box, 0).offset - gap).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
  }

  double? _linkOffset() {
    final key = keyFor(_link);
    if (key == null) return scroll.hasClients ? 0 : null;
    return _offsetOf(key, Chrome.anchorGap);
  }

  /// Runs [change] (a switch that reflows the page) and keeps the page where
  /// it was: at the link, or on the same part of the section in view.
  void _refit(VoidCallback change) {
    if (scene != null || !scroll.hasClients) {
      change();
      notifyListeners();
      return;
    }
    final key = sectionKeys[inView];
    final viewport = viewportKey.currentContext?.findRenderObject();
    final box = key?.currentContext?.findRenderObject();
    final held = !_anchored && box is RenderBox && viewport is RenderBox
        ? box.localToGlobal(Offset.zero, ancestor: viewport).dy
        : null;
    change();
    _anchor(
      held == null ? _linkOffset : () => _offsetOf(key, held),
      animate: false,
    );
    notifyListeners();
  }

  /// Moves the page to [offset] and keeps correcting it while the layout
  /// settles (fonts arrive, examples build), until it holds for a while or
  /// the page is scrolled by hand.
  void _anchor(double? Function() offset, {required bool animate}) {
    final token = ++_anchorToken;
    _scrolling = true;
    _settle(token, offset, animate);
  }

  Future<void> _nextFrame() {
    final done = Completer<void>();
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => done.complete())
      ..scheduleFrame();
    return done.future;
  }

  Future<void> _settle(
    int token,
    double? Function() offset,
    bool animate,
  ) async {
    var stable = 0;
    var first = animate;
    for (var frame = 0; frame < Chrome.settleFrames; frame++) {
      await _nextFrame();
      if (token != _anchorToken) return;
      final target = offset();
      if (target == null) continue;
      final at = scroll.position.pixels;
      if ((target - at).abs() <= Chrome.anchorTolerance) {
        if (++stable >= Chrome.stableFrames) break;
        continue;
      }
      stable = 0;
      if (first) {
        first = false;
        await scroll.animateTo(
          target,
          duration: Chrome.scroll,
          curve: Motion.ease,
        );
        if (token != _anchorToken) return;
      } else {
        scroll.position.jumpTo(target);
      }
    }
    if (token == _anchorToken) _scrolling = false;
  }

  void setDark(bool value) => _refit(() => dark = value);

  void setProfile(ThemeProfile value) => _refit(() => profile = value);

  void setTouch(bool value) => _refit(() => touch = value);

  void setPhone(bool value) => _refit(() => phone = value);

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
