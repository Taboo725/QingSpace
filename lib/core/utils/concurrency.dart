import 'dart:async';
import 'dart:collection';

/// Lets no more than [limit] tasks run at the same time.
///
/// Unbounded parallel requests trip the hosting provider's rate limiting and
/// starve everything else that is loading.
class Throttle {
  Throttle(this.limit);

  final int limit;
  final _waiting = Queue<Completer<void>>();
  int _running = 0;

  Future<T> run<T>(Future<T> Function() task) async {
    if (_running < limit) {
      _running++;
    } else {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    try {
      return await task();
    } finally {
      if (_waiting.isEmpty) {
        _running--;
      } else {
        _waiting.removeFirst().complete(); // which takes over this slot
      }
    }
  }
}

/// Applies [action] to every item, at most [limit] at a time, keeping order.
Future<List<R>> mapPooled<T, R>(
  Iterable<T> items,
  Future<R> Function(T item) action, {
  int limit = 6,
}) {
  final throttle = Throttle(limit);
  return Future.wait([
    for (final item in items) throttle.run(() => action(item)),
  ]);
}

/// The first of [futures] to succeed; fails only once all of them have.
Future<T> firstSuccess<T>(Iterable<Future<T>> futures) {
  final result = Completer<T>();
  var pending = futures.length;
  for (final future in futures) {
    future.then(
      (value) {
        if (!result.isCompleted) result.complete(value);
      },
      onError: (Object error, StackTrace stack) {
        if (--pending == 0 && !result.isCompleted) {
          result.completeError(error, stack);
        }
      },
    );
  }
  return result.future;
}
