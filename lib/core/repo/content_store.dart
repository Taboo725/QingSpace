import 'package:flutter/foundation.dart';

import '../utils/log.dart';
import 'content_repository.dart';

/// A list of content, fetched once and shared by every page that shows it.
///
/// A store is told the outcome of each write rather than reading it back:
/// the repository has the change already, but a mirror may take minutes.
abstract class ContentStore<T> extends ChangeNotifier {
  ContentStore(this.repo) {
    repo.addListener(_reloadIfMoved);
  }

  @protected
  final ContentRepository repo;

  List<T> _items = const [];
  bool _isLoaded = false;
  Object? _error;
  Future<void>? _refresh;

  /// The settings [_items] came from; null until something asked for them.
  Object? _origin;

  /// Counts writes, so a fetch that one overtook can tell it is out of date.
  int _writes = 0;

  /// Everything there is, or the last known state while a refresh is running.
  List<T> get items => _items;

  /// Whether [items] is the whole list, as opposed to not known yet.
  bool get isLoaded => _isLoaded;

  /// Why the last refresh failed, or null if it did not.
  Object? get error => _error;

  bool get isLoading => _refresh != null;

  /// Whether there is nothing to show yet, but there may be in a moment.
  bool get isPending => isLoading && _items.isEmpty;

  /// Completes when the content is there, loading it if that has not been done
  /// or did not work.
  Future<void> load() async {
    if (isLoading || !_isLoaded || _error != null) await refresh();
  }

  /// Fetches the content again. Overlapping calls share one request.
  Future<void> refresh() => _refresh ??= _run();

  Future<void> _run() async {
    // Pages ask for this while they are being built, when it is too early to
    // tell anyone to rebuild.
    await null;
    notifyListeners();
    int writes;
    do {
      _origin = _currentOrigin;
      writes = _writes;
      try {
        final fetched = await fetch();
        if (writes == _writes) {
          _items = List.unmodifiable(fetched);
          _isLoaded = true;
          _error = null;
        }
      } catch (error, stack) {
        logFailure('$runtimeType could not refresh', error, stack);
        if (writes == _writes) _error = error;
      }
      // Start over if the repository was changed meanwhile, or if a write made
      // the first list out of date before it was even there.
    } while (_origin != _currentOrigin || (writes != _writes && !_isLoaded));
    _refresh = null;
    notifyListeners();
  }

  /// Reads the content from the repository.
  @protected
  Future<List<T>> fetch();

  /// Replaces the content with [items], the whole list as it is now that this
  /// device has written to it.
  @protected
  void publish(Iterable<T> items) {
    _writes++;
    _items = List.unmodifiable(items);
    _isLoaded = true;
    _error = null;
    notifyListeners();
  }

  /// Fetches the content again because of a write whose outcome cannot be told
  /// without knowing the rest of the list.
  @protected
  void invalidate() {
    _writes++;
    refresh();
  }

  Object get _currentOrigin => (repo.github, repo.gitee);

  void _reloadIfMoved() {
    if (_origin == null || _origin == _currentOrigin) return;
    _items = const [];
    _isLoaded = false;
    refresh();
  }

  @override
  void dispose() {
    repo.removeListener(_reloadIfMoved);
    super.dispose();
  }
}
