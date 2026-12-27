// The board from the local server, with fetch and server-sent events.

import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show Size;
import 'package:web/web.dart' as web;

import '../board/board_source.dart';

class BrowserSource implements BoardSource {
  BrowserSource() {
    _events.onmessage = ((web.Event _) => _changes.add(null)).toJS;
  }

  final _events = web.EventSource('api/changes');
  final _changes = StreamController<void>.broadcast();

  Future<web.Response> _send(String path, [web.RequestInit? init]) async {
    try {
      return await web.window
          .fetch(path.toJS, init ?? web.RequestInit())
          .toDart;
    } on Object {
      throw Exception('the server does not answer');
    }
  }

  Future<String> _fetch(String path, [web.RequestInit? init]) async {
    final response = await _send(path, init);
    final text = (await response.text().toDart).toDart;
    if (!response.ok) throw Exception(text);
    return text;
  }

  @override
  Future<String> readBoard() => _fetch('api/board.json');

  @override
  Future<String> readComments() => _fetch('api/comments.json');

  @override
  Future<void> writeComments(String text) => _fetch(
    'api/comments.json',
    web.RequestInit(
      method: 'PUT',
      headers: {'content-type': 'application/json'}.jsify()! as JSObject,
      body: text.toJS,
    ),
  );

  @override
  Future<Uint8List?> readPicture(String name) async {
    final path = name.split('/').map(Uri.encodeComponent).join('/');
    final response = await _send('api/pictures/$path');
    if (!response.ok) return null;
    return (await response.arrayBuffer().toDart).toDart.asUint8List();
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Map<String, String> get place =>
      Uri.parse(web.window.location.href).queryParameters;

  @override
  set place(Map<String, String> value) => web.window.history.replaceState(
    null,
    '',
    '?${Uri(queryParameters: value).query}',
  );

  @override
  void ready(Size size) => web.document.documentElement!.setAttribute(
    'data-ready',
    '${size.width.ceil()}x${size.height.ceil()}',
  );
}
