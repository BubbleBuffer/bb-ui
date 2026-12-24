// Searching a list, without a look: the query, the rows that match it and the
// active one. Any list, menu or picker with a field above it can use this.

import 'dart:async';

import '../lists/list_cursor.dart';

/// Finds rows for a query and keeps the active one.
///
/// ```dart
/// final search = ListSearch<Page>(
///   find: (query) => [for (final p in pages) if (p.matches(query)) p],
///   idOf: (page) => page.id,
/// );
/// ```
///
/// [find] may answer at once or with a future. An answer that arrives after a
/// newer query is dropped, and the old rows stay until the new ones are there.
class ListSearch<T> extends ListCursor<T> {
  /// Creates a search. It finds nothing until [search] is called.
  ListSearch({required this.find, super.idOf, this.wait = Duration.zero});

  /// The rows for a query, best first.
  final FutureOr<List<T>> Function(String query) find;

  /// How long typing must rest before [find] is asked. Zero asks at once.
  final Duration wait;

  String _query = '';
  bool _busy = false;
  Object? _error;
  int _asked = 0;
  bool _reset = false;
  Timer? _timer;
  bool _disposed = false;

  /// The query last searched for.
  String get query => _query;

  /// Whether the rows for [query] are still on their way.
  bool get busy => _busy;

  /// What [find] failed with for [query], or null.
  Object? get error => _error;

  /// Searches for [query] and makes the first row active.
  void search(String query) {
    _timer?.cancel();
    _query = query;
    _reset = true;
    final id = ++_asked;
    if (wait == Duration.zero) {
      _ask(id);
    } else {
      _wait();
      _timer = Timer(wait, () => _ask(id));
    }
  }

  /// Asks again for the same query, after the data changed. The active row
  /// stays active.
  void refresh() {
    // A search still waiting for typing to rest finds the new data itself.
    if (_timer?.isActive ?? false) return;
    _ask(++_asked);
  }

  /// Empties the rows and drops an answer still on its way.
  void clear() {
    _timer?.cancel();
    _asked++;
    _query = '';
    _reset = true;
    _done(const []);
  }

  void _wait() {
    if (_busy) return;
    _busy = true;
    notifyListeners();
  }

  void _ask(int id) {
    final FutureOr<List<T>> found;
    try {
      found = find(_query);
    } on Object catch (e) {
      _done(const [], error: e);
      return;
    }
    if (found is List<T>) {
      _done(found);
      return;
    }
    _wait();
    found.then(
      (rows) {
        if (id == _asked && !_disposed) _done(rows);
      },
      onError: (Object e) {
        if (id == _asked && !_disposed) _done(const [], error: e);
      },
    );
  }

  void _done(List<T> rows, {Object? error}) {
    final reset = _reset;
    _reset = false;
    _busy = false;
    _error = error;
    setItems(rows, reset: reset);
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
