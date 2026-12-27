// The state of the page: the board, what is open, what the person has set, and
// the comments.

import 'dart:async';

import 'package:bb_ui/surface.dart';
import 'package:flutter/foundation.dart';

import '../mockup_tokens.dart';
import 'board.dart';
import 'board_source.dart';
import 'comments.dart';

/// Names of what the address says.
abstract final class _Place {
  static const version = 'version',
      screen = 'screen',
      size = 'size',
      theme = 'theme',
      shot = 'shot';
}

class BoardController extends ChangeNotifier {
  BoardController(this.source) {
    final place = source.place;
    _version = place[_Place.version];
    _screen = place[_Place.screen];
    _device = Device.values.asNameMap()[place[_Place.size]] ?? Device.phone;
    _dark = place[_Place.theme] == 'dark';
    shot = place.containsKey(_Place.shot);
    _changes = source.changes.listen((_) => load());
  }

  final BoardSource source;
  late final StreamSubscription<void> _changes;

  /// Whether the page is for a picture: the board or a screen, no controls.
  late final bool shot;

  Board? _board;

  /// Null until it has been read once.
  Board? get board => _board;

  List<Comment> _comments = const [];
  List<Comment> get comments => _comments;

  String? _commentsProblem;

  /// Why comments cannot be read or saved, or null.
  String? get commentsProblem => _commentsProblem;
  bool _commentsRead = false;

  /// Whether a new comment can be kept: never over a file we could not read.
  bool get canComment => _commentsRead;

  String? _boardProblem;

  /// Why the board could not be fetched, or null.
  String? get boardProblem => _boardProblem;

  String? _version, _screen;

  /// The version that is open, or null for the board.
  Version? get version => _board?.version(_version);

  /// The id of the open screen.
  String? get screen =>
      _board?.screens.where((s) => s.id == _screen).firstOrNull?.id ??
      _board?.screens.firstOrNull?.id;

  final _history = <String>[];

  late Device _device;
  Device get device => _device;
  set device(Device value) => _change(() => _device = value);

  late bool _dark;
  bool get dark => _dark;
  set dark(bool value) => _change(() => _dark = value);

  bool _commenting = false;

  /// Whether a tap on a part writes a comment.
  bool get commenting => _commenting;
  set commenting(bool value) => _change(() => _commenting = value);

  bool _listOpen = false;
  bool get listOpen => _listOpen;
  set listOpen(bool value) => _change(() => _listOpen = value);

  final _set = <(String, String), Map<String, Object?>>{};

  /// What the person has set on a screen, by the control's id.
  Map<String, Object?> valuesOf(String version, String screen) =>
      _set[(version, screen)] ?? const {};

  int _loads = 0;

  Future<void> load() async {
    final load = ++_loads;
    try {
      final text = await source.readBoard();
      if (load != _loads) return;
      _board = Board.parse(text);
      _boardProblem = null;
    } on Exception catch (e) {
      if (load != _loads) return;
      _boardProblem = '$e';
    }
    await _saving;
    try {
      final text = await source.readComments();
      if (load != _loads) return;
      _comments = readComments(text);
      _commentsRead = true;
      _commentsProblem = null;
    } on Exception catch (e) {
      if (load != _loads) return;
      _commentsRead = false;
      _commentsProblem = 'comments.json cannot be read: $e';
    }
    notifyListeners();
  }

  void _change(VoidCallback change) {
    change();
    source.place = {
      if (version != null) _Place.version: _version!,
      if (version != null) _Place.screen: ?screen,
      _Place.size: _device.name,
      _Place.theme: _dark ? 'dark' : 'light',
    };
    notifyListeners();
  }

  void open(String version, String screen) => _change(() {
    _history.clear();
    _version = version;
    _screen = screen;
  });

  void close() => _change(() => _version = null);

  /// A control on a screen was used: keeps its value and follows its `go`.
  void act(String version, String screen, SurfaceIntent intent) {
    final value = intent.value;
    if (value != null) (_set[(version, screen)] ??= {})[intent.id] = value;
    final to = _board?.version(version)?.screens[screen]?.go[intent.id];
    _change(() {
      if (to != null) {
        if (intent.id != backId) _history.add(screen);
        _screen = to;
      } else if (intent.id == backId && _history.isNotEmpty) {
        _screen = _history.removeLast();
      }
    });
  }

  /// The comments on one screen, in order.
  List<Comment> commentsOn(String version, String screen) => [
    for (final comment in _comments)
      if (comment.version == version && comment.screen == screen) comment,
  ];

  void addComment({
    required String version,
    required String screen,
    required String part,
    required String text,
  }) => _keep([
    ..._comments,
    Comment(
      number: _comments.fold(0, (n, c) => c.number > n ? c.number : n) + 1,
      version: version,
      screen: screen,
      part: part,
      text: text,
      time: DateTime.now(),
    ),
  ]);

  void changeComment(Comment comment) => _keep([
    for (final c in _comments) c.number == comment.number ? comment : c,
  ]);

  void deleteComment(Comment comment) => _keep([
    for (final c in _comments)
      if (c.number != comment.number) c,
  ]);

  Future<void> _saving = Future.value();

  // One write at a time, each with all comments.
  void _keep(List<Comment> comments) {
    if (!canComment) return;
    // A read that is under way would bring back the older ones.
    _loads++;
    _comments = comments;
    notifyListeners();
    final text = writeComments(comments);
    _saving = _saving.then((_) async {
      try {
        await source.writeComments(text);
        _commentsProblem = null;
      } on Exception catch (e) {
        _commentsProblem = 'The comments are not saved: $e';
      }
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _changes.cancel();
    super.dispose();
  }
}
